// The caller is always taken from their JWT, verified by Supabase Auth.
import { createClient } from "@supabase/supabase-js";
import { env, HttpError } from "./http.ts";
import { publishableKey } from "./keys.ts";

export async function requireUser(req: Request): Promise<{ id: string; email?: string }> {
  const authorization = req.headers.get("authorization");
  if (!authorization?.startsWith("Bearer ")) throw new HttpError(401, "NOT_SIGNED_IN");
  const client = createClient(env("SUPABASE_URL"), publishableKey(), {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false },
  });
  const { data, error } = await client.auth.getUser();
  if (error || !data.user) throw new HttpError(401, "NOT_SIGNED_IN");
  return { id: data.user.id, email: data.user.email };
}

/**
 * C5: sensitive actions need a sign-in within the last few minutes. Reads the
 * `amr` timestamps from the caller's JWT (already verified by requireUser).
 */
export function requireRecentAuth(req: Request, minutes = 5, nowSeconds = Date.now() / 1000): void {
  const token = req.headers.get("authorization")?.replace(/^Bearer\s+/i, "") ?? "";
  let latest = 0;
  try {
    const payload = JSON.parse(atob(token.split(".")[1].replace(/-/g, "+").replace(/_/g, "/")));
    for (const entry of payload.amr ?? []) latest = Math.max(latest, Number(entry.timestamp) || 0);
  } catch {
    latest = 0;
  }
  if (nowSeconds - latest > minutes * 60) {
    throw new HttpError(401, "REAUTH_REQUIRED", "Please sign in again to make this change.");
  }
}
