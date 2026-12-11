import { admin, cors, json } from "../_shared/http.ts";
import { codeHash, normalizedEmail } from "../_shared/otp.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "method" }, 405);
  const body = await req.json().catch(() => null);
  const email = normalizedEmail(body?.email);
  const otp = body?.otp;
  const password = body?.password;
  const fullName = typeof body?.full_name === "string"
    ? body.full_name.trim().replace(/\s+/g, " ")
    : "";
  if (!email || typeof otp !== "string" || !/^\d{6}$/.test(otp) ||
    typeof password !== "string" || password.length < 8 ||
    password.length > 72 || fullName.length < 1 || fullName.length > 100) {
    return json({ error: "invalid_input" }, 400);
  }

  try {
    const db = admin();
    const { data: valid, error: verifyError } = await db.rpc(
      "consume_email_otp",
      { p_email: email, p_hash: await codeHash(email, otp) },
    );
    if (verifyError) throw verifyError;
    if (!valid) return json({ error: "invalid_or_expired_otp" }, 400);

    const { data, error: authError } = await db.auth.admin.createUser({
      email,
      password,
      email_confirm: true,
      user_metadata: { full_name: fullName },
    });
    if (authError || !data.user) {
      console.error("Account creation failed", authError);
      return json({ error: "account_could_not_be_created" }, 409);
    }
    const { error: profileError } = await db.from("profiles")
      .upsert({ id: data.user.id, email, full_name: fullName });
    if (profileError) {
      await db.auth.admin.deleteUser(data.user.id);
      throw profileError;
    }
    return json({ ok: true });
  } catch (error) {
    console.error(error);
    return json({ error: "server_error" }, 500);
  }
});
