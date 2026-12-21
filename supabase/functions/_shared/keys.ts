// Supabase API keys for edge functions. The platform now also provides the
// new keys as JSON objects keyed by name (SUPABASE_PUBLISHABLE_KEYS,
// SUPABASE_SECRET_KEYS); the legacy anon and service_role keys are being
// deprecated in early 2027. Read the new "default" key first and fall back to
// the legacy one, so functions keep working before, during and after the switch.

type Get = (name: string) => string | undefined;
const fromEnv: Get = (name) => Deno.env.get(name);

function named(json: string | undefined, name: string): string | undefined {
  if (!json) return undefined;
  try {
    const v = (JSON.parse(json) as Record<string, unknown>)?.[name];
    return typeof v === "string" && v.length > 0 ? v : undefined;
  } catch {
    return undefined;
  }
}

function pick(newVar: string, prefix: string, legacyVar: string, get: Get): string {
  const key = named(get(newVar), "default");
  if (key?.startsWith(prefix)) return key;
  const legacy = get(legacyVar);
  if (legacy) return legacy;
  throw new Error(`missing env ${newVar} (key "default") or ${legacyVar}`);
}

/** Public key for acting as a signed-in caller (RLS applies). */
export function publishableKey(get: Get = fromEnv): string {
  return pick("SUPABASE_PUBLISHABLE_KEYS", "sb_publishable_", "SUPABASE_ANON_KEY", get);
}

/** Server-only key that bypasses RLS: storage and auth admin work only. */
export function secretKey(get: Get = fromEnv): string {
  return pick("SUPABASE_SECRET_KEYS", "sb_secret_", "SUPABASE_SERVICE_ROLE_KEY", get);
}
