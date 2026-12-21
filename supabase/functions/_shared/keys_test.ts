import { assertEquals, assertThrows } from "jsr:@std/assert@1";
import { publishableKey, secretKey } from "./keys.ts";

const envOf = (vars: Record<string, string>) => (name: string) => vars[name];

Deno.test("new keys are read by name 'default' and win over legacy keys", () => {
  const get = envOf({
    SUPABASE_PUBLISHABLE_KEYS: JSON.stringify({ default: "sb_publishable_new", other: "sb_publishable_x" }),
    SUPABASE_SECRET_KEYS: JSON.stringify({ default: "sb_secret_new" }),
    SUPABASE_ANON_KEY: "legacy-anon-jwt",
    SUPABASE_SERVICE_ROLE_KEY: "legacy-service-jwt",
  });
  assertEquals(publishableKey(get), "sb_publishable_new");
  assertEquals(secretKey(get), "sb_secret_new");
});

Deno.test("legacy keys are used when the new ones are absent", () => {
  const get = envOf({
    SUPABASE_ANON_KEY: "legacy-anon-jwt",
    SUPABASE_SERVICE_ROLE_KEY: "legacy-service-jwt",
  });
  assertEquals(publishableKey(get), "legacy-anon-jwt");
  assertEquals(secretKey(get), "legacy-service-jwt");
});

Deno.test("broken, empty, unnamed or wrong-kind new keys fall back to legacy", () => {
  for (
    const pub of [
      "not json",
      "{}",
      JSON.stringify({ default: "" }),
      JSON.stringify({ main: "sb_publishable_a" }),
    ]
  ) {
    assertEquals(
      publishableKey(envOf({ SUPABASE_PUBLISHABLE_KEYS: pub, SUPABASE_ANON_KEY: "legacy" })),
      "legacy",
    );
  }
  // A secret key in the publishable slot (or the reverse) is never used.
  const swapped = envOf({
    SUPABASE_PUBLISHABLE_KEYS: JSON.stringify({ default: "sb_secret_wrong" }),
    SUPABASE_SECRET_KEYS: JSON.stringify({ default: "sb_publishable_wrong" }),
    SUPABASE_ANON_KEY: "legacy-anon",
    SUPABASE_SERVICE_ROLE_KEY: "legacy-service",
  });
  assertEquals(publishableKey(swapped), "legacy-anon");
  assertEquals(secretKey(swapped), "legacy-service");
});

Deno.test("no key at all throws", () => {
  assertThrows(() => publishableKey(envOf({})), Error, "missing env");
  assertThrows(() => secretKey(envOf({ SUPABASE_SECRET_KEYS: "{}" })), Error, "missing env");
});
