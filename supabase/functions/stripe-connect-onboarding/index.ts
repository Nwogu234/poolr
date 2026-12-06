// Vendor payout onboarding: Stripe-hosted ID + selfie and business checks.
// Body: { vendor_id }. Owner only, recent sign-in. Returns { url } to open.
import { db } from "../_shared/db.ts";
import { requireRecentAuth, requireUser } from "../_shared/auth.ts";
import { env, handler, HttpError, json, requireUuid } from "../_shared/http.ts";
import { stripe } from "../_shared/stripe.ts";
import { connectAccountParams, requireVendorOwner } from "../_shared/vendor.ts";

Deno.serve(handler(async (req) => {
  const user = await requireUser(req);
  requireRecentAuth(req);
  const body = await req.json().catch(() => ({}));
  const vendorId = requireUuid(body.vendor_id, "vendor_id");
  const vendor = await requireVendorOwner(user.id, vendorId);
  const sql = db();

  const [{ ok }] = await sql`select private.rate_limit(${
    "connect_link:" + vendorId
  }, 10, '1 hour'::interval) as ok`;
  if (!ok) throw new HttpError(429, "RATE_LIMITED");

  let [{ account }] = await sql`select private.vendor_stripe_account(${vendorId}) as account`;
  if (!account) {
    const created = await stripe().accounts.create(connectAccountParams(vendor), {
      idempotencyKey: `connect-account:${vendorId}`,
    });
    await sql`select private.set_vendor_stripe_account(${vendorId}, ${created.id})`;
    [{ account }] = await sql`select private.vendor_stripe_account(${vendorId}) as account`;
  }

  // From the first link on, Stripe owns the bank details (Express): note it
  // before creating the link so Poolr never tries to set the bank afterwards.
  await sql`select private.mark_connect_link(${vendorId})`;
  const appUrl = env("APP_URL");
  const link = await stripe().accountLinks.create({
    account,
    type: "account_onboarding",
    refresh_url: `${appUrl}/vendor/payouts/onboarding?retry=1`,
    return_url: `${appUrl}/vendor/payouts/onboarding?done=1`,
    collection_options: { fields: "eventually_due" },
  });
  return json({ url: link.url, expires_at: new Date(link.expires_at * 1000).toISOString() });
}));
