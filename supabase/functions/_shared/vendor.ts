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
    controller: {
      fees: { payer: "application" as const },
      losses: { payments: "application" as const },
      requirement_collection: "stripe" as const,
      stripe_dashboard: { type: "express" as const },
    },
    metadata: { vendor_id: v.id },
  };
}
