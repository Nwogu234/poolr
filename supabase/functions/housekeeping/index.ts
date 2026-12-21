// Hourly tidy-up, called by the scheduler with the CRON_SECRET:
// - deletes data-export files older than an hour (through the storage API, so
//   the files themselves go, not just their rows). If storage refuses, the
//   files left are counted, admins are alerted and the run answers 500;
// - detaches cards at Stripe that were removed in Poolr (sandbox until live).
import { db } from "../_shared/db.ts";
import { asService } from "../_shared/clients.ts";
import { env, handler, json, requireCron } from "../_shared/http.ts";
import { stripe } from "../_shared/stripe.ts";

Deno.serve(handler(async (req) => {
  requireCron(req, env("CRON_SECRET"));
  const sql = db();
  const summary = { exports_deleted: 0, export_errors: 0, cards_detached: 0, card_errors: 0 };

  const stale = await sql<{ name: string }[]>`select name from private.stale_exports(500) as name`;
  if (stale.length) {
    const { data, error } = await asService().storage.from("exports").remove(stale.map((r) => r.name));
    summary.exports_deleted = data?.length ?? 0;
    // Storage can also answer "no error" while removing fewer files than asked
    // (a low-rights caller sees nothing to remove), so count the shortfall.
    const left = stale.length - summary.exports_deleted;
    if (error || left > 0) {
      summary.export_errors = left;
      console.error(`export purge failed: ${left} file(s) left`);
      try {
        await sql`select private.export_purge_failed(${left}, ${
          error?.message || "removed fewer than asked"
        })`;
      } catch {
        console.error("export purge alert could not be recorded");
      }
    }
  }

  for (
    const c of await sql<{ payment_method_id: string; stripe_payment_method_id: string }[]>`
    select * from private.cards_to_detach(50)`
  ) {
    try {
      await stripe().paymentMethods.detach(c.stripe_payment_method_id);
      await sql`select private.card_detached(${c.payment_method_id})`;
      summary.cards_detached++;
    } catch (e) {
      // Already detached or gone at Stripe: nothing left to do.
      if (
        (e as { code?: string }).code === "resource_missing" ||
        (e as { statusCode?: number }).statusCode === 400
      ) {
        await sql`select private.card_detached(${c.payment_method_id})`;
      } else {
        summary.card_errors++;
      }
    }
  }
  // A non-200 also marks the run as failing for whoever reads the job log.
  return json(summary, summary.export_errors > 0 ? 500 : 200);
}));
