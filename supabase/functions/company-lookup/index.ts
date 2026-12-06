// Look up a company for sign-up (business or vendor) and vetting. UK uses
// Companies House; other countries answer { supported: false } for now.
// Members get the public company details, never the list of directors.
import { db } from "../_shared/db.ts";
import { env, handler, HttpError, json } from "../_shared/http.ts";
import { requireUser } from "../_shared/auth.ts";
import { lookupCompany, normaliseCompanyNumber } from "./companies_house.ts";

Deno.serve(handler(async (req) => {
  const user = await requireUser(req);
  const body = await req.json().catch(() => ({}));
  const country = String(body.country_code ?? "GB").toUpperCase();
  if (country !== "GB") return json({ supported: false });
  const number = normaliseCompanyNumber(String(body.company_number ?? ""));
  if (!number) throw new HttpError(400, "INVALID_INPUT", "That doesn't look like a company number.");

  const sql = db();
  const [{ ok }] = await sql`select private.rate_limit(${"company_lookup:" + user.id},
    private.rule_int('company.lookups_per_hour')::int, interval '1 hour') as ok`;
  if (!ok) throw new HttpError(429, "RATE_LIMITED");

  const [{ cached }] = await sql`select private.cached_company(${country}, ${number}) as cached`;
  let found: boolean;
  let data: Record<string, unknown>;
  if (cached) {
    ({ found, data } = cached);
  } else {
    const company = await lookupCompany(number, env("COMPANIES_HOUSE_API_KEY"));
    found = company !== null;
    data = company ?? {};
    await sql`select private.save_company(${country}, ${number}, ${found}, ${sql.json(data as never)})`;
  }
  if (!found) return json({ supported: true, found: false, company_number: number });
  const { officers: _officers, ...publicData } = data;
  return json({
    supported: true,
    found: true,
    company_number: number,
    active: data.status === "active",
    ...publicData,
  });
}));
