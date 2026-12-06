import { assertEquals } from "jsr:@std/assert@1";
import { connectAccountParams } from "./vendor.ts";

Deno.test("Connect accounts: Poolr pays fees and carries losses, Stripe collects ID", () => {
  const p = connectAccountParams({
    id: "v1",
    business_name: "Brightly Ltd",
    country_code: "GB",
    company_number: "11111111",
    website: null,
    status: "vetting",
    role: "owner",
  });
  assertEquals(p.controller.fees.payer, "application");
  assertEquals(p.controller.losses.payments, "application");
  assertEquals(p.controller.requirement_collection, "stripe");
  assertEquals(p.capabilities, { transfers: { requested: true } });
  assertEquals(p.business_profile, undefined);
  assertEquals(p.metadata, { vendor_id: "v1" });
});
