// PLAZA: send-sms. Phone sign-up is off, so this sends and checks nothing.
// It stays only to tell people on an old app what to do. WhatsApp codes will get a function of their own.

const headers = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Content-Type": "application/json",
};

// The old app shows `message` only when the answer is a 200
Deno.serve((req: Request) =>
  req.method === "OPTIONS"
    ? new Response("ok", { headers })
    : new Response(
      JSON.stringify({ isSuccess: false, isVerified: false, message: "Phone codes are off. Please sign in with your email or Google." }),
      { status: 200, headers },
    )
);
