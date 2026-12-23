// Runs the real function on the made-up photos. The AI is real when GEMINI_API_KEY is set; the database and storage are stand-ins,
// so nothing live is read or written. Run with real_ai.sh. Without a key it uses the expected words, to show the layout only.
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
const env = process.env, here = env.PHOTOS!, out = env.OUT!, g = globalThis as any;
mkdirSync(out, { recursive: true });
const want = JSON.parse(readFileSync(`${here}/expected.json`, "utf8"));
g.Deno = { env: { get: (k: string) => (k === "GEMINI_API_KEY" ? env.GEMINI_API_KEY || "none" : k === "GEMINI_MODEL" ? env.GEMINI_MODEL || undefined : k.includes("SERVICE") ? "svc" : undefined) } };
let pdf: Uint8Array, now = "";
const campus = { id: "sample", name: "Sample University", short_name: "SAMPLE" };
g.createClient = () => ({
  from: (t: string) => { const q: any = { select: () => q, eq: () => q, limit: () => q, maybeSingle: async () => ({ data: t === "campuses" ? campus : null, error: null }), then: (f: any) => f({ data: [], error: null }) }; return q; },
  storage: { from: (b: string) => ({ upload: async (_: string, x: Uint8Array) => { if (b !== "paper-photos") pdf = x; return { error: null }; } }) },
});
// MISREAD=1 plays back the mistakes the real AI made on 23 December, to show that this test catches them.
const wrong = (t: string) => t.replace("10⁻¹", "10⁻³").replace("H₃O⁺", "HO2");
if (!env.GEMINI_API_KEY) {
  g.fetch = async (_: string, o: any) => {
    const asked = String(o.body), find = asked.includes("find the box"), bad = env.MISREAD === "1";
    const text = want[now].text.replace("in Fig. 1. [6 marks]", "in Fig. 1. [6 marks]\n[Drawing 1: a plant cell with nucleus A, vacuole B and cell wall C]");
    return new Response(JSON.stringify({ candidates: [{ content: { parts: [{ text: JSON.stringify(find ? [{ n: 1, photo: 1, box_2d: bad ? [300, 400, 400, 500] : [240, 206, 452, 695] }] : {
      course_code: { pages: "BIO 102", drawing: "BIO 201" }[now] ?? "BIO 101", course_title: { pages: "Botany", drawing: "Cell Biology" }[now] ?? "General Biology", faculty: "Science", department: "Biological Sciences",
      session_year: "2022/2023", semester: "First Semester", level: "100 Level", material_type: "pastQuestion", paper_text: bad ? wrong(text) : text }) }] } }] }));
  };
}
await import("./index.ts");
const { compareReadings, settled, isExact, CHECK } = await import("./paper.ts");
const times = Math.max(1, Number(env.TIMES ?? 3)), CELL = [240, 206, 452, 695]; // where the drawing really is
console.log(env.GEMINI_API_KEY ? `Real AI, each photo ${times} times` : "No key: layout only, the words are the expected ones");
let failed = 0, calls = 0;
const send = g.fetch;
g.fetch = (...a: any[]) => (calls++, send(...a));
const fail = (t: string) => { failed++; console.log(`   FAIL ${t}`); };
const plain = (t: string) => t.replace(/\[drawing[^\]]*\]\n?/gi, "").replace(/\s*\|\s*/g, " | ").trim();

/** Wrong words that nobody would be warned about. Numbers and formulas are the serious ones. */
const caption = /^(?:fig|figure)?\.? ?1:? ?a plant cell$/i;
function silent(got: string, expected: string) {
  const all = compareReadings(plain(settled(got)), plain(expected));
  if (!all) return { exact: ["the whole text is different"], other: [] as string[] };
  const exact: string[] = [], other: string[] = [];
  for (const [, x, y] of all.text.matchAll(CHECK)) {
    const has = x.split(" ").filter((w) => w !== "?" && w !== "↵" && w !== "nothing"), should = y.split(" ").filter((w) => w !== "↵" && w !== "nothing");
    const extra = has.filter((w) => !should.includes(w)), gone = x.split(" ").includes("?") ? [] : should.filter((w) => !has.includes(w));
    if (!extra.length && caption.test(gone.join(" "))) other.push("the caption is left out; it is still in the picture");
    else if (extra.length || gone.length) ([...extra, ...gone].some(isExact) ? exact : other).push(`"${x}" should be "${y}"`);
  }
  return { exact, other };
}

