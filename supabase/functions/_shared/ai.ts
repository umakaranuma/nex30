/** Allowance handling shared by the AI functions. */
import { admin, json } from "./http.ts";

/**
 * Charges one request, runs [work], and gives the allowance back if the user
 * got nothing for it. [work] returns `free: true` for a reply that should not
 * count, such as a follow-up question.
 */
export async function metered(
  userId: string,
  work: () => Promise<{ body: Record<string, unknown>; free?: boolean }>,
): Promise<Response> {
  const db = admin();
  const { data: charge, error } = await db.rpc("consume_ai_call", {
    p_user: userId,
  });
  if (error) throw error;
  if (charge === "denied") return json({ error: "pro_required" }, 402);
  if (charge === "rate_limited") return json({ error: "rate_limited" }, 429);

  const refund = () =>
    db.rpc("refund_ai_call", { p_user: userId, p_charge: charge });
  try {
    const result = await work();
    if (result.free) await refund();
    return json(result.body);
  } catch (e) {
    await refund();
    console.error(e);
    return json({ error: "ai_failed" }, 502);
  }
}

export const text = (v: unknown, max: number) =>
  String(v ?? "").trim().slice(0, max);

export function whole(v: unknown, min: number, max: number): number | null {
  const n = Number(v);
  return Number.isFinite(n)
    ? Math.min(Math.max(Math.round(n), min), max)
    : null;
}
