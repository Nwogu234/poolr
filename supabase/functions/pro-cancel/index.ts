// Cancel Poolr Pro at the end of the paid month. Body: {}.
// Returns { pro_renews_at } (the date Pro ends). Signed in; no extra step, so
// cancelling is never harder than starting.
import { db } from "../_shared/db.ts";
import { requireUser } from "../_shared/auth.ts";
import { handler, HttpError, json } from "../_shared/http.ts";
import { stripe } from "../_shared/stripe.ts";

Deno.serve(handler(async (req) => {
  const user = await requireUser(req);
  const sql = db();
  const [acct] = await sql`select * from private.pro_account(${user.id})`;
  if (!acct?.stripe_subscription_id || !["active", "trialing", "past_due"].includes(acct.status)) {
    throw new HttpError(409, "WRONG_STATE", "You don't have Pro.");
  }
  const sub = await stripe().subscriptions.update(acct.stripe_subscription_id, {
    cancel_at_period_end: true,
  });
  const endsAt = new Date(sub.current_period_end * 1000).toISOString();
  // Record now so the app updates at once; the webhook confirms the same values.
  await sql`select private.pro_subscription_changed(${sub.id}, ${sub.customer as string}, ${sub.status},
                                                   ${sub.cancel_at_period_end}, ${endsAt})`;
  return json({ pro_renews_at: endsAt });
}));
