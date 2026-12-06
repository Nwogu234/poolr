// Vendor business bank account (V0 step 2 and Settings). The browser turns the
// bank fields into a Stripe.js bank_account token; only the token reaches us.
// Body: { vendor_id, bank_token }. Owner only, recent sign-in.
// Returns { bank_name, last4, name_matches, payouts_paused_until }.
import { db } from "../_shared/db.ts";
import { requireRecentAuth, requireUser } from "../_shared/auth.ts";
import { handler, HttpError, json, requireUuid } from "../_shared/http.ts";
import { stripe } from "../_shared/stripe.ts";
import { connectAccountParams, requireVendorOwner } from "../_shared/vendor.ts";

const TOKEN = /^btok_[A-Za-z0-9]{8,64}$/;

Deno.serve(handler(async (req) => {
  const user = await requireUser(req);
  requireRecentAuth(req);
  const body = await req.json().catch(() => ({}));
  const vendorId = requireUuid(body.vendor_id, "vendor_id");
  if (typeof body.bank_token !== "string" || !TOKEN.test(body.bank_token)) {
    throw new HttpError(400, "INVALID_INPUT", "bank_token must be a Stripe bank account token");
  }
  const vendor = await requireVendorOwner(user.id, vendorId);
  const sql = db();

  const [{ ok }] = await sql`
    select private.rate_limit(${
    "bank_change:" + vendorId
  }, private.rule_int('vendor.bank_changes_per_day')::int,
                              '1 day'::interval) as ok`;
  if (!ok) throw new HttpError(429, "RATE_LIMITED", "Too many bank changes today. Please contact Poolr.");

  let [{ account }] = await sql`select private.vendor_stripe_account(${vendorId}) as account`;
  if (!account) {
    const created = await stripe().accounts.create(connectAccountParams(vendor), {
      idempotencyKey: `connect-account:${vendorId}`,
    });
    await sql`select private.set_vendor_stripe_account(${vendorId}, ${created.id})`;
    account = created.id;
  }

  let bank;
  try {
    bank = await stripe().accounts.createExternalAccount(account, {
      external_account: body.bank_token,
      default_for_currency: true,
    });
  } catch (e) {
    const code = (e as { code?: string }).code;
    if (code === "token_already_used" || code === "resource_missing" || code === "invalid_request_error") {
      throw new HttpError(400, "INVALID_INPUT", "Please check the bank details and try again.");
    }
    throw e;
  }
  if (bank.object !== "bank_account") throw new HttpError(400, "INVALID_INPUT", "Please add a bank account.");

  const [{ result }] = await sql`
    select private.vendor_bank_details(${account}, ${bank.bank_name ?? null}, ${bank.last4},
                                       ${bank.account_holder_name ?? null}) as result`;
  await sql`select private.vendor_bank_changed(${account})`; // C3 pause, owner/finance/staff told
  const [{ until }] = await sql`select private.payouts_paused_until(${vendorId}) as until`;

  return json({
    bank_name: bank.bank_name ?? null,
    last4: bank.last4,
    name_matches: result?.name_matches ?? false,
    payouts_paused_until: until,
  });
}));
