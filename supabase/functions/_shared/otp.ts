const encoder = new TextEncoder();

export function normalizedEmail(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const email = value.trim().toLowerCase();
  return email.length <= 254 && /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)
    ? email
    : null;
}

export function newCode(): string {
  const value = new Uint32Array(1);
  // Reject the tail so every six-digit code has the same probability.
  do crypto.getRandomValues(value); while (value[0] >= 4_294_000_000);
  return (value[0] % 1_000_000).toString().padStart(6, "0");
}

export async function codeHash(email: string, code: string): Promise<string> {
  const secret = Deno.env.get("OTP_HASH_SECRET");
  if (!secret) throw new Error("OTP_HASH_SECRET is not configured");
  const key = await crypto.subtle.importKey(
    "raw",
    encoder.encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const digest = new Uint8Array(
    await crypto.subtle.sign("HMAC", key, encoder.encode(`${email}:${code}`)),
  );
  return Array.from(digest, (byte) => byte.toString(16).padStart(2, "0")).join("");
}
