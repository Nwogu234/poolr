import { assertEquals } from "jsr:@std/assert@1";
import { inspectionSchema } from "./prompts.ts";

Deno.test("inspection schema caps each area at its weight and requires all areas", () => {
  const s = inspectionSchema({ delivery: 25, listing: 10 }) as {
    properties: { area_scores: { required: string[]; properties: Record<string, { maximum: number }> } };
  };
  assertEquals(s.properties.area_scores.required, ["delivery", "listing"]);
  assertEquals(s.properties.area_scores.properties.listing.maximum, 10);
});
