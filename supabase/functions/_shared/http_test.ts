import { assert, assertEquals, assertThrows } from "jsr:@std/assert@1";
import { handler, HttpError, requireCron, requireUuid, safeEqual } from "./http.ts";

Deno.test("safeEqual compares exactly", () => {
  assert(safeEqual("secret", "secret"));
  assert(!safeEqual("secret", "secreT"));
  assert(!safeEqual("secret", "secret2"));
  assert(!safeEqual("", "x"));
});

Deno.test("requireCron rejects missing or wrong secrets", () => {
  const req = (h?: string) =>
    new Request("http://x", { method: "POST", headers: h ? { authorization: h } : {} });
  requireCron(req("Bearer s3cret"), "s3cret");
  assertThrows(() => requireCron(req(), "s3cret"), HttpError);
  assertThrows(() => requireCron(req("Bearer nope"), "s3cret"), HttpError);
  assertThrows(() => requireCron(req("Bearer "), ""), HttpError); // unset secret never passes
});

Deno.test("requireUuid accepts ids only", () => {
  assertEquals(
    requireUuid("00000000-0000-0000-0000-000000000001", "id"),
    "00000000-0000-0000-0000-000000000001",
  );
  assertThrows(() => requireUuid("1; drop table x", "id"), HttpError);
  assertThrows(() => requireUuid(42, "id"), HttpError);
});

Deno.test("handler hides internal errors and allows POST only", async () => {
  const h = handler(() => {
    throw new Error("db password is hunter2");
  });
  const res = await h(new Request("http://x", { method: "POST" }));
  assertEquals(res.status, 500);
  assertEquals(await res.json(), { error: "INTERNAL" });
  const get = await h(new Request("http://x", { method: "GET" }));
  assertEquals(get.status, 405);
});
