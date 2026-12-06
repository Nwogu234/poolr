// Sends what the inbox holds as push and email, following each person's
// choices (money and security always on), and emails to people outside
// Poolr (pool and vendor invites, with unsubscribe). Called every minute by
// the scheduler with the CRON_SECRET. Each message is sent at most once.
import { db } from "../_shared/db.ts";
import { env, handler, json, requireCron } from "../_shared/http.ts";
import { copyFor, emailHtml, poolInviteEmail, vendorInviteEmail } from "./copy.ts";
import { Push, sendEmail } from "./senders.ts";

Deno.serve(handler(async (req) => {
  requireCron(req, env("CRON_SECRET"));
  const sql = db();
  const appUrl = env("APP_URL").replace(/\/$/, "");
  const resendKey = env("RESEND_API_KEY");
  const from = env("EMAIL_FROM");
  const fcmJson = Deno.env.get("FCM_SERVICE_ACCOUNT");
  const push = fcmJson ? new Push(fcmJson) : null;
  const summary = { fanned_out: 0, pushes: 0, emails: 0, invites: 0, dropped_tokens: 0, failed: 0 };

  const [{ n }] = await sql`select private.fanout_outbox() as n`;
  summary.fanned_out = n;

  for (const d of await sql`select * from private.claim_deliveries(100)`) {
    const { title, body } = copyFor(d.kind, d.category);
    if (d.want_push && push) {
      for (const token of d.tokens as string[]) {
        try {
          const r = await push.send(token, title, body, { kind: d.kind, notification_id: d.notification_id });
          if (r === "gone") {
            await sql`select private.drop_push_token(${token})`;
            summary.dropped_tokens++;
          } else summary.pushes++;
        } catch (e) {
          summary.failed++;
          console.error(`push ${d.notification_id}: ${(e as Error).message}`);
        }
      }
    }
    if (d.want_email && d.email) {
      try {
        await sendEmail(resendKey, from, {
          to: d.email,
          subject: title,
          html: emailHtml(title, [body], { label: "Open Poolr", url: `${appUrl}/inbox` }),
          text: `${body}\n\nOpen Poolr: ${appUrl}/inbox`,
          idempotencyKey: `n-${d.notification_id}`,
        });
        summary.emails++;
      } catch (e) {
        summary.failed++;
        console.error(`email ${d.notification_id}: ${(e as Error).message}`);
      }
    }
  }

  for (const m of await sql`select * from private.claim_external_emails(50)`) {
    const t = encodeURIComponent(m.unsubscribe_token);
    const unsubscribeUrl = `${appUrl}/unsubscribe?t=${t}`;
    // one-click unsubscribe (POST) goes to the unsubscribe function
    const listUnsubscribeUrl = `${env("SUPABASE_URL").replace(/\/$/, "")}/functions/v1/unsubscribe?t=${t}`;
    const content = m.kind === "pool.invite_email"
      ? poolInviteEmail({ data: m.data, unsubscribeUrl, appUrl })
      : vendorInviteEmail({ data: m.data, unsubscribeUrl, appUrl });
    try {
      await sendEmail(resendKey, from, {
        to: m.to_email,
        ...content,
        listUnsubscribeUrl,
        idempotencyKey: `o-${m.job_id}`,
      });
      summary.invites++;
    } catch (e) {
      summary.failed++;
      console.error(`invite ${m.job_id}: ${(e as Error).message}`);
    }
  }
  return json(summary);
}));
