// Sends scheduled vendor payouts as Stripe transfers. Called daily by the
// scheduler with the CRON_SECRET, after private.build_payouts() has run.
// Only vendor shares are ever paid (see build_payouts); idempotency key = payout id.
// Connected accounts are on manual payouts, so a transfer only fills the
// vendor's Stripe balance. Money goes on to the bank in a second step, only
// when the current bank account has a recorded bank-check match and no
// bank-change pause, and only to the external account with that fingerprint.
import { db } from "../_shared/db.ts";
import { env, handler, json, requireCron } from "../_shared/http.ts";
import { idem, stripe } from "../_shared/stripe.ts";
import { currentDefaultBank } from "../_shared/vendor.ts";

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
  const schedulesReset = await keepManual(sql, s);
  return json({ ...summary, schedules_reset: schedulesReset, bank: await bankPayouts(sql, s) });
}));

type Sql = ReturnType<typeof db>;
type StripeClient = ReturnType<typeof stripe>;

async function bankPayouts(sql: Sql, s: StripeClient) {
  const out = { sent: 0, skipped: 0, failed: 0 };
  for (const v of await sql`select * from private.bank_payouts_due()`) {
    try {
      const account = await s.accounts.retrieve(v.stripe_account_id);
      if (account.settings?.payouts?.schedule?.interval !== "manual") {
        // Never rely on a schedule someone changed: put it back to manual.
        await s.accounts.update(v.stripe_account_id, {
          settings: { payouts: { schedule: { interval: "manual" } } },
        });
      }
      const bank = await currentDefaultBank(s.accounts, v.stripe_account_id);
      if (!bank?.id || bank.fingerprint !== v.fingerprint) {
        out.skipped++; // the bank changed since the check: the webhook will record it
        continue;
      }
      const balance = await s.balance.retrieve({ stripeAccount: v.stripe_account_id });
      for (const b of balance.available) {
        if (b.amount <= 0) continue;
        const [{ id }] =
          await sql`select private.start_bank_payout(${v.vendor_id}, ${v.fingerprint}, ${bank.id},
                                                                    ${b.amount}, ${b.currency}) as id`;
        if (!id) {
          out.skipped++;
          break;
        }
        const payout = await s.payouts.create({
          amount: b.amount,
          currency: b.currency,
          destination: bank.id,
          metadata: { vendor_id: v.vendor_id, bank_payout_id: id },
        }, { stripeAccount: v.stripe_account_id, idempotencyKey: `bank-payout:${id}` });
        await sql`select private.bank_payout_created(${id}, ${payout.id})`;
        out.sent++;
      }
    } catch (e) {
      console.error(`bank payout for vendor ${v.vendor_id} failed: ${(e as Error).message}`);
      out.failed++;
    }
  }
  return out;
}

/** Every vendor account stays on manual payouts; a changed schedule is put back and admins are told. */
async function keepManual(sql: Sql, s: StripeClient): Promise<number> {
  let n = 0;
  for (const v of await sql`select * from private.vendor_stripe_accounts()`) {
    try {
      if (await ensureManual(s, v.stripe_account_id, sql)) n++;
    } catch (e) {
      console.error(`schedule check for vendor ${v.vendor_id} failed: ${(e as Error).message}`);
    }
  }
  return n;
}

async function ensureManual(s: StripeClient, accountId: string, sql: Sql): Promise<boolean> {
  const account = await s.accounts.retrieve(accountId);
  const interval = account.settings?.payouts?.schedule?.interval ?? "unknown";
  if (interval === "manual") return false;
  await s.accounts.update(accountId, { settings: { payouts: { schedule: { interval: "manual" } } } });
  await sql`select private.payout_schedule_reset(${accountId}, ${interval})`;
  return true;
}
