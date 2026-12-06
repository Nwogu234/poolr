import Stripe from "stripe";
import { env } from "./http.ts";

export const STRIPE_API_VERSION = "2024-12-18.acacia";

/** Live money stays off until ALLOW_LIVE_STRIPE is exactly "true". */
export function liveAllowed(flag = Deno.env.get("ALLOW_LIVE_STRIPE")): boolean {
  return flag === "true";
}

/** While live is off, only test keys (sk_test_, rk_test_) are accepted. */
export function checkStripeKey(key: string, allowLive = liveAllowed()): string {
  if (!allowLive && !/^(sk|rk)_test_/.test(key)) {
    throw new Error(
      'LIVE_STRIPE_NOT_ALLOWED: only a Stripe test key is accepted while ALLOW_LIVE_STRIPE is not "true"',
    );
  }
  return key;
}

/** A live-mode event is refused while live is not allowed. */
export function refuseEvent(event: { livemode: boolean }, allowLive = liveAllowed()): boolean {
  return event.livemode === true && !allowLive;
}

let _stripe: Stripe | null = null;
export function stripe(): Stripe {
  _stripe ??= new Stripe(checkStripeKey(env("STRIPE_SECRET_KEY")), {
    apiVersion: STRIPE_API_VERSION as Stripe.LatestApiVersion,
    httpClient: Stripe.createFetchHttpClient(),
    maxNetworkRetries: 2,
  });
  return _stripe;
}

export const cryptoProvider = Stripe.createSubtleCryptoProvider();

/** Idempotency keys come from our own rows, never random values. */
export const idem = {
  customer: (businessId: string) => `customer:${businessId}`,
  refund: (refundId: string) => `refund:${refundId}`,
  payout: (payoutId: string) => `payout:${payoutId}`,
};