const ask = async (w: any, more = {}) => {
  const [first, ...rest] = w.photos.map((p: string) => readFileSync(`${here}/${p}`).toString("base64"));
  const at = Date.now();
  const r = await g.handler(new Request("http://x", { method: "POST", headers: { Authorization: "Bearer svc" }, body: JSON.stringify({ campusId: "sample", fileName: "IMG_1.jpg", fileBase64: first, extraPages: rest, typeOut: true, ...more }) }));
  return { b: await r.json(), s: (Date.now() - at) / 1000 };
};
for (const [name, w] of Object.entries<any>(want)) {
  now = name;
  if (name === "blurry") { // must be refused, before the AI is asked
    calls = 0;
    for (const more of [{}, { useBlurry: true }, { photoOnly: true }]) {
      pdf = undefined as any;
      const { b } = await ask(w, more);
      if (b.success || b.retake?.join() !== "1" || pdf) fail("the blurry photo was accepted");
      else if (more === undefined || !Object.keys(more).length) console.log(`blurry: refused: ${b.message}`);
    }
    if (calls) fail(`the AI was asked ${calls} times about a refused photo`);
    continue;
  }
  for (let run = 1; run <= times; run++) {
    if (env.GEMINI_API_KEY) await new Promise((r) => setTimeout(r, 3000)); // stay under the calls allowed per minute
    const { b, s } = await ask(w), file = `${out}/${name}_${run}`;
    if (b.success && pdf!) writeFileSync(`${file}.pdf`, pdf);
    writeFileSync(`${file}.txt`, `${b.paperText || JSON.stringify(b)}\n\nDrawings: ${JSON.stringify(b.drawings)}\n\nCards:\n${b.extractedMetadata?.transcribedQuestions}`);
    console.log(`${name} ${run}: ${b.paperText ? "typed" : "NOT typed"}, ${s.toFixed(1)} s, read twice: ${b.readTwice ? "yes" : "NO"}, ${b.differences ?? 0} places to choose, ${b.unclear ?? 0} unclear, ${b.extractedMetadata?.courseCode} ${b.extractedMetadata?.sessionYear}`);
    if (!b.paperText) { fail(`not typed: ${b.message ?? "see the text file"}`); continue; }
    if (s > 35) fail("took over 35 s");
    if (!b.readTwice) fail("read only once, so nothing was compared");
    for (const [, x, y] of b.paperText.matchAll(CHECK)) console.log(`   marked for the checker: ${x}  or  ${y}`);
    const { exact, other } = silent(b.paperText, w.text);
    exact.forEach((x) => fail(`number or formula wrong and not marked: ${x}`));
    other.forEach((x) => console.log(`   word wrong and not marked: ${x}`));
    // The drawing question asks for these names, so they may be nowhere in what the app gets or saves
    const leak = w.drawings ? JSON.stringify(b).match(/nucle\w*|vacuole|cell wall|cytoplasm|membrane|mitochond\w*/i) : null;
    if (leak) fail(`an answer is given away: "${leak[0]}"`);
    if (b.paperText.split("\n").some((l: string) => /^\s*\|.*\|\s*$/.test(l))) fail("a table row still has outer | marks");
    if ((b.drawings?.length ?? 0) !== w.drawings) fail(`${b.drawings?.length ?? 0} drawings, should be ${w.drawings}`);
    for (const d of w.drawings ? b.drawings ?? [] : []) {
      const off = CELL.map((v, i) => (i < 2 ? d.box[i] - v : v - d.box[i])); // above 0: cut into the drawing
      console.log(`   drawing box ${d.box}, real ${CELL}`);
      if (off.some((v) => v > 4)) fail("the drawing is cut off");
      if (off.some((v) => v < -30)) console.log("   the box is much bigger than the drawing: other text may be inside");
    }
  }
}
console.log(failed ? `\n${failed} FAILED` : "\nAll good");
process.exitCode = failed ? 1 : 0;
