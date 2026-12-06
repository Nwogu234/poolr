// Sends scheduled vendor payouts as Stripe transfers. Called daily by the
// scheduler with the CRON_SECRET, after private.build_payouts() has run.
// Only vendor shares are ever paid (see build_payouts); idempotency key = payout id.
import { db } from "../_shared/db.ts";
import { env, handler, json, requireCron } from "../_shared/http.ts";
import { idem, stripe } from "../_shared/stripe.ts";

Deno.serve(handler(async (req) => {
  requireCron(req, env("CRON_SECRET"));
  const sql = db();
  const s = stripe();
  await sql`select private.build_payouts()`;
  const summary = { paid: 0, failed: 0, unknown: 0 };
  for (const p of await sql`select * from private.claim_due_payouts(20)`) {
    try {
      const transfer = await s.transfers.create({
        amount: Number(p.amount_minor),
        currency: String(p.currency).toLowerCase(),
        destination: p.stripe_account_id,
        transfer_group: `payout_${p.payout_id}`,
        metadata: { payout_id: p.payout_id, vendor_id: p.vendor_id },
      }, { idempotencyKey: idem.payout(p.payout_id) });
      await sql`select private.payout_result(${p.payout_id}, true, ${transfer.id})`;
      summary.paid++;
    } catch (e) {
      const err = e as { type?: string; code?: string; message?: string };
      if (err.type === "StripeInvalidRequestError" || err.type === "StripePermissionError") {
        // A definite refusal (e.g. account not enabled): mark failed for finance.
        await sql`select private.payout_result(${p.payout_id}, false, null, ${err.code ?? "refused"})`;
        summary.failed++;
      } else {
        // Unknown outcome (timeout, 5xx): leave it 'sent' for finance to check in
        // Stripe by transfer_group; never re-send under a new key.
        console.error(`payout ${p.payout_id} outcome unknown: ${err.message}`);
        summary.unknown++;
      }
    }
  }
  return json(summary);
}));
