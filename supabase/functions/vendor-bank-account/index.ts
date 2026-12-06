// Vendor business bank account (V0 step 2 and Settings).
// Body: { vendor_id, bank_token?, account_number }. Owner only, recent sign-in.
// Express accounts: Poolr sets the bank (Stripe.js token, raw fields never
// reach us) only before Stripe onboarding starts. After that the vendor changes
// the bank inside Stripe and calls this with account_number only, to confirm it
// for the bank check. account_number (UK, 8 digits) is kept only after a fresh
// Stripe token made from it has the same fingerprint as the account's default
// bank, stored only in Vault, and never logged or echoed.
// Returns { bank_name, last4, name_matches, payouts_paused_until, bank_check }.
import { db } from "../_shared/db.ts";
import { requireRecentAuth, requireUser } from "../_shared/auth.ts";
import { handler, HttpError, json, requireUuid } from "../_shared/http.ts";
import { stripe } from "../_shared/stripe.ts";
import { attachBank } from "../_shared/bank.ts";
import {
  connectAccountParams,
  currentDefaultBank,
  type DefaultBank,
  requireVendorOwner,
} from "../_shared/vendor.ts";

const TOKEN = /^btok_[A-Za-z0-9]{8,64}$/;
const UK_ACCOUNT = /^[0-9]{8}$/;

Deno.serve(handler(async (req) => {
  const user = await requireUser(req);
  requireRecentAuth(req);
  const body = await req.json().catch(() => ({}));
  const vendorId = requireUuid(body.vendor_id, "vendor_id");
  const bankToken = body.bank_token ?? null;
  if (bankToken !== null && (typeof bankToken !== "string" || !TOKEN.test(bankToken))) {
    throw new HttpError(400, "INVALID_INPUT", "bank_token must be a Stripe bank account token");
  }
  const accountNumber = typeof body.account_number === "string"
    ? body.account_number.replace(/[\s-]/g, "")
    : null;
  if (accountNumber !== null && !UK_ACCOUNT.test(accountNumber)) {
    throw new HttpError(400, "INVALID_INPUT", "Please enter the 8-digit account number.");
  }
  const vendor = await requireVendorOwner(user.id, vendorId);
  if (bankToken === null && accountNumber === null) {
    throw new HttpError(400, "INVALID_INPUT", "Please enter the bank details.");
  }
  if (vendor.country_code === "GB" && accountNumber === null) {
    throw new HttpError(400, "INVALID_INPUT", "Please enter the 8-digit account number for the bank check.");
  }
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
    [{ account }] = await sql`select private.vendor_stripe_account(${vendorId}) as account`;
  }

  if (bankToken !== null) {
    const [{ made }] = await sql`select private.connect_link_made(${vendorId}) as made`;
    await attachBank(stripe().accounts, account, bankToken, made);
  }

  // Record whatever Stripe now holds as the default bank (C3 pause if it changed).
  const current = await currentDefaultBank(stripe().accounts, account);
  const [{ result }] = current
    ? await sql`select private.vendor_bank_seen(${account}, ${current.fingerprint}, ${current.bank_name},
                                                ${current.last4}, ${current.account_holder_name}) as result`
    : [{ result: null }];
  if (!current) throw new HttpError(409, "NO_BANK_YET", "Add your bank account first.");

  // Bank check: prove the number is this exact account (a shared sort code
  // makes sort code + last 4 a weak match), then keep it in Vault only.
  if (accountNumber && current?.fingerprint && current.routing_number) {
    if (!(await sameAccount(current, accountNumber, vendor.country_code, account))) {
      throw new HttpError(
        400,
        "INVALID_INPUT",
        "The account number doesn't match the bank details. Please check and try again.",
      );
    }
    await sql`select private.store_bank_check_number(${vendorId}, ${current.fingerprint},
                                                     ${
      current.routing_number.replace(/\D/g, "")
    }, ${accountNumber}, ${user.id})`;
  }
  const [{ until }] = await sql`select private.payouts_paused_until(${vendorId}) as until`;
  const [{ check }] = await sql`select private.bank_check_state(${vendorId}) as check`;

  return json({
    bank_name: current.bank_name,
    last4: current.last4,
    name_matches: result?.name_matches ?? false,
    payouts_paused_until: until,
    bank_check: check?.status ?? "needed",
  });
}));

/** True when a token made from the number has the default bank's fingerprint.
 * Only when Stripe gave the bank no fingerprint (our "id:" stand-in) do sort
 * code + last 4 decide. The number never appears in an error or log. */
async function sameAccount(
  bank: DefaultBank,
  accountNumber: string,
  country: string,
  account: string,
): Promise<boolean> {
  if (!accountNumber.endsWith(bank.last4)) return false;
  if (bank.fingerprint?.startsWith("id:")) return true;
  const params = {
    bank_account: {
      country,
      currency: country === "GB" ? "gbp" : "usd",
      routing_number: bank.routing_number ?? "",
      account_number: accountNumber,
    },
  };
  // Either scope proves the same number: try the account's, then the platform's.
  for (const opts of [{ stripeAccount: account }, undefined]) {
    try {
      const token = await stripe().tokens.create(params, opts);
      const fp = token.bank_account?.fingerprint ?? null;
      if (fp !== null && fp === bank.fingerprint) return true;
    } catch {
      // try the other scope
    }
  }
  return false;
}
