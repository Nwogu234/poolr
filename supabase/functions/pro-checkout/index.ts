// Start Poolr Pro (9c): a monthly subscription for the signed-in person.
// Body: {}. Recent sign-in (a card is saved). Returns what Stripe's payment
// sheet needs to confirm the first payment: { client_secret, ephemeral_key,
// customer_id }. Pro switches on when Stripe's webhook confirms it.
import { db } from "../_shared/db.ts";
import { requireRecentAuth, requireUser } from "../_shared/auth.ts";
import { env, handler, HttpError, json } from "../_shared/http.ts";
import { stripe, STRIPE_API_VERSION } from "../_shared/stripe.ts";

Deno.serve(handler(async (req) => {
  const user = await requireUser(req);
  requireRecentAuth(req);
  const sql = db();

  const [profile] =
    await sql`select pro_status, frozen, banned, deleted_at from public.profiles where id = ${user.id}`;
  if (!profile || profile.frozen || profile.banned || profile.deleted_at) {
    throw new HttpError(403, "ACCOUNT_FROZEN");
  }
  if (profile.pro_status !== "none") throw new HttpError(409, "WRONG_STATE", "You already have Pro.");

  const [{ ok }] = await sql`select private.rate_limit(${
    "pro_checkout:" + user.id
  }, 5, '1 hour'::interval) as ok`;
  if (!ok) throw new HttpError(429, "RATE_LIMITED");

  let [acct] = await sql`select * from private.pro_account(${user.id})`;
  if (!acct) {
    const created = await stripe().customers.create(
      { email: user.email, metadata: { user_id: user.id, purpose: "poolr_pro" } },
      { idempotencyKey: `pro-customer:${user.id}` },
    );
    await sql`select private.set_pro_customer(${user.id}, ${created.id})`;
    [acct] = await sql`select * from private.pro_account(${user.id})`;
  }
  const customer = acct.stripe_customer_id as string;

  // One live subscription per person. If Stripe already has one that is paid
  // (the webhook may not have landed yet), record it and stop: never bill twice.
  let subscription = acct.stripe_subscription_id
    ? await stripe().subscriptions.retrieve(acct.stripe_subscription_id, {
      expand: ["latest_invoice.payment_intent"],
    })
    : null;
  if (subscription?.status === "unpaid") {
    // Stripe stopped retrying an old one: close it before starting again.
    await stripe().subscriptions.cancel(subscription.id);
    subscription = null;
  }
  if (subscription && ["active", "trialing", "past_due"].includes(subscription.status)) {
    await sql`select private.pro_subscription_changed(${subscription.id}, ${customer}, ${subscription.status},
      ${subscription.cancel_at_period_end}, ${
      new Date(subscription.current_period_end * 1000).toISOString()
    })`;
    throw new HttpError(409, "WRONG_STATE", "You already have Pro.");
  }
  // An unfinished checkout is reused; a new one only when there is none or it ended.
  if (!subscription || subscription.status !== "incomplete") {
    // Ends here only with none, canceled or incomplete_expired.
    subscription = await stripe().subscriptions.create({
      customer,
      items: [{ price: env("STRIPE_PRO_PRICE_ID") }],
      payment_behavior: "default_incomplete",
      payment_settings: { save_default_payment_method: "on_subscription", payment_method_types: ["card"] },
      expand: ["latest_invoice.payment_intent"],
      metadata: { user_id: user.id, purpose: "poolr_pro" },
    }, { idempotencyKey: `pro-subscription:${user.id}:${acct.stripe_subscription_id ?? "first"}` });
    await sql`select private.set_pro_subscription(${user.id}, ${subscription.id})`;
  }

  const invoice = subscription.latest_invoice as
    | { payment_intent?: { client_secret?: string | null } | null }
    | null;
  const clientSecret = invoice?.payment_intent?.client_secret;
  if (!clientSecret) throw new Error("subscription has no payment to confirm");
  const ephemeralKey = await stripe().ephemeralKeys.create({ customer }, { apiVersion: STRIPE_API_VERSION });

  return json({ client_secret: clientSecret, ephemeral_key: ephemeralKey.secret, customer_id: customer });
}));
