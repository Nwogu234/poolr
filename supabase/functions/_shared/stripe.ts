import Stripe from "stripe";
import { env } from "./http.ts";

export const STRIPE_API_VERSION = "2024-12-18.acacia";

let _stripe: Stripe | null = null;
export function stripe(): Stripe {
  _stripe ??= new Stripe(env("STRIPE_SECRET_KEY"), {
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
  charge: (chargeId: string, attempt: number) => `charge:${chargeId}:attempt:${attempt}`,
  refund: (refundId: string) => `refund:${refundId}`,
};
