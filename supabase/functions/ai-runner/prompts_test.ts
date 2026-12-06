import { assertEquals } from "jsr:@std/assert@1";
import { inspectionSchema, RESOURCE_SCHEMA, RESOURCE_SYSTEM } from "./prompts.ts";

Deno.test("inspection schema caps each area at its weight and requires all areas", () => {
  const s = inspectionSchema({ delivery: 25, listing: 10 }) as {
    properties: { area_scores: { required: string[]; properties: Record<string, { maximum: number }> } };
  };
  assertEquals(s.properties.area_scores.required, ["delivery", "listing"]);
  assertEquals(s.properties.area_scores.properties.listing.maximum, 10);
});

Deno.test("resource check only suggests the three review actions and treats posts as untrusted", () => {
  assertEquals(RESOURCE_SCHEMA.properties.suggestion.enum, ["publish", "question", "reject"]);
  assertEquals(RESOURCE_SCHEMA.additionalProperties, false);
  assertEquals(RESOURCE_SYSTEM.includes("<untrusted_data>"), true);
});
