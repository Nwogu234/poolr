import { assertEquals, assertRejects, assertThrows } from "jsr:@std/assert@1";
import Stripe from "stripe";
import { checkStripeKey, cryptoProvider, idem, liveAllowed, refuseEvent } from "./stripe.ts";

const s = new Stripe("sk_test_dummy", { httpClient: Stripe.createFetchHttpClient() });
const secret = "whsec_test";
const payload = JSON.stringify({
  id: "evt_1",
  object: "event",
  type: "setup_intent.succeeded",
  data: { object: { id: "seti_1" } },
});

Deno.test("webhook signature: valid accepted, tampered and stale rejected", async () => {
  const header = await s.webhooks.generateTestHeaderStringAsync({ payload, secret, cryptoProvider });
  const ev = await s.webhooks.constructEventAsync(payload, header, secret, 300, cryptoProvider);
  assertEquals(ev.id, "evt_1");
  await assertRejects(() =>
    s.webhooks.constructEventAsync(payload + " ", header, secret, 300, cryptoProvider)
  );
  const old = await s.webhooks.generateTestHeaderStringAsync({
    payload,
    secret,
    cryptoProvider,
    timestamp: Math.floor(Date.now() / 1000) - 600,
  });
  await assertRejects(() => s.webhooks.constructEventAsync(payload, old, secret, 300, cryptoProvider));
});

Deno.test("idempotency keys come from row ids", () => {
  assertEquals(idem.refund("r1"), "refund:r1");
  assertEquals(idem.customer("b1"), "customer:b1");
});

Deno.test("live keys are refused unless ALLOW_LIVE_STRIPE is exactly true", () => {
  assertThrows(() => checkStripeKey("sk_live_abc", false), Error, "LIVE_STRIPE_NOT_ALLOWED");
  assertThrows(() => checkStripeKey("rk_live_abc", false), Error, "LIVE_STRIPE_NOT_ALLOWED");
  assertEquals(checkStripeKey("sk_live_abc", true), "sk_live_abc");
  assertEquals(checkStripeKey("rk_live_abc", true), "rk_live_abc");
  assertEquals(checkStripeKey("sk_test_abc", false), "sk_test_abc");
  assertEquals(checkStripeKey("rk_test_abc", false), "rk_test_abc");
  for (const k of [" sk_live_abc", "\tsk_live_abc", "xsk_test_abc", "pk_test_abc", "sk_abc", ""]) {
    assertThrows(() => checkStripeKey(k, false), Error, "LIVE_STRIPE_NOT_ALLOWED", JSON.stringify(k));
  }
});

Deno.test("only the exact string true allows live", () => {
  assertEquals(liveAllowed("true"), true);
  for (const v of [undefined, "", "TRUE", "True", "1", "yes", " true", "true "]) {
    assertEquals(liveAllowed(v), false, String(v));
  }
});

Deno.test("live-mode webhook events are refused unless live is allowed", () => {
  assertEquals(refuseEvent({ livemode: true }, false), true);
  assertEquals(refuseEvent({ livemode: true }, true), false);
  assertEquals(refuseEvent({ livemode: false }, false), false);
});
