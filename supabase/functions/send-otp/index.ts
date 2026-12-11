import { admin, cors, json } from "../_shared/http.ts";
import { codeHash, newCode, normalizedEmail } from "../_shared/otp.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "method" }, 405);
  const body = await req.json().catch(() => null);
  const email = normalizedEmail(body?.email);
  if (!email) return json({ error: "invalid_email" }, 400);

  try {
    const code = newCode();
    const hash = await codeHash(email, code);
    const db = admin();
    const { data: allowed, error: issueError } = await db.rpc("issue_email_otp", {
      p_email: email,
      p_hash: hash,
    });
    if (issueError) throw issueError;
    if (!allowed) return json({ error: "rate_limited" }, 429);

    const apiKey = Deno.env.get("BREVO_API_KEY");
    const senderEmail = Deno.env.get("BREVO_SENDER_EMAIL");
    if (!apiKey || !senderEmail) throw new Error("Brevo is not configured");
    const response = await fetch("https://api.brevo.com/v3/smtp/email", {
      method: "POST",
      headers: { "api-key": apiKey, "Content-Type": "application/json" },
      body: JSON.stringify({
        sender: {
          email: senderEmail,
          name: Deno.env.get("BREVO_SENDER_NAME") ?? "Nex30",
        },
        to: [{ email }],
        subject: "Your Nex30 verification code",
        htmlContent:
          `<div style="font-family:sans-serif;max-width:480px;margin:auto">` +
          `<h2>Nex30 verification</h2><p>Use this code to create your account:</p>` +
          `<p style="font-size:32px;letter-spacing:6px;font-weight:700">${code}</p>` +
          `<p>This code expires in 5 minutes. If you did not request it, ignore this email.</p></div>`,
        textContent: `Your Nex30 code is ${code}. It expires in 5 minutes.`,
      }),
    });
    if (!response.ok) {
      console.error("Brevo send failed", response.status);
      return json({ error: "delivery_failed" }, 502);
    }
    return json({ ok: true, expires_in: 300 });
  } catch (error) {
    console.error(error);
    return json({ error: "server_error" }, 500);
  }
});
