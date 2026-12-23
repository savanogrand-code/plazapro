// Asks Gemini. Tries the next model if one is retired, busy or too slow, and says why it failed instead of hiding it.

export type AiResult = { text: string } | { problem: "no_key" | "failed" };

const MODELS = ["gemini-3.1-flash-lite", "gemini-3.5-flash"];

// deno-lint-ignore no-explicit-any
export async function askGemini(parts: any[], json = false, most = json ? 50000 : 24000): Promise<AiResult> {
  const key = Deno.env.get("GEMINI_API_KEY");
  if (!key) {
    console.error("Gemini: GEMINI_API_KEY is not set");
    return { problem: "no_key" };
  }
  const own = Deno.env.get("GEMINI_MODEL");
  // The server stops a call after about a minute, so all tries share 50 s (papers) or 24 s (questions).
  // Typing out a long paper is slow: the first model may use most of it.
  const end = Date.now() + most;
  const limit = json ? Math.min(35000, most * 0.7) : 12000;
  for (const model of new Set(own ? [own, ...MODELS] : MODELS)) {
    try {
      const res = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`, {
        method: "POST",
        headers: { "Content-Type": "application/json", "x-goog-api-key": key },
        body: JSON.stringify({ contents: [{ parts }], ...(json ? { generationConfig: { responseMimeType: "application/json" } } : {}) }),
        signal: AbortSignal.timeout(Math.max(1000, Math.min(limit, end - Date.now()))),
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
