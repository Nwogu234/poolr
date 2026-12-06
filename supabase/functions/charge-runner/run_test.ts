import { assertEquals } from "jsr:@std/assert@1";
import { attemptCharge, type ChargeStore, type DueCharge, type Payments } from "./run.ts";

const due: DueCharge = {
  charge_id: "c1",
  attempt: 1,
  amount_minor: "2400",
  currency: "GBP",
  stripe_customer_id: "cus_1",
  stripe_payment_method_id: "pm_1",
  pool_id: "p1",
  business_id: "b1",
  description: "Poolr",
};

function fakeStore() {
  const calls: unknown[][] = [];
  const store: ChargeStore = {
    result: (...a) => (calls.push(["result", ...a]), Promise.resolve()),
    recordPaymentIntent: (...a) => (calls.push(["pi", ...a]), Promise.resolve()),
  };
  return { store, calls };
}
const pays = (fn: Payments["createPaymentIntent"]): Payments => ({ createPaymentIntent: fn });

Deno.test("a timeout leaves the charge processing and records no failure", async () => {
  const { store, calls } = fakeStore();
  const out = await attemptCharge(
    due,
    store,
    pays(() => Promise.reject(Object.assign(new Error("timeout"), { type: "StripeConnectionError" }))),
  );
  assertEquals(out, "pending");
  assertEquals(calls, []);
});

Deno.test("a server error is not a decline either", async () => {
  const { store, calls } = fakeStore();
  const out = await attemptCharge(
    due,
    store,
    pays(() => Promise.reject(Object.assign(new Error("500"), { type: "StripeAPIError" }))),
  );
  assertEquals(out, "pending");
  assertEquals(calls, []);
});

Deno.test("a card decline is recorded as a failed attempt with its PaymentIntent", async () => {
  const { store, calls } = fakeStore();
  const decline = Object.assign(new Error("declined"), {
    type: "StripeCardError",
    code: "card_declined",
    payment_intent: { id: "pi_9" },
  });
  const out = await attemptCharge(due, store, pays(() => Promise.reject(decline)));
  assertEquals(out, "declined");
  assertEquals(calls, [["pi", "c1", "pi_9"], ["result", "c1", false, "pi_9", "card_declined", false]]);
});

Deno.test("success is recorded, and the same attempt reuses the same idempotency key", async () => {
  const { store, calls } = fakeStore();
  const keys: string[] = [];
  const p = pays((_params, key) => (keys.push(key), Promise.resolve({ id: "pi_1", status: "succeeded" })));
  assertEquals(await attemptCharge(due, store, p), "charged");
  await attemptCharge(due, store, p); // reconcile pass for the same attempt
  assertEquals(keys, ["charge:c1:attempt:1", "charge:c1:attempt:1"]);
  assertEquals(calls[1], ["result", "c1", true, "pi_1", null, false]);
});

Deno.test("no saved card is a decline without calling Stripe", async () => {
  const { store, calls } = fakeStore();
  let called = false;
  const out = await attemptCharge(
    { ...due, stripe_payment_method_id: null },
    store,
    pays(() => (called = true, Promise.resolve({ id: "x", status: "succeeded" }))),
  );
  assertEquals([out, called], ["declined", false]);
  assertEquals(calls, [["result", "c1", false, null, "no_card", false]]);
});
