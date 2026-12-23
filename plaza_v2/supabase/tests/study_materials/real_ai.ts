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
if (!env.GEMINI_API_KEY) {
  g.fetch = async () => new Response(JSON.stringify({ candidates: [{ content: { parts: [{ text: JSON.stringify({
    course_code: { pages: "BIO 102", drawing: "BIO 201" }[now] ?? "BIO 101", course_title: { pages: "Botany", drawing: "Cell Biology" }[now] ?? "General Biology", faculty: "Science", department: "Biological Sciences",
    session_year: "2022/2023", semester: "First Semester", level: "100 Level", material_type: "pastQuestion",
    paper_text: want[now].text.replace("in Fig. 1. [6 marks]", "in Fig. 1. [6 marks]\n[Drawing 1: a plant cell with parts labelled A, B and C]"),
    drawings: want[now].drawings ? [{ n: 1, photo: 1, box_2d: [238, 205, 452, 700] }] : [] }) }] } }] }));
}
await import("./index.ts");
const words = (t: string) => t.toLowerCase().replace(/\[drawing[^\]]*\]/g, " ").split(/[\s|]+/).filter(Boolean);
console.log(env.GEMINI_API_KEY ? "Real AI" : "No key: layout only, the words are the expected ones");
for (const [name, w] of Object.entries<any>(want)) {
  now = name;
  const [first, ...rest] = w.photos.map((p: string) => readFileSync(`${here}/${p}`).toString("base64"));
  const at = Date.now();
  const r = await g.handler(new Request("http://x", { method: "POST", headers: { Authorization: "Bearer svc" }, body: JSON.stringify({ campusId: "sample", fileName: "IMG_1.jpg", fileBase64: first, extraPages: rest, typeOut: true }) }));
  const b = await r.json(), got = words(b.paperText ?? ""), left = [...got];
  const missing = words(w.text).filter((x) => { const i = left.indexOf(x); if (i >= 0) left.splice(i, 1); return i < 0; });
  if (pdf!) writeFileSync(`${out}/${name}.pdf`, pdf);
  writeFileSync(`${out}/${name}.txt`, `${b.paperText || JSON.stringify(b)}\n\nDrawings: ${JSON.stringify(b.drawings)}\n\nCards:\n${b.extractedMetadata?.transcribedQuestions}`);
  console.log(`${name}: ${b.paperText ? "typed" : "NOT typed"}, ${((Date.now() - at) / 1000).toFixed(1)} s, ${b.unclear ?? 0} unclear, drawings ${b.drawings?.length ?? 0} of ${w.drawings}, session ${b.extractedMetadata?.sessionYear}, ${b.extractedMetadata?.courseCode}`);
  console.log(`   expected words not found (${missing.length}): ${missing.slice(0, 25).join(" ")}`);
  console.log(`   words that shouldn't be there (${left.length}): ${left.slice(0, 25).join(" ")}`);
}
