// Opens the vendor's Stripe payouts page (Express dashboard), where they change
// their bank once Stripe onboarding has started (option A, the product owner 6 Dec).
// Body: { vendor_id }. Owner only, recent sign-in, 10 an hour, audited.
// Returns { url } (single use, short-lived; open it straight away, never store it).
import { db } from "../_shared/db.ts";
import { requireRecentAuth, requireUser } from "../_shared/auth.ts";
import { handler, HttpError, json, requireUuid } from "../_shared/http.ts";
import { stripe } from "../_shared/stripe.ts";
import { requireVendorOwner } from "../_shared/vendor.ts";

Deno.serve(handler(async (req) => {
  const user = await requireUser(req);
  requireRecentAuth(req);
  const body = await req.json().catch(() => ({}));
  const vendorId = requireUuid(body.vendor_id, "vendor_id");
  await requireVendorOwner(user.id, vendorId);
  const sql = db();

  const [{ ok }] = await sql`select private.rate_limit(${
    "stripe_login:" + vendorId
  }, 10, '1 hour'::interval) as ok`;
  if (!ok) throw new HttpError(429, "RATE_LIMITED");

  const [{ account }] = await sql`select private.vendor_stripe_account(${vendorId}) as account`;
  const [{ made }] = await sql`select private.connect_link_made(${vendorId}) as made`;
  if (!account || !made) {
    throw new HttpError(409, "NO_STRIPE_ACCOUNT", "Finish your Stripe ID check first.");
  }
  let link;
  try {
    link = await stripe().accounts.createLoginLink(account);
  } catch (e) {
    if ((e as { type?: string }).type === "StripeInvalidRequestError") {
      // Stripe only allows a login link once onboarding details are submitted.
      throw new HttpError(409, "NO_STRIPE_ACCOUNT", "Finish your Stripe ID check first.");
    }
    throw e;
  }
  const url = new URL(link.url);
  if (url.protocol !== "https:" || !(url.hostname === "stripe.com" || url.hostname.endsWith(".stripe.com"))) {
    throw new Error("unexpected Stripe login link host");
  }
  await sql`select private.audit_for(${user.id}, 'vendor.stripe_dashboard_opened', 'vendor', ${vendorId})`;
  return json({ url: link.url });
}));
