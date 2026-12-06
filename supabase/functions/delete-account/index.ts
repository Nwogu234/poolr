// Delete my account. Needs a recent sign-in. The database step (as the
// caller) checks nothing is still running, closes the businesses they own and
// scrubs the profile; then the sign-in is removed (soft delete keeps the row
// that past payments and comments point to, with the email scrubbed). Body: {}.
import { requireRecentAuth, requireUser } from "../_shared/auth.ts";
import { asCaller, asService, dbError } from "../_shared/clients.ts";
import { handler, HttpError, json } from "../_shared/http.ts";
import { db } from "../_shared/db.ts";
import { stripe } from "../_shared/stripe.ts";

Deno.serve(handler(async (req) => {
  const user = await requireUser(req);
  requireRecentAuth(req);

  const { error } = await asCaller(req).rpc("delete_account");
  if (error) {
    const { code, hint } = dbError(error);
    const status = code === "INTERNAL" ? 500 : code === "REAUTH_REQUIRED" ? 401 : 409;
    if (code === "INTERNAL") console.error("delete_account failed");
    throw new HttpError(status, code, hint);
  }

  // Pro is per person: stop it now so a deleted account is never billed again.
  const [pro] = await db()`select * from private.pro_account(${user.id})`;
  if (pro?.stripe_subscription_id && !["canceled", "incomplete_expired"].includes(pro.status ?? "")) {
    await stripe().subscriptions.cancel(pro.stripe_subscription_id).catch((e) => {
      if ((e as { code?: string }).code !== "resource_missing") throw e;
    });
  }

  const { error: authError } = await asService().auth.admin.deleteUser(user.id, true);
  if (authError) throw new Error("auth delete failed"); // profile already scrubbed; safe to retry
  return json({ ok: true });
}));
