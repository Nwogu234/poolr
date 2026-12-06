import { assertThrows } from "jsr:@std/assert@1";
import { requireRecentAuth } from "./auth.ts";
import { HttpError } from "./http.ts";

const jwt = (amr: unknown) =>
  `x.${btoa(JSON.stringify({ sub: "u", amr })).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "")}.y`;
const req = (token: string) =>
  new Request("http://x", { method: "POST", headers: { authorization: `Bearer ${token}` } });

Deno.test("recent sign-in passes, stale or missing amr fails", () => {
  const now = 1_800_000_000;
  requireRecentAuth(req(jwt([{ method: "otp", timestamp: now - 60 }])), 5, now);
  assertThrows(
    () => requireRecentAuth(req(jwt([{ method: "otp", timestamp: now - 3600 }])), 5, now),
    HttpError,
  );
  assertThrows(() => requireRecentAuth(req(jwt(undefined)), 5, now), HttpError);
  assertThrows(() => requireRecentAuth(req("garbage"), 5, now), HttpError);
});
