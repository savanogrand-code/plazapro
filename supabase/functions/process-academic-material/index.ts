// ==============================================================================
// PLAZA PRO — SUPABASE EDGE FUNCTION: process-academic-material
// Premium AI-Powered Academic Document Scanning, Metadata Extraction,
// Duplicate Detection, Watermark Detection & Clean Paper Watermarking.
// Operating for: BT-LINKS CYBER VENTURES
// ==============================================================================

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.8";
import { PDFDocument, rgb, StandardFonts, degrees } from "https://esm.sh/pdf-lib";
import fontkit from "https://esm.sh/@pdf-lib/fontkit@1.1.1";
import { bannerText, type Campus, fitSize, pdfText, shortName, watermarkText } from "./campus.ts";
import { askGemini } from "./gemini.ts";
import { publicFileUrl } from "./links.ts";
import { SERIF, SERIF_BOLD } from "./fonts.ts";
import jpeg from "https://esm.sh/jpeg-js@0.4.4";
import {
  A4, cardLines, compareReadings, cut, type Drawing, FIND_DRAWINGS, isBlurry, layout, parsePaper, photoTurn, type Pixels, printable, READ_AGAIN, readDrawings, settled,
  sharpened, tidy, TYPE_IT_OUT, unclearCount, wholeDrawing,
} from "./paper.ts";
import { fileKind, fromFileName, withAi } from "./reading.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") || "https://api.plazapro.shop";
const SUPABASE_ANON_KEY = Deno.env.get("APP_ANON_KEY") || Deno.env.get("SUPABASE_ANON_KEY");
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("APP_SERVICE_ROLE_KEY") || Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

const reply = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { ...corsHeaders, "Content-Type": "application/json" } });

// The first paper people can see. Hidden ones (hide_sample_papers.sql) don't count as duplicates;
// checked here rather than in the query, so this also works before that column exists.
// deno-lint-ignore no-explicit-any
const visible = (rows: any[] | null) => {
  const m = rows?.find((row) => !row.hidden_at && row.is_verified !== false); // papers still waiting for an admin don't count
  return m && { id: m.id, course_code: m.course_code, course_title: m.course_title, session_year: m.session_year, material_type: m.material_type, file_url: m.file_url };
};

// deno-lint-ignore no-explicit-any
function readJson(text: string, list = false): any {
  const answer = JSON.parse(text.replace(/^```(json)?/i, "").replace(/```$/, "").trim());
  return !list && Array.isArray(answer) ? answer[0] : answer; // some models wrap it in a list
}

// deno-lint-ignore no-explicit-any
function tryJson(text: string, list = false): any {
  try {
    return readJson(text, list);
  } catch {
    return null;
  }
}

function bytesToBase64(b: Uint8Array): string {
  let s = "";
  for (let i = 0; i < b.length; i += 32768) s += String.fromCharCode(...b.subarray(i, i + 32768));
  return btoa(s);
}

// Base64 to Uint8Array helper
function base64ToUint8Array(base64: string): Uint8Array {
  const binaryString = atob(base64.replace(/\s/g, ""));
  const len = binaryString.length;
  const bytes = new Uint8Array(len);
  for (let i = 0; i < len; i++) {
    bytes[i] = binaryString.charCodeAt(i);
  }
  return bytes;
}

// Compute SHA-256 hash of bytes
async function computeHash(bytes: Uint8Array): Promise<string> {
  const hashBuffer = await crypto.subtle.digest("SHA-256", bytes);
  const hashArray = Array.from(new Uint8Array(hashBuffer));
  return hashArray.map((b) => b.toString(16).padStart(2, "0")).join("");
}

serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const authHeader = req.headers.get("Authorization");
    const apiKeyHeader = req.headers.get("apikey");

    const token = authHeader ? authHeader.replace(/Bearer /i, "").trim() : "";
    const apiKey = apiKeyHeader ? apiKeyHeader.trim() : "";

    let isAuthorized = false;
    let authenticatedUserId: string | null = null;

    if (
      SUPABASE_SERVICE_ROLE_KEY &&
      (token === SUPABASE_SERVICE_ROLE_KEY || apiKey === SUPABASE_SERVICE_ROLE_KEY)
    ) {
      isAuthorized = true;
    } else if (token) {
      const supabaseAdmin = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);
      const { data: { user }, error: authError } = await supabaseAdmin.auth.getUser(token);
      if (!authError && user) {
        isAuthorized = true;
        authenticatedUserId = user.id;
      }
    }

    if (!isAuthorized) {
      return new Response(
        JSON.stringify({ error: "Unauthorized access: Invalid API credentials." }),
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const body = await req.json();

    // Older apps send no campus or "fulafia". An id we don't know is refused, never stamped as another school.
    const campusId = typeof body.campusId === "string" && body.campusId ? body.campusId : "fulafia";
    const { data: campus, error: campusError } = await createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY)
      .from("campuses")
      .select("id, name, short_name")
      .eq("id", campusId)
      .maybeSingle();
    if (campusError) throw new Error("Could not look up the campus. Please try again.");
    if (!campus) {
      return new Response(
        JSON.stringify({ error: "This campus isn't on Plaza." }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // ── ACTION: AI Question Solver & Academic Assistant ──
    if (body.action === "solve-question" || body.action === "explain-question") {
      const {
        courseCode = "GST 111",
        courseTitle = "General Studies",
        question = "",
        mode = "step-by-step",
      } = body;

      if (!question || typeof question !== "string" || question.trim().length === 0) {
        return new Response(
          JSON.stringify({ error: "Please provide a valid question or topic to explain." }),
          { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      const prompt = `You are the Plaza Academic AI Study Buddy for Nigerian University students at ${campus.name}.
Course: ${courseCode} - ${courseTitle}
Mode: ${mode}
Exam Question / Topic:
"${question}"

Provide a clear, high-scoring university examination solution:
1. **Direct Model Answer**: Step-by-step clear explanation or derivation.
2. **Key Terms & Marking Points**: Core keywords, definitions, or formulas lecturers look for when awarding full marks.
3. **Common Pitfalls**: Common exam traps or errors students make in this question.
Keep the explanation focused, engaging, and structured with clean markdown bullets.`;

      const answer = await askGemini([{ text: prompt }]);
      let explanationText = "text" in answer ? answer.text : "";
      const aiAnswered = explanationText !== "";

      if (!explanationText) {
        // Say so plainly: these tips are the same for every question
        explanationText = `**The AI helper can't answer right now. Please try again later.** Until then, some general tips:\n\n` +
          `**Question Focus:**\n> ${question}\n\n` +
          `**Core Principles & Guidelines:**\n` +
          `- Ensure you define all fundamental terms clearly at the beginning of your response.\n` +
          `- Outline clear examples or derivations relevant to the ${courseCode} syllabus.\n` +
          `- Relate your answer to standard Nigerian university course curriculum marking schemes.\n\n` +
          `*Tip: Use concise paragraphs with clear headings to maximize lecturer marking visibility.*`;
      }

      return new Response(
        JSON.stringify({
          success: true,
          courseCode,
          question,
          mode,
          explanation: explanationText,
          aiAnswered,
        }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const {
      fileBase64,
      fileName,
      uploaderName = "Campus Student",
    } = body;

    if (!fileBase64 || !fileName) {
      return new Response(
        JSON.stringify({ error: "Missing file payload or file name." }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const supabaseAdmin = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);
    // extraPages holds the other photos of a paper photographed page by page, in order
    const extra: string[] = Array.isArray(body.extraPages) ? body.extraPages.filter((p: unknown) => typeof p === "string") : [];
    const files = [fileBase64, ...extra].map(base64ToUint8Array);
    const kinds = files.map(fileKind);
    const rawBytes = files[0];
    const isPdf = kinds[0] === "pdf";
    if (kinds.includes(null)) {
      return reply(400, { error: "Only PDF, JPG and PNG files can be stamped. Save Word or PowerPoint files as PDF first." });
    }
    if (extra.length && kinds.includes("pdf")) return reply(400, { error: "Only photos can be joined into one paper." });

    // 1. Calculate File SHA-256 Hash for duplicate protection
    const fileHash = files.length === 1
      ? await computeHash(rawBytes)
      : await computeHash(new Uint8Array(await new Blob(files as BlobPart[]).arrayBuffer()));

    // Each campus has its own library, so only this campus's copies count as duplicates
    const { data: sameFile } = await supabaseAdmin
      .from("academic_materials")
      .select("*")
      .eq("campus_id", campus.id)
      .eq("file_hash", fileHash)
      .limit(50);

    const existingHashMatch = visible(sameFile);
    if (existingHashMatch && body.allowDuplicate !== true) {
      return new Response(
        JSON.stringify({
          isDuplicate: true,
          message: `This exact document already exists in the ${shortName(campus)} library (${existingHashMatch.course_code} - ${existingHashMatch.course_title}).`,
          existingMaterial: existingHashMatch,
        }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // 2. Inspect for Existing Plaza Watermark or Producer Tag
    let isWatermarkedByPlaza = false;
    let loadedPdfDoc: PDFDocument | null = null;

    if (isPdf) {
      try {
        loadedPdfDoc = await PDFDocument.load(rawBytes, { ignoreEncryption: true, updateMetadata: false });
        if (loadedPdfDoc.getPageCount() < 1) throw new Error("no pages");
        const producer = loadedPdfDoc.getProducer() || "";
        const keywords = loadedPdfDoc.getKeywords() || "";
        const title = loadedPdfDoc.getTitle() || "";

        if (
          producer.toLowerCase().includes("plaza") ||
          keywords.toLowerCase().includes("plaza_verified") ||
          title.toLowerCase().includes("plaza academic")
        ) {
          isWatermarkedByPlaza = true;
        }
      } catch (pdfErr) {
        console.warn("Could not open PDF:", pdfErr);
        return reply(400, { error: "This PDF can't be opened. It may be damaged. Try saving it again." });
      }
    }

    if (loadedPdfDoc?.isEncrypted) return reply(400, { error: "This PDF is locked. Remove its password or protection first." });

    // If an existing Plaza watermark is detected, REJECT immediately
    if (isWatermarkedByPlaza) {
      return new Response(
        JSON.stringify({
          isWatermarkedByPlaza: true,
          error: "Document already contains the official Plaza Watermark. Re-uploading existing Plaza documents is not permitted.",
        }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // 3. Extract Metadata via Gemini Vision or Heuristic Parser
    let parsedData = fromFileName(fileName);
    let extractedQuestions = "";
    let aiRead = false;
    // The whole paper, typed out. Only for photos, and only for apps that let a person check the words first.
    let paperText = "";
    let drawings: Drawing[] = [];
    // A person has checked the words and details: use theirs, and don't ask the AI again.
    const checked = typeof body.paperText === "string" && !isPdf;
    const typeOut = !isPdf && body.typeOut === true && body.photoOnly !== true; // photoOnly: the AI failed, and the person chose the stamped photo
    if (checked) {
      paperText = tidy(body.paperText);
      if (!paperText) return reply(400, { error: "The paper has no text. Type or keep at least one question." });
      const d = body.details ?? {};
      parsedData = withAi(parsedData, {
        course_code: d.courseCode, course_title: d.courseTitle, faculty: d.faculty, department: d.department, //
        level: d.level, session_year: d.sessionYear, semester: d.semester, material_type: d.materialType,
      });
      drawings = readDrawings(body.drawings, files.length);
      extractedQuestions = cardLines(settled(paperText));
      aiRead = true;
    }

    // Our apps send upright JPEGs. Anything else is read as it is, without the checks that need its pixels.
    const open = (i: number): Pixels | null => {
      if (kinds[i] !== "jpg" || photoTurn(files[i])) return null;
      try {
        return jpeg.decode(files[i], { useTArray: true, maxMemoryUsageInMB: 200, maxResolutionInMP: 16 });
      } catch {
        return null;
      }
    };
    const blurry: number[] = [];
    const again: string[] = [fileBase64, ...extra]; // the photos for the second reading
    let differences = 0, readTwice = false;
    if (typeOut) {
      for (let i = 0; i < files.length; i++) { // one at a time, to save memory
        const photo = open(i);
        if (!photo) continue;
        if (isBlurry(photo)) blurry.push(i + 1);
        if (checked || (blurry.length && body.useBlurry !== true)) continue;
        again[i] = bytesToBase64(new Uint8Array(jpeg.encode(sharpened(photo), 85).data));
      }
      if (!checked && blurry.length && body.useBlurry !== true) {
        return reply(200, {
          blurry,
          message: `${files.length === 1 ? "This photo is" : `Photo ${blurry.join(" and ")} ${blurry.length === 1 ? "is" : "are"}`} blurry or too small, so numbers and formulas could be read wrongly. Take it again in good light, close to the paper, and hold the phone still.`,
        });
      }
    }

    const prompt = `Analyze this Nigerian university academic paper from ${campus.name}.
The file may be several photos, one per page, in order.
Leave a field as "" if the paper doesn't show it. Never guess.
Extract and return STRICT JSON with fields:
- course_code: string (e.g. "GST 111")
- course_title: string (e.g. "Logic & Philosophy")
- faculty: string (e.g. "Science", "Arts & Humanities", "Social Sciences")
- department: string
- level: string ("100 Level", "200 Level", "300 Level", "400 Level", "500 Level")
- session_year: string (e.g. "2023/2024")
- semester: string ("First Semester" or "Second Semester")
- material_type: string ("pastQuestion", "handout", "summary", "textbook")
- has_plaza_watermark: boolean (true if the document has any "Plaza" logo or watermark)
${typeOut ? TYPE_IT_OUT : "- transcribed_questions: string (brief outline of questions found)"}
Do not include markdown quotes, only raw JSON.`;

    // Google takes up to 50 MB; a cut-off file can't be read at all, so it is sent whole
    const asParts = (all: string[], type?: string) =>
      all.map((data, i) => ({
        inline_data: { mime_type: (type && again[i] !== (i ? extra[i - 1] : fileBase64) ? type : null) ?? { pdf: "application/pdf", png: "image/png", jpg: "image/jpeg" }[kinds[i]!], data: data.replace(/\s/g, "") },
      }));
    const readingTime = typeOut ? 30000 : 45000; // finding the drawings afterwards takes up to 12 s
    const photosSent = [fileBase64, ...extra];
    const [ai, second] = checked ? [{ problem: "checked" } as const, null] : await Promise.all([
      askGemini([{ text: prompt }, ...asParts(photosSent)], true, readingTime),
      typeOut ? askGemini([...asParts(again, "image/jpeg"), { text: READ_AGAIN }], true, readingTime) : null,
    ]);
    if ("text" in ai) {
      try {
        const found = readJson(ai.text);
        if (!found || typeof found !== "object") throw new Error("not an object");
        if (found.has_plaza_watermark === true) {
          return reply(400, {
            isWatermarkedByPlaza: true,
            error: "Plaza watermark detected in paper content by AI vision scanner. Re-uploading existing Plaza documents is not permitted.",
          });
        }
        parsedData = withAi(parsedData, found);
        if (typeOut && typeof found.paper_text === "string") {
          const typed = tidy(found.paper_text);
          if (typed.replace(/\[unclear\]/gi, "").replace(/\s/g, "").length >= 40) { // less is no paper: keep the photo
            paperText = typed;
            const other = second && "text" in second ? tryJson(second.text) : null;
            const both = typeof other?.paper_text === "string" ? compareReadings(paperText, tidy(other.paper_text)) : null;
            if (both) {
              paperText = both.text;
              differences = both.differences;
              readTwice = true;
            }
            // Each drawing and the line before it, to tell them apart
            const lines = settled(paperText).split("\n").filter((l) => l.trim());
            const listed = lines.flatMap((l, i) => {
              const m = /^\s*\[Drawing (\d+)\]/.exec(l);
              return m ? [{ n: Number(m[1]), after: lines.slice(0, i).reverse().find((x) => !/^\s*\[Drawing/.test(x))?.slice(0, 200) ?? "" }] : [];
            });
            if (listed.length) {
              const boxes = await askGemini([{ text: FIND_DRAWINGS(listed.map((d) => d.after)) }, ...asParts(photosSent)], true, 12000, 5000);
              const answer = "text" in boxes ? tryJson(boxes.text, true) : null;
              drawings = readDrawings(answer, files.length)
                .filter((d) => listed[d.n - 1])
                .map((d) => {
                  const photo = open(d.photo - 1);
                  return { ...d, n: listed[d.n - 1].n, box: photo ? wholeDrawing(photo, d.box) : d.box };
                });
            }
          }
        }
        const questions = paperText ? cardLines(settled(paperText)) : found.transcribed_questions;
        extractedQuestions = typeof questions === "string" ? questions : Array.isArray(questions) ? questions.join("\n") : "";
        aiRead = true;
      } catch (e) {
        console.error("Gemini: answer wasn't usable JSON:", e instanceof Error ? e.message : e);
      }
    }
    // The AI is busy or down. Nothing is saved yet: the person can try again, or choose the stamped photo.
    if (typeOut && !checked && !aiRead) {
      return reply(200, { retry: true, message: "The AI is busy and couldn't read the paper. Your photos are still here, so you can try again." });
    }
    // What a person still has to fill in
    const missing = (["courseCode", "courseTitle", "sessionYear", "semester"] as const).filter((k) => !parsedData[k]);

    // 4. Check for duplicate Course Code + Session + Material Type in database
    const { data: samePaper } = !parsedData.courseCode || !parsedData.sessionYear || body.allowDuplicate === true
      ? { data: null }
      : await supabaseAdmin
      .from("academic_materials")
      .select("*")
      .eq("campus_id", campus.id)
      .eq("course_code", parsedData.courseCode)
      .eq("session_year", parsedData.sessionYear)
      .eq("material_type", parsedData.materialType)
      .limit(50);

    const duplicateMaterialMatch = visible(samePaper);
    if (duplicateMaterialMatch) {
      return new Response(
        JSON.stringify({
          isDuplicate: true,
          message: `A verified ${duplicateMaterialMatch.material_type === "pastQuestion" ? "past question paper" : "material"} for ${parsedData.courseCode} (${parsedData.sessionYear}) is already in the ${shortName(campus)} library.`,
          existingMaterial: duplicateMaterialMatch,
        }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // 5. Generate Official Plaza Clean Watermarked PDF
    let finalPdfDoc: PDFDocument;

    if (loadedPdfDoc) {
      finalPdfDoc = loadedPdfDoc;
    } else {
      finalPdfDoc = await PDFDocument.create();
      if (paperText) {
        // The typed paper first
        finalPdfDoc.registerFontkit(fontkit);
        const serif = await finalPdfDoc.embedFont(base64ToUint8Array(SERIF)), bold = await finalPdfDoc.embedFont(base64ToUint8Array(SERIF_BOLD));
        const has = new Set(serif.getCharacterSet());
        const say = (t: string) => printable(t, has);
        const named = (word: string, name: string) => (!name ? "" : new RegExp(`^${word}|division|school|college`, "i").test(name) ? name : `${word} of ${name}`);
        // Cut the drawings out of the photos. The photos themselves never go into the public paper.
        const pixels = new Map<number, Pixels>();
        // deno-lint-ignore no-explicit-any
        const pictures = new Map<number, any>();
        for (const d of drawings) {
          try {
            if (!pixels.has(d.photo)) {
              const photo = open(d.photo - 1);
              if (!photo) throw new Error("only upright JPEG photos can be cut"); // our apps send these
              pixels.clear();
              pixels.set(d.photo, photo);
            }
            const part = cut(pixels.get(d.photo)!, d.box);
            const image = await finalPdfDoc.embedJpg(new Uint8Array(jpeg.encode(part, 88).data));
            pictures.set(d.n, { image, width: part.width, height: part.height, share: (d.box[3] - d.box[1]) / 1000 });
          } catch (e) {
            console.error(`Drawing ${d.n}:`, e instanceof Error ? e.message : e);
          }
        }
        pixels.clear();
        const drawn = layout(
          {
            school: say(campus.name.toUpperCase()),
            faculty: say(named("Faculty", parsedData.faculty)),
            department: say(named("Department", parsedData.department)),
            exam: say([parsedData.semester, parsedData.sessionYear].filter(Boolean).join(", ")),
            course: say([parsedData.courseCode, parsedData.courseTitle].filter(Boolean).join(": ")),
          },
          parsePaper(say(settled(paperText))),
          (t, size, b) => (b ? bold : serif).widthOfTextAtSize(t, size),
          pictures,
        );
        for (const items of drawn) {
          const page = finalPdfDoc.addPage([A4.w, A4.h]);
          for (const d of items) {
            if (d.t === "text") page.drawText(d.s, { x: d.x, y: A4.h - d.y, size: d.size, font: d.bold ? bold : serif, color: rgb(0.08, 0.08, 0.08) });
            else if (d.t === "picture") page.drawImage(pictures.get(d.n).image, { x: d.x, y: A4.h - d.y, width: d.w, height: d.h });
            else page.drawLine({ start: { x: d.x1, y: A4.h - d.y1 }, end: { x: d.x2, y: A4.h - d.y2 }, thickness: 0.7, color: rgb(0.35, 0.35, 0.35) });
          }
        }
      }
      // Not typed out: each photo becomes a page
      for (const [i, bytes] of paperText ? [] : files.entries()) {
        const page = finalPdfDoc.addPage([A4.w, A4.h]);
        let photo;
        try {
          photo = kinds[i] === "png" ? await finalPdfDoc.embedPng(bytes) : await finalPdfDoc.embedJpg(bytes);
        } catch (imgErr) {
          console.warn("Could not embed photo:", imgErr);
          return reply(400, { error: `Photo ${i + 1} can't be opened. Try taking it again.` });
        }
        const turn = photoTurn(bytes), side = turn % 180 !== 0;
        const k = Math.min(535 / (side ? photo.height : photo.width), 700 / (side ? photo.width : photo.height));
        const w = photo.width * k, h = photo.height * k; // before turning
        const left = (A4.w - (side ? h : w)) / 2, low = 60 + (700 - (side ? w : h)) / 2;
        page.drawImage(photo, {
          width: w,
          height: h,
          rotate: degrees(-turn), // turns around the photo's own corner, so move it to match
          x: turn === 180 ? left + w : turn === 270 ? left + h : left,
          y: turn === 90 ? low + w : turn === 180 ? low + h : low,
        });
      }
    }

    // Embed Standard Helvetica Fonts
    const fontBold = await finalPdfDoc.embedFont(StandardFonts.HelveticaBold);
    const fontRegular = await finalPdfDoc.embedFont(StandardFonts.Helvetica);

    const pages = finalPdfDoc.getPages();
    const totalPages = pages.length;

    // Apply Plaza Branding & Anti-Tamper Watermark across all pages
    for (let i = 0; i < totalPages; i++) {
      const page = pages[i];
      const { width, height } = page.getSize();

      // ── Diagonal Anti-Tamper Security Watermark ──
      page.drawText(watermarkText(campus), {
        x: width * 0.12,
        y: height * 0.38,
        size: fitSize(
          (n) => fontBold.widthOfTextAtSize(watermarkText(campus), n),
          Math.min(width, height) * 0.038,
          Math.min((width * 0.85) / Math.cos(0.733), (height * 0.58) / Math.sin(0.733)), // to the page edge at 42 degrees
        ),
        font: fontBold,
        color: rgb(0.82, 0.68, 0.35), // Campus Amber Tint
        opacity: 0.14,
        rotate: degrees(42),
      });

      // ── Page Footer Tag ──
      page.drawText(
        `Plaza Campus Super-App • Verified Academic Library • Page ${i + 1} of ${totalPages}`,
        {
          x: 36,
          y: 20,
          size: 8.5,
          font: fontRegular,
          color: rgb(0.45, 0.45, 0.45),
          opacity: 0.75,
        }
      );
    }

    // ── First Page Official Plaza Top Banner ──
    const firstPage = pages[0];
    const { width: fWidth, height: fHeight } = firstPage.getSize();

    // Top banner background
    firstPage.drawRectangle({
      x: 20,
      y: fHeight - 56,
      width: fWidth - 40,
      height: 44,
      color: rgb(0.08, 0.08, 0.08), // Dark Luxury Theme
      opacity: 0.92,
      borderColor: rgb(0.85, 0.65, 0.2), // Gold / Amber border
      borderWidth: 1.2,
    });

    // Top banner title
    const banner = bannerText(campus);
    firstPage.drawText(banner, {
      x: 32,
      y: fHeight - 30,
      size: fitSize((n) => fontBold.widthOfTextAtSize(banner, n), 9.5, fWidth - 64),
      font: fontBold,
      color: rgb(0.96, 0.78, 0.28), // Amber gold
    });

    // Sub-banner info
    const subText = pdfText([
      [parsedData.courseCode, parsedData.courseTitle.slice(0, 36)].filter(Boolean).join(": "),
      [parsedData.sessionYear, parsedData.semester].filter(Boolean).join(" "),
      `Contributed by: ${uploaderName}`,
    ].filter(Boolean).join("  |  "));
    firstPage.drawText(subText, {
      x: 32,
      y: fHeight - 46,
      size: fitSize((n) => fontRegular.widthOfTextAtSize(subText, n), 7.5, fWidth - 64),
      font: fontRegular,
      color: rgb(0.9, 0.9, 0.9),
    });

    // ── Set Tamper-Proof Metadata ──
    finalPdfDoc.setProducer("Plaza Campus Super-App");
    finalPdfDoc.setKeywords(["plaza_verified", `${campus.id}_archive`, fileHash]);
    finalPdfDoc.setTitle([parsedData.courseCode, parsedData.courseTitle, parsedData.sessionYear].filter(Boolean).join(" - ") || "Plaza study material");
    finalPdfDoc.setAuthor(`Plaza Student Community (${uploaderName})`);

    // 6. Save Watermarked PDF Bytes
    const watermarkedPdfBytes = await finalPdfDoc.save();

    // Format file size string
    const sizeInKb = (watermarkedPdfBytes.length / 1024).toFixed(1);
    const sizeInMb = (watermarkedPdfBytes.length / (1024 * 1024)).toFixed(1);
    const fileSizeStr = watermarkedPdfBytes.length > 1024 * 1024 ? `${sizeInMb} MB` : `${sizeInKb} KB`;

    // 7. Upload Clean Watermarked PDF directly to Supabase Storage
    const cleanCourseTag = (parsedData.courseCode || "PAPER").replace(/[^A-Za-z0-9]/g, "_").toUpperCase();
    const storageFileName = `verified/${cleanCourseTag}_${Date.now()}_plaza_verified.pdf`;

    // marketplace-photos is the fallback if academic-docs refuses the file
    let finalFileUrl = "";
    for (const bucket of ["academic-docs", "marketplace-photos"]) {
      const { error } = await supabaseAdmin.storage.from(bucket).upload(storageFileName, watermarkedPdfBytes, {
        contentType: "application/pdf",
        cacheControl: "31536000",
        upsert: true,
      });
      if (!error) {
        finalFileUrl = publicFileUrl(bucket, storageFileName, Deno.env.get("SUPABASE_PUBLIC_URL"));
        break;
      }
      console.error(`Storage upload error (${bucket}):`, error);
    }
    // 8. Keep the original photos where only admins can open them
    const photos: string[] = [];
    if (paperText || typeOut) {
      for (const [i, bytes] of files.entries()) {
        const path = `${fileHash}/${i + 1}.${kinds[i]}`;
        const { error } = await supabaseAdmin.storage.from("paper-photos").upload(path, bytes, { contentType: kinds[i] === "png" ? "image/png" : "image/jpeg", upsert: true });
        if (error) console.error("Original photo not kept:", error);
        else photos.push(path);
      }
    }
    if (!finalFileUrl) return reply(500, { error: "The stamped paper couldn't be saved. Please try again." });

    return new Response(
      JSON.stringify({
        success: true,
        processedFileUrl: finalFileUrl,
        fileFormat: "PDF",
        fileSize: fileSizeStr,
        fileHash: fileHash,
        aiRead,
        missing,
        paperText, // the typed paper, to check against the photo; empty when the photo itself was stamped
        drawings,
        paper: photos.length ? { text: paperText, drawings, photos, blurry } : null, // saved with the paper, for the admin who checks it
        unclear: unclearCount(paperText),
        differences, // places marked [check: ... ¦ ...], where the two readings differ
        readTwice: checked || readTwice, // false: only one reading, so nothing was compared
        blurry,
        extractedMetadata: {
          courseCode: parsedData.courseCode,
          courseTitle: parsedData.courseTitle,
          faculty: parsedData.faculty,
          department: parsedData.department,
          level: parsedData.level,
          sessionYear: parsedData.sessionYear,
          semester: parsedData.semester,
          materialType: parsedData.materialType,
          summary: parsedData.courseCode
            ? `${{ pastQuestion: "Past questions", handout: "Handout", summary: "Summary", textbook: "Textbook" }[parsedData.materialType]} for ${parsedData.courseCode}${parsedData.courseTitle ? ` (${parsedData.courseTitle})` : ""}. For ${shortName(campus)} students.`
            : "",
          transcribedQuestions: extractedQuestions,
        },
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (err) {
    console.error("process-academic-material error:", err);
    return new Response(
      JSON.stringify({ error: err instanceof Error ? err.message : String(err) }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});
