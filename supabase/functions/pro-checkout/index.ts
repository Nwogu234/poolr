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

  // A checkout left unfinished: reuse its subscription rather than starting another.
  let subscription = acct.stripe_subscription_id
    ? await stripe().subscriptions.retrieve(acct.stripe_subscription_id, {
      expand: ["latest_invoice.payment_intent"],
    })
    : null;
  if (!subscription || subscription.status !== "incomplete") {
    subscription = await stripe().subscriptions.create({
      customer,
      items: [{ price: env("STRIPE_PRO_PRICE_ID") }],
      payment_behavior: "default_incomplete",
      payment_settings: { save_default_payment_method: "on_subscription", payment_method_types: ["card"] },
      expand: ["latest_invoice.payment_intent"],
      metadata: { user_id: user.id, purpose: "poolr_pro" },
    });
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
