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
  assertEquals(p.settings.payouts.schedule.interval, "manual");
});

Deno.test("pickDefaultBank ignores non-default and non-bank accounts", async () => {
  const { pickDefaultBank } = await import("./vendor.ts");
  const old = { object: "bank_account", default_for_currency: false, fingerprint: "old", last4: "1111" };
  const card = { object: "card", default_for_currency: true, fingerprint: "c", last4: "4242" };
  const now = {
    object: "bank_account",
    default_for_currency: true,
    fingerprint: "new",
    last4: "2222",
    bank_name: "Monzo",
  };
  assertEquals(pickDefaultBank([old, card, now])?.fingerprint, "new");
  assertEquals(pickDefaultBank([old, card]), null);
});

Deno.test("pickDefaultBank falls back to the account id when Stripe has no fingerprint", async () => {
  const { pickDefaultBank } = await import("./vendor.ts");
  const bank = {
    id: "ba_123",
    object: "bank_account",
    default_for_currency: true,
    fingerprint: null,
    last4: "2222",
  };
  assertEquals(pickDefaultBank([bank])?.fingerprint, "id:ba_123");
});
