// RevenueCat -> profiles.is_pro. Deployed with verify_jwt = false (see
// config.toml): RevenueCat authenticates with the shared secret below.
import { admin, json } from "../_shared/http.ts";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

// Events after which access depends only on the expiry date. A cancellation
// keeps Pro until the paid period ends; a refund moves the expiry to the past.
const BY_EXPIRY = [
  "INITIAL_PURCHASE",
  "RENEWAL",
  "UNCANCELLATION",
  "NON_RENEWING_PURCHASE",
  "PRODUCT_CHANGE",
  "SUBSCRIPTION_EXTENDED",
  "TEMPORARY_ENTITLEMENT_GRANT",
  "CANCELLATION",
  "BILLING_ISSUE",
];

async function authorized(req: Request) {
  const secret = Deno.env.get("REVENUECAT_WEBHOOK_AUTH");
  if (!secret) return false;
  // Compare digests so timing does not depend on how much matched.
  const digest = async (s: string) =>
    new Uint8Array(
      await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s)),
    );
  const a = await digest(req.headers.get("Authorization") ?? "");
  const b = await digest(secret);
  return a.reduce((diff, byte, i) => diff | (byte ^ b[i]), 0) === 0;
}

const date = (ms: unknown) =>
  typeof ms === "number" ? new Date(ms).toISOString() : null;

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method" }, 405);
  if (!(await authorized(req))) return json({ error: "unauthorized" }, 401);

  const event = (await req.json().catch(() => null))?.event;
  if (!event?.type) return json({ error: "bad_request" }, 400);

  const entitlements: string[] | null = event.entitlement_ids;
  if (entitlements?.length && !entitlements.includes("pro")) {
    return json({ ignored: "other entitlement" });
  }

  const db = admin();
  const eventAt = date(event.event_timestamp_ms) ?? new Date().toISOString();
  const apply = async (
    user: string,
    isPro: boolean,
    expires: string | null,
  ) => {
    const { error } = await db.rpc("apply_subscription_event", {
      p_user: user,
      p_is_pro: isPro,
      p_expires: expires,
      p_event_at: eventAt,
    });
    // A 500 makes RevenueCat retry.
    if (error) throw error;
  };

  try {
    if (event.type === "TRANSFER") {
      const from = (event.transferred_from ?? []).filter((i: string) =>
        UUID.test(i)
      );
      const to = (event.transferred_to ?? []).find((i: string) => UUID.test(i));
      let expires: string | null = null;
      for (const user of from) {
        const { data } = await db.from("profiles").select("pro_expires_at")
          .eq("id", user).maybeSingle();
        expires = data?.pro_expires_at ?? expires;
        await apply(user, false, null);
      }
      if (to) await apply(to, true, expires);
      return json({ ok: true });
    }

    // App user id is the Supabase user id (the app calls Purchases.logIn).
    const user = [
      event.app_user_id,
      event.original_app_user_id,
      ...(event.aliases ?? []),
    ].find((id) => typeof id === "string" && UUID.test(id));
    if (!user) return json({ ignored: "anonymous user" });

    const expires = date(
      event.type === "BILLING_ISSUE"
        ? event.grace_period_expiration_at_ms ?? event.expiration_at_ms
        : event.expiration_at_ms,
    );
    if (event.type === "EXPIRATION") {
      await apply(user, false, expires);
    } else if (BY_EXPIRY.includes(event.type)) {
      await apply(
        user,
        expires === null || Date.parse(expires) > Date.now(),
        expires,
      );
    } else {
      return json({ ignored: event.type });
    }
    return json({ ok: true });
  } catch (e) {
    console.error(e);
    return json({ error: "server_error" }, 500);
  }
});
