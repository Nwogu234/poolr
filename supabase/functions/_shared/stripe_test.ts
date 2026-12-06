import { assertEquals, assertRejects, assertThrows } from "jsr:@std/assert@1";
import Stripe from "stripe";
import { checkStripeKey, cryptoProvider, idem } from "./stripe.ts";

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

Deno.test("live Stripe keys are refused unless ALLOW_LIVE_STRIPE=yes", () => {
  assertEquals(checkStripeKey("sk_test_abc", undefined), "sk_test_abc");
  assertEquals(checkStripeKey("rk_test_abc", undefined), "rk_test_abc");
  assertThrows(() => checkStripeKey("sk_live_abc", undefined));
  assertThrows(() => checkStripeKey("rk_live_abc", undefined));
  assertThrows(() => checkStripeKey("sk_live_abc", "true"));
  assertEquals(checkStripeKey("sk_live_abc", "yes"), "sk_live_abc");
});
