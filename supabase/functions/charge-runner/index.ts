// Bills due charges and sends pending refunds. Called every minute by the
// scheduler with the CRON_SECRET. Claims rows with SKIP LOCKED, so two runs
// never take the same charge; Stripe idempotency keys come from our row ids.
import type Stripe from "stripe";
import { db } from "../_shared/db.ts";
import { env, handler, json, requireCron } from "../_shared/http.ts";
import { idem, stripe } from "../_shared/stripe.ts";

Deno.serve(handler(async (req) => {
  requireCron(req, env("CRON_SECRET"));
  const sql = db();
  const s = stripe();
  const summary = { charged: 0, failed: 0, refunds: 0 };

  const due = await sql`select * from private.claim_due_charges(50)`;
  for (const c of due) {
    if (!c.stripe_customer_id || !c.stripe_payment_method_id) {
      await sql`select private.charge_result(${c.charge_id}, false, null, 'no_card', false)`;
      summary.failed++;
      continue;
    }
    try {
      const pi = await s.paymentIntents.create({
        amount: Number(c.amount_minor),
        currency: String(c.currency).toLowerCase(),
        customer: c.stripe_customer_id,
        payment_method: c.stripe_payment_method_id,
        off_session: true,
        confirm: true,
        description: c.description,
        transfer_group: `pool_${c.pool_id}`,
        metadata: { charge_id: c.charge_id, business_id: c.business_id, pool_id: c.pool_id },
      }, { idempotencyKey: idem.charge(c.charge_id, c.attempt) });
      if (pi.status === "succeeded") {
        await sql`select private.charge_result(${c.charge_id}, true, ${pi.id})`;
        summary.charged++;
      }
      // Other statuses (processing) are settled by the webhook.
    } catch (e) {
      const err = e as Stripe.errors.StripeError & { payment_intent?: { id: string } };
      const needsAction = err.code === "authentication_required";
      await sql`select private.charge_result(${c.charge_id}, false, ${err.payment_intent?.id ?? null},
        ${err.code ?? "error"}, ${needsAction})`;
      summary.failed++;
    }
  }

  const refunds = await sql`select * from private.claim_due_refunds(50)`;
  for (const r of refunds) {
    try {
      await s.refunds.create({ payment_intent: r.stripe_payment_intent_id, amount: Number(r.amount_minor) }, {
        idempotencyKey: idem.refund(r.refund_id),
      });
      await sql`select private.refund_result(${r.refund_id}, true)`;
      summary.refunds++;
    } catch (e) {
      console.error(`refund ${r.refund_id} failed: ${(e as Error).message}`);
      await sql`select private.refund_result(${r.refund_id}, false)`;
    }
  }
  return json(summary);
}));
