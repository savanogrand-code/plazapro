// Asks Gemini. Tries another model if one is retired, busy or slow, and says why it failed instead of hiding it.

export type AiResult = { text: string } | { problem: "no_key" | "failed" } | { problem: "limit"; wait: number }; // wait: seconds

const MODELS = ["gemini-3.1-flash-lite", "gemini-3.5-flash"];

/**
 * Most answers come in 2 to 7 s, but now and then a call hangs. So after [patience] a second one starts beside it, and the
 * first good answer wins. Each model gets a turn, then the first one again. All of it ends after [most]: the server stops
 * a call after about a minute.
 */
// deno-lint-ignore no-explicit-any
export async function askGemini(parts: any[], json = false, most = json ? 50000 : 24000, patience = json ? 9000 : 7000): Promise<AiResult> {
  const key = Deno.env.get("GEMINI_API_KEY");
  if (!key) {
    console.error("Gemini: GEMINI_API_KEY is not set");
    return { problem: "no_key" };
  }
  const own = Deno.env.get("GEMINI_MODEL");
  const models = [...new Set(own ? [own, ...MODELS] : MODELS)], turns = [...models, models[0]];
  const retired = new Set<string>(), free = new Map<string, number>(); // when a model that reached its limit can be asked again
  const end = Date.now() + most;
  const body = JSON.stringify({ contents: [{ parts }], ...(json ? { generationConfig: { responseMimeType: "application/json" } } : {}) });
  const stop = new AbortController();

  const ask = async (model: string): Promise<string | "stop" | null> => {
    try {
      const res = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`, {
        method: "POST",
        headers: { "Content-Type": "application/json", "x-goog-api-key": key },
        body,
        signal: stop.signal,
      });
      if (res.ok) {
        const data = await res.json();
        // deno-lint-ignore no-explicit-any
        const text = (data.candidates?.[0]?.content?.parts ?? []).map((p: any) => (p.thought ? "" : p.text ?? "")).join("").trim();
        if (text) return `ok:${text}`;
        console.error(`Gemini ${model}: empty answer`);
        return null;
      }
      const why = await res.text();
      console.error(`Gemini ${model}: ${res.status} ${why.slice(0, 300)}`);
      if (res.status === 429) free.set(model, Date.now() + Math.max(10, Number(/"retryDelay":\s*"(\d+)/.exec(why)?.[1] ?? 10) + 1) * 1000); // Google says how long
      if (res.status === 404) retired.add(model);
      // Retired, busy or down: another try may work. Anything else (a bad key or file) fails every time.
      return [404, 408, 429].includes(res.status) || res.status >= 500 ? null : "stop";
    } catch (e) {
      if (!stop.signal.aborted) console.error(`Gemini ${model}:`, e instanceof Error ? e.message : e);
      return null;
    }
  };

  return await new Promise((resolve) => {
    let turn = 0, running = 0, done = false;
    let slow: ReturnType<typeof setTimeout> | undefined;
    const finish = (r: AiResult) => {
      if (done) return;
      done = true;
      clearTimeout(slow);
      clearTimeout(over);
      stop.abort();
      resolve(r);
    };
    const failed = (): AiResult => {
      const waits = [...free.values()].map((t) => Math.ceil((t - Date.now()) / 1000));
      return waits.length ? { problem: "limit", wait: Math.max(1, Math.min(...waits)) } : { problem: "failed" };
    };
    const over = setTimeout(() => {
      console.error(`Gemini: no answer in ${most / 1000} s`);
      finish(failed());
    }, most);
    const next = () => {
      clearTimeout(slow);
      if (done) return;
      // Skip a model that is retired, or whose limit lasts longer than we can wait
      while (retired.has(turns[turn]) || (free.get(turns[turn]) ?? 0) > end - 3000) turn++;
      if (turn >= turns.length) {
        if (!running) finish(failed());
        return;
      }
      const again = turn >= models.length, model = turns[turn++];
      running++;
      // A model that was just busy gets a moment before it is asked again
      (again ? new Promise((r) => setTimeout(r, Math.max(1000, (free.get(model) ?? 0) - Date.now()))) : Promise.resolve()).then(() => (done ? null : ask(model))).then((answer) => {
        running--;
        if (answer?.startsWith("ok:")) finish({ text: answer.slice(3) });
        else if (answer === "stop") finish({ problem: "failed" });
        else next();
      });
      slow = setTimeout(next, patience);
    };
    next();
  });
}
