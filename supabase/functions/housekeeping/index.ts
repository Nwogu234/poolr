// Hourly tidy-up, called by the scheduler with the CRON_SECRET:
// - deletes data-export files older than an hour (through the storage API, so
//   the files themselves go, not just their rows);
// - detaches cards at Stripe that were removed in Poolr (sandbox until live).
import { db } from "../_shared/db.ts";
import { asService } from "../_shared/clients.ts";
import { env, handler, json, requireCron } from "../_shared/http.ts";
import { stripe } from "../_shared/stripe.ts";

Deno.serve(handler(async (req) => {
  requireCron(req, env("CRON_SECRET"));
  const sql = db();
  const summary = { exports_deleted: 0, cards_detached: 0, card_errors: 0 };

  const stale = await sql<{ name: string }[]>`select name from private.stale_exports(500) as name`;
  if (stale.length) {
    const { data, error } = await asService().storage.from("exports").remove(stale.map((r) => r.name));
    if (error) console.error("export purge failed");
    summary.exports_deleted = data?.length ?? 0;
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
  return json(summary);
}));
