// Bills due charges, settles stuck ones and sends pending refunds. Called
// every minute by the scheduler with the CRON_SECRET. Rows are claimed with
// SKIP LOCKED; Stripe idempotency keys come from our row ids (see run.ts).
import { db } from "../_shared/db.ts";
import { env, handler, json, requireCron } from "../_shared/http.ts";
import { idem, stripe } from "../_shared/stripe.ts";
import { attemptCharge, type ChargeStore, type DueCharge, type Payments } from "./run.ts";

Deno.serve(handler(async (req) => {
  requireCron(req, env("CRON_SECRET"));
  const sql = db();
  const s = stripe();
  const store: ChargeStore = {
    result: async (id, ok, pi, code, needsAction) => {
      await sql`select private.charge_result(${id}, ${ok}, ${pi}, ${code}, ${needsAction})`;
    },
    recordPaymentIntent: async (id, pi) => {
      await sql`select private.record_payment_intent(${id}, ${pi})`;
    },
  };
  const payments: Payments = {
    createPaymentIntent: (params, key) =>
      s.paymentIntents.create(params as never, { idempotencyKey: key }) as unknown as Promise<
        { id: string; status: string }
      >,
  };

  const summary = { charged: 0, declined: 0, pending: 0, reconciled: 0, refunds: 0 };
  // Stuck first: repeat the same attempt with the same key and settle from Stripe's answer.
  for (const c of await sql<DueCharge[]>`select * from private.claim_stuck_charges(50)`) {
    await attemptCharge(c, store, payments);
    summary.reconciled++;
  }
  for (const c of await sql<DueCharge[]>`select * from private.claim_due_charges(50)`) {
    summary[await attemptCharge(c, store, payments)]++;
  }

  for (const r of await sql`select * from private.claim_due_refunds(50)`) {
    try {
      await s.refunds.create(
        { payment_intent: r.stripe_payment_intent_id, amount: Number(r.amount_minor) },
        { idempotencyKey: idem.refund(r.refund_id) },
      );
      await sql`select private.refund_result(${r.refund_id}, true)`;
      summary.refunds++;
    } catch (e) {
      console.error(`refund ${r.refund_id} failed: ${(e as Error).message}`);
      await sql`select private.refund_result(${r.refund_id}, false)`;
    }
  }
  return json(summary);
}));
