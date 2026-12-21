// supabase-js clients for edge functions: one that acts as the signed-in
// caller (RLS, auth.uid() and the "Confirm it's you" check all apply) and one
// with the service role for storage and auth admin work.
import { createClient } from "@supabase/supabase-js";
import { env } from "./http.ts";
import { publishableKey, secretKey } from "./keys.ts";

export function asCaller(req: Request) {
  return createClient(env("SUPABASE_URL"), publishableKey(), {
    global: { headers: { Authorization: req.headers.get("authorization") ?? "" } },
    auth: { persistSession: false },
  });
}

export function asService() {
  return createClient(env("SUPABASE_URL"), secretKey(), {
    auth: { persistSession: false },
  });
}

/** Database errors carry the code as the message and the wording as the hint (private.err). */
export function dbError(e: { message?: string; hint?: string | null }): { code: string; hint: string } {
  const code = /^[A-Z][A-Z0-9_]+$/.test(e.message ?? "") ? e.message! : "INTERNAL";
  return { code, hint: code === "INTERNAL" ? "Something went wrong." : (e.hint ?? code) };
}
