// The caller is always taken from their JWT, verified by Supabase Auth.
import { createClient } from "@supabase/supabase-js";
import { env, HttpError } from "./http.ts";

export async function requireUser(req: Request): Promise<{ id: string; email?: string }> {
  const authorization = req.headers.get("authorization");
  if (!authorization?.startsWith("Bearer ")) throw new HttpError(401, "NOT_SIGNED_IN");
  const client = createClient(env("SUPABASE_URL"), env("SUPABASE_ANON_KEY"), {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false },
  });
  const { data, error } = await client.auth.getUser();
  if (error || !data.user) throw new HttpError(401, "NOT_SIGNED_IN");
  return { id: data.user.id, email: data.user.email };
}
