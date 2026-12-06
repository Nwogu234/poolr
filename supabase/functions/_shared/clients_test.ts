import { assertEquals } from "jsr:@std/assert@1";
import { dbError } from "./clients.ts";

Deno.test("dbError reads private.err codes and hints", () => {
  assertEquals(dbError({ message: "HAS_ACTIVE_SEATS", hint: "Leave your pools first." }), {
    code: "HAS_ACTIVE_SEATS",
    hint: "Leave your pools first.",
  });
});

Deno.test("dbError hides other database errors", () => {
  assertEquals(dbError({ message: 'relation "x" does not exist', hint: null }), {
    code: "INTERNAL",
    hint: "Something went wrong.",
  });
});
