// Runs queued Claude jobs: inspection drafts (an inspector checks them),
// staff-only notes on escalated disputes and checks of Resources posts. Called every few minutes by the
// scheduler with the CRON_SECRET. Claude never changes a decision or money.
import { db } from "../_shared/db.ts";
import { env, handler, json, requireCron } from "../_shared/http.ts";
import { AiRefused, structured, untrusted } from "../_shared/claude.ts";
import {
  DISPUTE_SCHEMA,
  DISPUTE_SYSTEM,
  INSPECTION_SYSTEM,
  inspectionSchema,
  RESOURCE_SCHEMA,
  RESOURCE_SYSTEM,
} from "./prompts.ts";

type Draft = { area_scores: Record<string, number>; strengths: string[]; improvements: string[] };

Deno.serve(handler(async (req) => {
  requireCron(req, env("CRON_SECRET"));
  const sql = db();
  const summary = { drafted: 0, reviewed: 0, checked: 0, failed: 0 };
  for (const job of await sql`select * from private.claim_ai_jobs(2)`) {
    try {
      if (job.kind === "inspection.draft") {
        const [{ ctx }] = await sql`select private.inspection_context(${job.target_id}) as ctx`;
        if (!ctx) {
          await sql`select private.finish_ai_job(${job.job_id})`;
          continue;
        }
        const { weights, facts, quarter, ...written } = ctx;
        const draft = await structured<Draft>(
          INSPECTION_SYSTEM,
          `Quarter: ${quarter}\nArea weights: ${JSON.stringify(weights)}\nFacts from Poolr's records: ${
            JSON.stringify(facts)
          }\n\n` +
            untrusted("vendor listing, vendor answers and member feedback", written),
          inspectionSchema(weights),
        );
        draft.strengths = draft.strengths.slice(0, 5);
        draft.improvements = draft.improvements.slice(0, 5);
        await sql`select private.save_inspection_draft(${job.target_id}, ${sql.json(draft)})`;
        summary.drafted++;
      } else if (job.kind === "dispute.ai_review") {
        const [{ ctx }] = await sql`select private.dispute_context(${job.target_id}) as ctx`;
        if (!ctx) {
          await sql`select private.finish_ai_job(${job.job_id})`;
          continue;
        }
        const { held_minor, currency, category, wanted_fix, similar_past_outcomes, ...written } = ctx;
        const result = await structured<{ refund_minor: number }>(
          DISPUTE_SYSTEM,
          `Category: ${category}. Member asked for: ${wanted_fix}. Money held: ${held_minor} ${currency} (minor units).\n` +
            `Past decided cases in this category: ${JSON.stringify(similar_past_outcomes)}\n\n` +
            untrusted("case thread, vendor offer and listing", written),
          DISPUTE_SCHEMA,
        );
        result.refund_minor = Math.min(result.refund_minor, Number(held_minor));
        await sql`select private.save_dispute_ai(${job.target_id}, ${sql.json(result)})`;
        summary.reviewed++;
      } else if (job.kind === "resource.ai_check") {
        const [{ ctx }] = await sql`select private.resource_context(${job.target_id}) as ctx`;
        if (ctx) {
          const { kind, event_at, from_vendor, ...written } = ctx;
          const result = await structured<{ notes: string; suggestion: string }>(
            RESOURCE_SYSTEM,
            `Post type: ${kind}. From a vetted vendor: ${from_vendor ? "yes" : "no"}. Event date: ${
              event_at ?? "none"
            }.\n\n` +
              untrusted("the post", written),
            RESOURCE_SCHEMA,
          );
          await sql`select private.save_resource_ai(${job.target_id}, ${sql.json(result)})`;
          summary.checked++;
        }
      }
      // Done: never claimed again.
      await sql`select private.finish_ai_job(${job.job_id})`;
    } catch (e) {
      summary.failed++;
      console.error(`ai job ${job.job_id} (${job.kind}) failed: ${(e as Error).message}`);
      const msg = (e as Error).message ?? "error";
      // A refusal won't change on retry: hand it to staff. Others retry with backoff, up to 3 tries.
      if (e instanceof AiRefused) await sql`select private.fail_ai_job(${job.job_id}, ${msg})`;
      else await sql`select private.retry_ai_job(${job.job_id}, ${msg})`;
    }
  }
  return json(summary);
}));
