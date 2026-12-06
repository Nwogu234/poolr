// Charge-runner logic, kept free of I/O so it can be tested with fakes.
// The one rule that matters: only a real decline counts as a failed attempt.
// Timeouts, 5xx and connection errors leave the charge 'processing'; the
// reconcile pass repeats the same attempt with the same idempotency key, so
// Stripe hands back the original PaymentIntent instead of charging twice.

export interface DueCharge {
  charge_id: string;
  attempt: number;
  amount_minor: number | string | bigint;
  currency: string;
  stripe_customer_id: string | null;
  stripe_payment_method_id: string | null;
  pool_id: string;
  business_id: string;
  description: string;
}

export interface ChargeStore {
  result(
    chargeId: string,
    succeeded: boolean,
    paymentIntent: string | null,
    code: string | null,
    needsAction: boolean,
  ): Promise<void>;
  recordPaymentIntent(chargeId: string, paymentIntent: string): Promise<void>;
}

export interface PaymentIntentLike {
  id: string;
  status: string;
}

export interface Payments {
  createPaymentIntent(params: Record<string, unknown>, idempotencyKey: string): Promise<PaymentIntentLike>;
}

export type Outcome = "charged" | "declined" | "pending";

const DECLINED_STATUSES = new Set(["requires_payment_method", "requires_action", "canceled"]);

/** True only for a card decline (Stripe's card_error), never for network or server trouble. */
export function isDecline(e: unknown): boolean {
  const err = e as { type?: string; rawType?: string };
  return err?.type === "StripeCardError" || err?.rawType === "card_error";
}

export function chargeKey(chargeId: string, attempt: number): string {
  return `charge:${chargeId}:attempt:${attempt}`;
}

export async function attemptCharge(c: DueCharge, store: ChargeStore, payments: Payments): Promise<Outcome> {
  if (!c.stripe_customer_id || !c.stripe_payment_method_id) {
    await store.result(c.charge_id, false, null, "no_card", false);
    return "declined";
  }
  let pi: PaymentIntentLike;
  try {
    pi = await payments.createPaymentIntent({
      amount: Number(c.amount_minor),
      currency: String(c.currency).toLowerCase(),
      customer: c.stripe_customer_id,
      payment_method: c.stripe_payment_method_id,
      off_session: true,
      confirm: true,
      description: c.description,
      transfer_group: `pool_${c.pool_id}`,
      metadata: { charge_id: c.charge_id, business_id: c.business_id, pool_id: c.pool_id },
    }, chargeKey(c.charge_id, c.attempt));
  } catch (e) {
    if (!isDecline(e)) return "pending"; // unknown outcome: never retry under a new key
    const err = e as { code?: string; payment_intent?: { id: string } };
    if (err.payment_intent?.id) await store.recordPaymentIntent(c.charge_id, err.payment_intent.id);
    await store.result(
      c.charge_id,
      false,
      err.payment_intent?.id ?? null,
      err.code ?? "card_declined",
      err.code === "authentication_required",
    );
    return "declined";
  }
  await store.recordPaymentIntent(c.charge_id, pi.id);
  if (pi.status === "succeeded") {
    await store.result(c.charge_id, true, pi.id, null, false);
    return "charged";
  }
  if (DECLINED_STATUSES.has(pi.status)) {
    await store.result(c.charge_id, false, pi.id, pi.status, pi.status === "requires_action");
    return "declined";
  }
  return "pending"; // e.g. processing: the webhook settles it
}
