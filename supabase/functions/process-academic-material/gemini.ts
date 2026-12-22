// Asks Gemini. Tries the next model if Google has retired one, and says why it failed instead of hiding it.

export type AiResult = { text: string } | { problem: "no_key" | "failed" };

const MODELS = ["gemini-3.5-flash", "gemini-3.1-flash-lite"];

// deno-lint-ignore no-explicit-any
export async function askGemini(parts: any[], json = false): Promise<AiResult> {
  const key = Deno.env.get("GEMINI_API_KEY");
  if (!key) {
    console.error("Gemini: GEMINI_API_KEY is not set");
    return { problem: "no_key" };
  }
  const own = Deno.env.get("GEMINI_MODEL");
  for (const model of own ? [own, ...MODELS] : MODELS) {
    try {
      const res = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`, {
        method: "POST",
        headers: { "Content-Type": "application/json", "x-goog-api-key": key },
        body: JSON.stringify({ contents: [{ parts }], ...(json ? { generationConfig: { responseMimeType: "application/json" } } : {}) }),
        signal: AbortSignal.timeout(45000),
      });
      if (res.ok) {
        const data = await res.json();
        // deno-lint-ignore no-explicit-any
        const text = (data.candidates?.[0]?.content?.parts ?? []).map((p: any) => (p.thought ? "" : p.text ?? "")).join("").trim();
        if (text) return { text };
        console.error(`Gemini ${model}: empty answer`);
        return { problem: "failed" };
      }
      console.error(`Gemini ${model}: ${res.status} ${(await res.text()).slice(0, 300)}`);
      if (res.status !== 404) return { problem: "failed" };
    } catch (e) {
      console.error(`Gemini ${model}:`, e instanceof Error ? e.message : e);
      return { problem: "failed" };
    }
  }
  return { problem: "failed" };
}
