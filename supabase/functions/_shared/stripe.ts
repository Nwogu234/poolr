import Stripe from "stripe";
import { env } from "./http.ts";

export const STRIPE_API_VERSION = "2024-12-18.acacia";

/**
 * Poolr runs on the Stripe sandbox until launch. A live key (sk_live_, rk_live_)
 * is refused unless the separate ALLOW_LIVE_STRIPE secret is set to "yes", so a
 * live key pasted by mistake can never move real money.
 */
export function checkStripeKey(key: string, allowLive: string | undefined): string {
  if (/^(sk|rk)_live_/.test(key) && allowLive !== "yes") {
    throw new Error("live Stripe key refused: set ALLOW_LIVE_STRIPE=yes only at launch");
  }
  return key;
}

let _stripe: Stripe | null = null;
export function stripe(): Stripe {
  _stripe ??= new Stripe(checkStripeKey(env("STRIPE_SECRET_KEY"), Deno.env.get("ALLOW_LIVE_STRIPE")), {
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
