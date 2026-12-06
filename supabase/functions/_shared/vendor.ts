// Vendor-side checks shared by the Connect functions.
import { db } from "./db.ts";
import { HttpError } from "./http.ts";

export type VendorRow = {
  id: string;
  business_name: string;
  country_code: string;
  company_number: string;
  website: string | null;
  status: string;
  role: string;
};

/** The vendor, if the caller is its owner; otherwise 403. */
export async function requireVendorOwner(userId: string, vendorId: string): Promise<VendorRow> {
  const [row] = await db()<VendorRow[]>`
    select v.id, v.business_name, v.country_code, v.company_number, v.website, v.status, m.role
      from public.vendor_members m join public.vendors v on v.id = m.vendor_id
     where m.vendor_id = ${vendorId} and m.user_id = ${userId}`;
  if (!row || row.role !== "owner") throw new HttpError(403, "NOT_ALLOWED");
  if (["declined", "suspended", "left"].includes(row.status)) throw new HttpError(409, "WRONG_STATE");
  return row;
}

/** Creates the vendor's Stripe Connect account once (Poolr collects payments and pays out). */
export function connectAccountParams(v: VendorRow) {
  return {
    country: v.country_code,
    business_type: "company" as const,
    company: { name: v.business_name, registration_number: v.company_number },
    business_profile: v.website ? { url: v.website } : undefined,
    capabilities: { transfers: { requested: true } },
    // Manual payouts: money reaches the bank only when payout-runner sends it,
    // after the bank check (Confirmation of Payee) matched (Gilfoyle).
    settings: { payouts: { schedule: { interval: "manual" as const } } },
    controller: {
      fees: { payer: "application" as const },
      losses: { payments: "application" as const },
      requirement_collection: "stripe" as const,
      stripe_dashboard: { type: "express" as const },
    },
    metadata: { vendor_id: v.id },
  };
}

export type DefaultBank = {
  id: string | null;
  routing_number: string | null;
  fingerprint: string | null;
  bank_name: string | null;
  last4: string;
  account_holder_name: string | null;
};

type BankLike = {
  id?: string;
  object: string;
  default_for_currency?: boolean | null;
  fingerprint?: string | null;
  bank_name?: string | null;
  last4: string;
  account_holder_name?: string | null;
  routing_number?: string | null;
};

/** The default payout bank among a Connect account's external accounts, or null. */
export function pickDefaultBank(items: BankLike[]): DefaultBank | null {
  const bank = items.find((x) => x.object === "bank_account" && x.default_for_currency) ?? null;
  if (!bank) return null;
  return {
    id: bank.id ?? null,
    routing_number: bank.routing_number ?? null,
    // Stripe's fingerprint can be null; then the external account id stands in,
    // so a change is always recorded (re-adding the same bank counts too: safe side).
    fingerprint: bank.fingerprint ?? (bank.id ? `id:${bank.id}` : null),
    bank_name: bank.bank_name ?? null,
    last4: bank.last4,
    account_holder_name: bank.account_holder_name ?? null,
  };
}

type ExternalAccounts = {
  listExternalAccounts(
    account: string,
    params: { object: "bank_account"; limit: number },
  ): Promise<{ data: unknown[] }>;
};

/** Fetches the account's current default bank from Stripe (never trust an event's object). */
export async function currentDefaultBank(
  accounts: ExternalAccounts,
  account: string,
): Promise<DefaultBank | null> {
  const list = await accounts.listExternalAccounts(account, { object: "bank_account", limit: 20 });
  return pickDefaultBank(list.data as BankLike[]);
}
