// ==============================================================================
// PLAZA PRO — SUPABASE EDGE FUNCTION: process-academic-material
// Premium AI-Powered Academic Document Scanning, Metadata Extraction,
// Duplicate Detection, Watermark Detection & Clean Paper Watermarking.
// Operating for: BT-LINKS CYBER VENTURES / FULAFIA Campus Super-App
// ==============================================================================

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.8";
import { PDFDocument, rgb, StandardFonts, degrees } from "https://esm.sh/pdf-lib";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") || "https://uroekdmwwuqfllalhbma.supabase.co";
const SUPABASE_ANON_KEY = Deno.env.get("APP_ANON_KEY") || Deno.env.get("SUPABASE_ANON_KEY");
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("APP_SERVICE_ROLE_KEY") || Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
const GEMINI_API_KEY = Deno.env.get("GEMINI_API_KEY");

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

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

// Intelligent regex heuristic parser for Nigerian Universities
function parseMetadataHeuristics(rawName: string, textSnippet: string = "") {
  const combined = `${rawName} ${textSnippet}`.replace(/[_\-]/g, " ");

  // 1. Course Code Detection (e.g. GST 111, BIO 102, CSC 201, MTH 111, CMP 201)
  const codeRegex = /\b([A-Za-z]{2,4})\s*(\d{3})\b/i;
  const codeMatch = combined.match(codeRegex);
  let courseCode = "GST 111";
  let level = "100 Level";

  if (codeMatch) {
    const prefix = codeMatch[1].toUpperCase();
    const num = codeMatch[2];
    courseCode = `${prefix} ${num}`;
    if (num.startsWith("1")) level = "100 Level";
    else if (num.startsWith("2")) level = "200 Level";
    else if (num.startsWith("3")) level = "300 Level";
    else if (num.startsWith("4")) level = "400 Level";
    else if (num.startsWith("5")) level = "500 Level";
  }

  // 2. Academic Session (e.g. 2023/2024, 2022/2023)
  const sessionRegex = /\b(20\d{2}\s*[\/\-]\s*20\d{2})\b/;
  const sessionMatch = combined.match(sessionRegex);
  const sessionYear = sessionMatch ? sessionMatch[1].replace(/\s+/g, "") : "2023/2024";

  // 3. Semester (First / Second)
  let semester = "First Semester";
  if (/second\s*sem|2nd\s*sem/i.test(combined)) {
    semester = "Second Semester";
  }

  // 4. Material Type
  let materialType = "pastQuestion";
  if (/handout|lecture\s*note|slides|module/i.test(combined)) {
    materialType = "handout";
  } else if (/summary|revision|exam\s*prep/i.test(combined)) {
    materialType = "summary";
  } else if (/textbook|reference\s*book/i.test(combined)) {
    materialType = "textbook";
  }

  // 5. Faculty & Department Mapping from Course Code Prefix
  let faculty = "Science";
  let department = "Computer Science";
  const prefix = courseCode.split(" ")[0].toUpperCase();

  if (prefix === "GST" || prefix === "GNS") {
    faculty = "General Studies & Humanities";
    department = "General Studies Division";
  } else if (["CSC", "CMP", "MTH", "PHY", "CHM", "BIO", "STA", "ZOO", "BOT"].includes(prefix)) {
    faculty = "Science";
    department = prefix === "CSC" || prefix === "CMP" ? "Computer Science"
      : prefix === "MTH" ? "Mathematics"
      : prefix === "PHY" ? "Physics"
      : prefix === "CHM" ? "Chemistry"
      : "Biological Sciences";
  } else if (["ECO", "SOC", "POL", "PSY", "MC", "GEO"].includes(prefix)) {
    faculty = "Social Sciences";
    department = prefix === "ECO" ? "Economics"
      : prefix === "POL" ? "Political Science"
      : prefix === "SOC" ? "Sociology"
      : "Mass Communication";
  } else if (["ANA", "PHS", "BCH", "MED", "NUR", "MLS"].includes(prefix)) {
    faculty = "Basic Medical Sciences";
    department = prefix === "BCH" ? "Biochemistry"
      : prefix === "ANA" ? "Anatomy"
      : prefix === "PHS" ? "Physiology"
      : "Nursing Science";
  } else if (["AGR", "ANP", "CRP", "AEC"].includes(prefix)) {
    faculty = "Agriculture";
    department = "Agricultural Economics & Extension";
  } else if (["ACC", "BUS", "BA", "PAD"].includes(prefix)) {
    faculty = "Management Sciences";
    department = prefix === "ACC" ? "Accounting" : "Business Administration";
  } else if (["ENG", "HIS", "TH", "FRN"].includes(prefix)) {
    faculty = "Arts & Humanities";
    department = prefix === "ENG" ? "English & Literary Studies" : "History & International Studies";
  }

  // 6. Course Title
  const cleanTitle = rawName
    .replace(/\.[a-zA-Z0-9]+$/, "")
    .replace(/[_\-]/g, " ")
    .replace(/\b([A-Za-z]{2,4})\s*(\d{3})\b/gi, "")
    .replace(/\b(20\d{2}[\/\-]20\d{2})\b/g, "")
    .replace(/\b(past\s*questions?|pq|handout|exam|test|first\s*semester|second\s*semester)\b/gi, "")
    .trim();

  const courseTitle = cleanTitle.length > 3 ? cleanTitle : `${courseCode} Comprehensive Study Material`;

  return {
    courseCode,
    courseTitle,
    faculty,
    department,
    level,
    sessionYear,
    semester,
    materialType,
    summary: `Verified ${materialType === "pastQuestion" ? "Past Examination Questions" : materialType} for ${courseCode} (${courseTitle}). Standardized for FULAFIA students.`,
  };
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
    if (
      (SUPABASE_SERVICE_ROLE_KEY && (token === SUPABASE_SERVICE_ROLE_KEY || apiKey === SUPABASE_SERVICE_ROLE_KEY)) ||
      (SUPABASE_ANON_KEY && (token === SUPABASE_ANON_KEY || apiKey === SUPABASE_ANON_KEY))
    ) {
      isAuthorized = true;
    }

    if (!isAuthorized && (token || apiKey)) {
      try {
        const candidate = token || apiKey;
        const parts = candidate.split(".");
        if (parts.length === 3) {
          const payload = JSON.parse(atob(parts[1]));
          if (payload.iss === "supabase" && payload.ref === "uroekdmwwuqfllalhbma") {
            isAuthorized = true;
          }
        }
      } catch (_) {}
    }

    if (!isAuthorized) {
      return new Response(
        JSON.stringify({ error: "Unauthorized access: Invalid API credentials." }),
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const body = await req.json();

    // ── ACTION: AI Question Solver & Academic Assistant ──
    if (body.action === "solve-question" || body.action === "explain-question") {
      const {
        courseCode = "GST 111",
        courseTitle = "General Studies",
        question = "",
        mode = "step-by-step",
        campusId = "fulafia",
      } = body;

      if (!question || typeof question !== "string" || question.trim().length === 0) {
        return new Response(
          JSON.stringify({ error: "Please provide a valid question or topic to explain." }),
          { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      let explanationText = "";

      if (GEMINI_API_KEY) {
        try {
          const geminiUrl = `https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent?key=${GEMINI_API_KEY}`;
          const prompt = `You are the Plaza Academic AI Study Buddy for Nigerian University students (${campusId.toUpperCase()}).
Course: ${courseCode} - ${courseTitle}
Mode: ${mode}
Exam Question / Topic:
"${question}"

Provide a clear, high-scoring university examination solution:
1. **Direct Model Answer**: Step-by-step clear explanation or derivation.
2. **Key Terms & Marking Points**: Core keywords, definitions, or formulas lecturers look for when awarding full marks.
3. **Common Pitfalls**: Common exam traps or errors students make in this question.
Keep the explanation focused, engaging, and structured with clean markdown bullets.`;

          const geminiPayload = {
            contents: [
              {
                parts: [{ text: prompt }],
              },
            ],
          };

          const geminiRes = await fetch(geminiUrl, {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify(geminiPayload),
          });

          if (geminiRes.ok) {
            const geminiData = await geminiRes.json();
            explanationText = geminiData.candidates?.[0]?.content?.parts?.[0]?.text?.trim() || "";
          }
        } catch (gemErr) {
          console.warn("Gemini study assistant error:", gemErr);
        }
      }

      if (!explanationText) {
        // Fallback structured study response
        explanationText = `### ${courseCode}: Key Academic Analysis\n\n` +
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
        }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const {
      fileBase64,
      fileName,
      fileType = "application/pdf",
      uploaderName = "Campus Student",
      uploaderId,
      campusId = "fulafia",
    } = body;

    if (!fileBase64 || !fileName) {
      return new Response(
        JSON.stringify({ error: "Missing file payload or file name." }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const supabaseAdmin = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);
    const rawBytes = base64ToUint8Array(fileBase64);

    // 1. Calculate File SHA-256 Hash for duplicate protection
    const fileHash = await computeHash(rawBytes);

    // Check if an identical file hash already exists in academic_materials
    const { data: existingHashMatch } = await supabaseAdmin
      .from("academic_materials")
      .select("id, course_code, course_title, session_year, file_url")
      .eq("file_hash", fileHash)
      .maybeSingle();

    if (existingHashMatch) {
      return new Response(
        JSON.stringify({
          isDuplicate: true,
          message: `This exact document already exists in the Plaza Academic Archive (${existingHashMatch.course_code} - ${existingHashMatch.course_title}).`,
          existingMaterial: existingHashMatch,
        }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // 2. Inspect for Existing Plaza Watermark or Producer Tag
    let isWatermarkedByPlaza = false;
    let loadedPdfDoc: PDFDocument | null = null;
    const isPdf = fileName.toLowerCase().endsWith(".pdf") || fileType.includes("pdf");

    if (isPdf) {
      try {
        loadedPdfDoc = await PDFDocument.load(rawBytes, { ignoreEncryption: true });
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
        console.warn("Could not inspect raw PDF metadata:", pdfErr);
      }
    }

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
    let parsedData = parseMetadataHeuristics(fileName);
    let extractedQuestions = "";

    if (GEMINI_API_KEY) {
      try {
        const geminiUrl = `https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent?key=${GEMINI_API_KEY}`;
        const mimeType = isPdf ? "application/pdf" : "image/jpeg";
        const prompt = `Analyze this Nigerian university academic paper (FULAFIA).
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
- transcribed_questions: string (brief outline of questions found)
Do not include markdown quotes, only raw JSON.`;

        const geminiPayload = {
          contents: [
            {
              parts: [
                { text: prompt },
                {
                  inline_data: {
                    mime_type: mimeType,
                    data: fileBase64.substring(0, 1024 * 1024 * 4), // 4MB first chunk
                  },
                },
              ],
            },
          ],
        };

        const geminiRes = await fetch(geminiUrl, {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify(geminiPayload),
        });

        if (geminiRes.ok) {
          const geminiData = await geminiRes.json();
          const rawText = geminiData.candidates?.[0]?.content?.parts?.[0]?.text?.trim() || "";
          const cleanJsonText = rawText.replace(/^```json/i, "").replace(/```$/, "").trim();
          const aiJson = JSON.parse(cleanJsonText);

          if (aiJson.has_plaza_watermark === true) {
            return new Response(
              JSON.stringify({
                isWatermarkedByPlaza: true,
                error: "Plaza watermark detected in paper content by AI vision scanner. Re-uploading existing Plaza documents is not permitted.",
              }),
              { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
            );
          }

          if (aiJson.course_code) parsedData.courseCode = aiJson.course_code.toUpperCase();
          if (aiJson.course_title) parsedData.courseTitle = aiJson.course_title;
          if (aiJson.faculty) parsedData.faculty = aiJson.faculty;
          if (aiJson.department) parsedData.department = aiJson.department;
          if (aiJson.level) parsedData.level = aiJson.level;
          if (aiJson.session_year) parsedData.sessionYear = aiJson.session_year;
          if (aiJson.semester) parsedData.semester = aiJson.semester;
          if (aiJson.material_type) parsedData.materialType = aiJson.material_type;
          if (aiJson.transcribed_questions) extractedQuestions = aiJson.transcribed_questions;
        }
      } catch (geminiErr) {
        console.warn("Gemini vision extraction fallback to heuristics:", geminiErr);
      }
    }

    // 4. Check for duplicate Course Code + Session + Material Type in database
    const { data: duplicateMaterialMatch } = await supabaseAdmin
      .from("academic_materials")
      .select("id, course_code, course_title, session_year, material_type, file_url")
      .eq("course_code", parsedData.courseCode)
      .eq("session_year", parsedData.sessionYear)
      .eq("material_type", parsedData.materialType)
      .maybeSingle();

    if (duplicateMaterialMatch) {
      return new Response(
        JSON.stringify({
          isDuplicate: true,
          message: `A verified ${duplicateMaterialMatch.material_type === "pastQuestion" ? "past question paper" : "material"} for ${parsedData.courseCode} (${parsedData.sessionYear}) is already available in the Plaza library.`,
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
      // If photo was uploaded (JPG/PNG), wrap onto clean A4 pages
      finalPdfDoc = await PDFDocument.create();
      const page = finalPdfDoc.addPage([595.28, 841.89]); // Standard A4 in points
      try {
        const isPng = fileName.toLowerCase().endsWith(".png");
        const embeddedImg = isPng
          ? await finalPdfDoc.embedPng(rawBytes)
          : await finalPdfDoc.embedJpg(rawBytes);

        // Scale image to fit within margins
        const imgDims = embeddedImg.scaleToFit(535, 700);
        page.drawImage(embeddedImg, {
          x: (595.28 - imgDims.width) / 2,
          y: 60 + (700 - imgDims.height) / 2,
          width: imgDims.width,
          height: imgDims.height,
        });
      } catch (imgErr) {
        console.warn("Could not embed image in PDF:", imgErr);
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
      const watermarkText = "PLAZA VERIFIED • FULAFIA ACADEMIC ARCHIVE • DO NOT RE-UPLOAD";
      page.drawText(watermarkText, {
        x: width * 0.12,
        y: height * 0.38,
        size: Math.min(width, height) * 0.038,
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
    firstPage.drawText("FEDERAL UNIVERSITY OF LAFIA  •  PLAZA ACADEMIC ARCHIVE", {
      x: 32,
      y: fHeight - 30,
      size: 9.5,
      font: fontBold,
      color: rgb(0.96, 0.78, 0.28), // Amber gold
    });

    // Sub-banner info
    const subText = `${parsedData.courseCode}: ${parsedData.courseTitle.slice(0, 36)}  |  ${parsedData.sessionYear} ${parsedData.semester}  |  Contributed by: ${uploaderName}`;
    firstPage.drawText(subText, {
      x: 32,
      y: fHeight - 46,
      size: 7.5,
      font: fontRegular,
      color: rgb(0.9, 0.9, 0.9),
    });

    // ── Set Tamper-Proof Metadata ──
    finalPdfDoc.setProducer("Plaza Campus Super-App");
    finalPdfDoc.setKeywords(["plaza_verified", "fulafia_archive", fileHash, campusId]);
    finalPdfDoc.setTitle(`${parsedData.courseCode} - ${parsedData.courseTitle} (${parsedData.sessionYear})`);
    finalPdfDoc.setAuthor(`Plaza Student Community (${uploaderName})`);

    // 6. Save Watermarked PDF Bytes
    const watermarkedPdfBytes = await finalPdfDoc.save();

    // Format file size string
    const sizeInKb = (watermarkedPdfBytes.length / 1024).toFixed(1);
    const sizeInMb = (watermarkedPdfBytes.length / (1024 * 1024)).toFixed(1);
    const fileSizeStr = watermarkedPdfBytes.length > 1024 * 1024 ? `${sizeInMb} MB` : `${sizeInKb} KB`;

    // 7. Upload Clean Watermarked PDF directly to Supabase Storage
    const cleanCourseTag = parsedData.courseCode.replace(/[^A-Za-z0-9]/g, "_").toUpperCase();
    const storageFileName = `verified/${cleanCourseTag}_${Date.now()}_plaza_verified.pdf`;

    const { error: uploadError } = await supabaseAdmin.storage
      .from("academic-docs")
      .upload(storageFileName, watermarkedPdfBytes, {
        contentType: "application/pdf",
        cacheControl: "31536000",
        upsert: true,
      });

    let finalFileUrl = "";
    if (!uploadError) {
      finalFileUrl = `${SUPABASE_URL}/storage/v1/object/public/academic-docs/${storageFileName}`;
    } else {
      console.error("Storage upload error:", uploadError);
      // Fallback url through marketplace-photos bucket if academic-docs has upload permissions issue
      await supabaseAdmin.storage.from("marketplace-photos").upload(storageFileName, watermarkedPdfBytes, {
        contentType: "application/pdf",
        upsert: true,
      });
      finalFileUrl = `${SUPABASE_URL}/storage/v1/object/public/marketplace-photos/${storageFileName}`;
    }

    return new Response(
      JSON.stringify({
        success: true,
        processedFileUrl: finalFileUrl,
        fileFormat: "PDF",
        fileSize: fileSizeStr,
        fileHash: fileHash,
        extractedMetadata: {
          courseCode: parsedData.courseCode,
          courseTitle: parsedData.courseTitle,
          faculty: parsedData.faculty,
          department: parsedData.department,
          level: parsedData.level,
          sessionYear: parsedData.sessionYear,
          semester: parsedData.semester,
          materialType: parsedData.materialType,
          summary: parsedData.summary,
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
