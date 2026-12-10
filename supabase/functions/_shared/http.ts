import { createClient } from "npm:@supabase/supabase-js@2";

export const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

export const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });

/** Prefer the new secret key; the legacy service_role key is being retired. */
function secretKey(): string {
  const keys = Deno.env.get("SUPABASE_SECRET_KEYS");
  const key = keys ? JSON.parse(keys).default : undefined;
  return key ?? Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
}

export const admin = () =>
  createClient(Deno.env.get("SUPABASE_URL")!, secretKey(), {
    auth: { persistSession: false },
  });

/** The signed-in user behind this request, verified against Auth. */
export async function requireUser(req: Request) {
  const token = req.headers.get("Authorization")?.replace(/^Bearer\s+/i, "");
  if (!token) return null;
  const { data, error } = await admin().auth.getUser(token);
  return error ? null : data.user;
}

/** CORS, method and auth boilerplate shared by the user-facing functions. */
export function serveUser(
  handler: (userId: string, body: Record<string, unknown>) => Promise<Response>,
) {
  Deno.serve(async (req) => {
    if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
    if (req.method !== "POST") return json({ error: "method" }, 405);
    try {
      const user = await requireUser(req);
      if (!user) return json({ error: "unauthorized" }, 401);
      const body = await req.json().catch(() => ({}));
      return await handler(user.id, body ?? {});
    } catch (e) {
      console.error(e);
      return json({ error: "server_error" }, 500);
    }
  });
}
