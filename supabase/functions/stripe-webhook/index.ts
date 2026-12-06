// Stripe webhook. Verifies the signature on the raw body (5-minute tolerance),
// records each event id once, re-fetches the object from Stripe, then acts.
// Only Stripe events change payment state.
import type Stripe from "stripe";
import { db } from "../_shared/db.ts";
import { env, json } from "../_shared/http.ts";
import { cryptoProvider, refuseEvent, stripe } from "../_shared/stripe.ts";
import { currentDefaultBank } from "../_shared/vendor.ts";

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "METHOD_NOT_ALLOWED" }, 405);
  const signature = req.headers.get("stripe-signature");
  const body = await req.text();
  // Platform events and Connect (vendor account) events come to separate
  // endpoints in Stripe, each with its own signing secret; accept either.
  let event: Stripe.Event | null = null;
  for (const secret of [env("STRIPE_WEBHOOK_SECRET"), Deno.env.get("STRIPE_CONNECT_WEBHOOK_SECRET")]) {
    if (!secret) continue;
    try {
      event = await stripe().webhooks.constructEventAsync(body, signature ?? "", secret, 300, cryptoProvider);
      break;
    } catch {
      // try the next secret
    }
  }
  if (!event) return json({ error: "BAD_SIGNATURE" }, 400);
  if (refuseEvent(event)) {
    console.error(`live event ${event.id} refused: ALLOW_LIVE_STRIPE is not "true"`);
    return json({ error: "LIVE_STRIPE_NOT_ALLOWED" }, 400);
  }

  const sql = db();
  const inserted = await sql`
    insert into private.stripe_events (id, type) values (${event.id}, ${event.type})
    on conflict (id) do nothing returning id`;
  if (inserted.length === 0) {
    const [seen] = await sql`select processed_at from private.stripe_events where id = ${event.id}`;
    if (seen?.processed_at) return json({ received: true, duplicate: true });
  }

  try {
    await handle(event);
    await sql`update private.stripe_events set processed_at = now(), error = null where id = ${event.id}`;
    return json({ received: true });
  } catch (e) {
    const message = e instanceof Error ? e.message : String(e);
    await sql`update private.stripe_events set error = ${message.slice(0, 500)} where id = ${event.id}`;
    console.error(`webhook ${event.type} failed: ${message}`);
    return json({ error: "PROCESSING_FAILED" }, 500); // Stripe retries
  }
});

async function handle(event: Stripe.Event): Promise<void> {
  const sql = db();
  const s = stripe();
  const id = (event.data.object as { id: string }).id;

  switch (event.type) {
    case "setup_intent.succeeded": {
      const si = await s.setupIntents.retrieve(id, { expand: ["payment_method"] });
      const pm = si.payment_method as Stripe.PaymentMethod | null;
      const businessId = si.metadata?.business_id;
      if (!pm?.card || !businessId || typeof si.customer !== "string") return;
      await sql`select private.record_payment_method(${businessId}, ${pm.id}, ${si.customer},
        ${pm.card.brand}, ${pm.card.last4}, ${pm.card.exp_month}, ${pm.card.exp_year})`;
      return;
    }
    case "payment_intent.succeeded":
    case "payment_intent.payment_failed":
    case "payment_intent.requires_action": {
      const pi = await s.paymentIntents.retrieve(id);
      const chargeId = pi.metadata?.charge_id;
      if (!chargeId) return;
      const succeeded = pi.status === "succeeded";
      if (!succeeded && pi.status !== "requires_payment_method" && pi.status !== "requires_action") return;
      await sql`select private.charge_result(${chargeId}, ${succeeded}, ${pi.id},
        ${pi.last_payment_error?.code ?? null}, ${pi.status === "requires_action"})`;
      return;
    }
    case "charge.dispute.created":
    case "charge.dispute.closed": {
      const dispute = await s.disputes.retrieve(id);
      const pi = typeof dispute.payment_intent === "string"
        ? dispute.payment_intent
        : dispute.payment_intent?.id;
      if (!pi) return;
      await sql`select private.chargeback(${pi}, ${dispute.status})`;
      return;
    }
    case "account.updated": {
      if (!event.account) return; // Connect events only
      const account = await s.accounts.retrieve(id);
      const interval = account.settings?.payouts?.schedule?.interval;
      if (interval && interval !== "manual") { // no schedule given: the nightly sweep handles it
        // Payouts stay manual: money reaches a bank only after the bank check.
        await s.accounts.update(account.id, { settings: { payouts: { schedule: { interval: "manual" } } } });
        await sql`select private.payout_schedule_reset(${account.id}, ${interval})`;
      }
      await sql`
        update public.vendor_terms t set payouts_enabled = ${
        account.payouts_enabled === true
      }, updated_at = now()
          from private.vendor_payment_accounts a
         where a.vendor_id = t.vendor_id and a.stripe_account_id = ${account.id}`;
      await sql`
        update private.vendor_payment_accounts set identity_verified_at = coalesce(identity_verified_at, now())
         where stripe_account_id = ${account.id} and ${
        account.individual?.verification?.status === "verified"
      }`;
      return;
    }
    case "account.external_account.created":
    case "account.external_account.updated":
    case "account.external_account.deleted": {
      // C3: re-read the account's current default bank from Stripe; only a
      // different bank (fingerprint) pauses payouts and tells the vendor.
      if (!event.account) return;
      const current = await currentDefaultBank(s.accounts, event.account);
      if (!current) return;
      await sql`select private.vendor_bank_seen(${event.account}, ${current.fingerprint}, ${current.bank_name},
                                                ${current.last4}, ${current.account_holder_name})`;
      return;
    }
    case "payout.created": {
      if (!event.account) return;
      const payout = await s.payouts.retrieve(id, {}, { stripeAccount: event.account });
      const [{ ours }] = await sql`select private.bank_payout_seen(${event.account}, ${payout.id},
                                                                   ${
        payout.metadata?.bank_payout_id ?? null
      }) as ours`;
      if (!ours && payout.status === "pending") {
        // Not created by payout-runner: stop it (admins are already alerted).
        await s.payouts.cancel(payout.id, {}, { stripeAccount: event.account }).catch((e) =>
          console.error(`could not cancel payout ${payout.id}: ${(e as Error).message}`)
        );
      }
      return;
    }
    case "payout.paid":
    case "payout.failed":
    case "payout.canceled": {
      // Vendor bank payouts (Connect events only); re-read from Stripe.
      if (!event.account) return;
      const payout = await s.payouts.retrieve(id, {}, { stripeAccount: event.account });
      const status = payout.status === "paid"
        ? "paid"
        : payout.status === "failed"
        ? "failed"
        : payout.status === "canceled"
        ? "canceled"
        : null;
      if (status) {
        await sql`select private.bank_payout_status(${payout.id}, ${status}, ${payout.failure_code ?? null})`;
      }
      return;
    }
    case "customer.subscription.created":
    case "customer.subscription.updated":
    case "customer.subscription.deleted": {
      // Poolr Pro. Re-fetch so the latest state wins whatever order events arrive in.
      const sub = await s.subscriptions.retrieve(id);
      if (sub.metadata?.purpose !== "poolr_pro" || typeof sub.customer !== "string") return;
      await sql`select private.pro_subscription_changed(${sub.id}, ${sub.customer}, ${sub.status},
        ${sub.cancel_at_period_end}, ${new Date(sub.current_period_end * 1000).toISOString()})`;
      return;
    }
    default:
      return; // not an event we act on
  }
}
