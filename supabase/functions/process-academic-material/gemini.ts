// Asks Gemini. Tries the next model if one is retired, busy or too slow, and says why it failed instead of hiding it.

export type AiResult = { text: string } | { problem: "no_key" | "failed" };

const MODELS = ["gemini-3.1-flash-lite", "gemini-3.5-flash"];

// deno-lint-ignore no-explicit-any
export async function askGemini(parts: any[], json = false): Promise<AiResult> {
  const key = Deno.env.get("GEMINI_API_KEY");
  if (!key) {
    console.error("Gemini: GEMINI_API_KEY is not set");
    return { problem: "no_key" };
  }
  const own = Deno.env.get("GEMINI_MODEL");
  const limit = json ? 25000 : 12000; // per model; papers take longer than questions
  for (const model of new Set(own ? [own, ...MODELS] : MODELS)) {
    try {
      const res = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`, {
        method: "POST",
        headers: { "Content-Type": "application/json", "x-goog-api-key": key },
        body: JSON.stringify({ contents: [{ parts }], ...(json ? { generationConfig: { responseMimeType: "application/json" } } : {}) }),
        signal: AbortSignal.timeout(limit),
      });
      if (res.ok) {
        const data = await res.json();
        // deno-lint-ignore no-explicit-any
        const text = (data.candidates?.[0]?.content?.parts ?? []).map((p: any) => (p.thought ? "" : p.text ?? "")).join("").trim();
        if (text) return { text };
        console.error(`Gemini ${model}: empty answer`);
        continue;
      }
      console.error(`Gemini ${model}: ${res.status} ${(await res.text()).slice(0, 300)}`);
      // Retired, busy or down: another model may answer. Anything else (a bad key or file) fails on all of them.
      if (![404, 408, 429].includes(res.status) && res.status < 500) return { problem: "failed" };
    } catch (e) {
      console.error(`Gemini ${model}:`, e instanceof Error ? e.message : e);
    }
  }
  return { problem: "failed" };
}
