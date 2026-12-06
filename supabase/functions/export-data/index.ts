// Download my data. Needs a recent sign-in ("Confirm it's you"), 3 a day.
// Builds the JSON on the server, keeps it in the private "exports" bucket and
// returns a link that works for 15 minutes. Body: {}.
import { db } from "../_shared/db.ts";
import { requireRecentAuth, requireUser } from "../_shared/auth.ts";
import { asService } from "../_shared/clients.ts";
import { handler, HttpError, json } from "../_shared/http.ts";

Deno.serve(handler(async (req) => {
  const user = await requireUser(req);
  requireRecentAuth(req);
  const sql = db();

  const [{ ok }] = await sql`select private.count_export(${user.id}) as ok`;
  if (!ok) throw new HttpError(429, "RATE_LIMITED", "You can download your data 3 times a day.");

  const [{ payload }] = await sql`select private.export_payload(${user.id}) as payload`;
  const [{ minutes }] = await sql`select private.rule_int('export.link_minutes') as minutes`;

  const path = `${user.id}/poolr-data-${new Date().toISOString().replace(/[:.]/g, "-")}.json`;
  const storage = asService().storage.from("exports");
  // Only the newest export is kept per person; the hourly housekeeping job
  // removes anything older than an hour (private.stale_exports).
  const old = await storage.list(user.id, { limit: 20 });
  if (old.data?.length) await storage.remove(old.data.map((f) => `${user.id}/${f.name}`));
  const body = new Blob([JSON.stringify(payload, null, 2)], { type: "application/json" });
  const up = await storage.upload(path, body, { contentType: "application/json", upsert: false });
  if (up.error) throw new Error(`export upload failed: ${up.error.message}`);

  const expiresIn = Number(minutes) * 60;
  const signed = await storage.createSignedUrl(path, expiresIn, { download: "poolr-data.json" });
  if (signed.error || !signed.data) throw new Error("export link failed");

  return json({
    download_url: signed.data.signedUrl,
    expires_at: new Date(Date.now() + expiresIn * 1000).toISOString(),
  });
}));
