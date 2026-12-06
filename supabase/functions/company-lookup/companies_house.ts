// Companies House public data API (UK). https://developer.company-information.service.gov.uk/

/** "123456" -> "00123456", "sc12345" -> "SC012345"; null if it can't be a company number. */
export function normaliseCompanyNumber(raw: string): string | null {
  const s = raw.toUpperCase().replace(/\s+/g, "");
  const m = /^([A-Z]{2})?(\d{1,8})$/.exec(s);
  if (!m) return null;
  const prefix = m[1] ?? "";
  const digits = m[2].padStart(8 - prefix.length, "0");
  const out = prefix + digits;
  return out.length === 8 ? out : null;
}

export type Company = {
  name: string;
  status: string;
  type: string;
  incorporated_on: string | null;
  town: string | null;
  postcode: string | null;
  sic_codes: string[];
  officers: { name: string; role: string }[];
};

type Fetch = typeof fetch;

export async function lookupCompany(
  number: string,
  apiKey: string,
  f: Fetch = fetch,
): Promise<Company | null> {
  const base = "https://api.company-information.service.gov.uk";
  const headers = { Authorization: `Basic ${btoa(`${apiKey}:`)}` };
  const res = await f(`${base}/company/${number}`, { headers });
  if (res.status === 404) return null;
  if (!res.ok) throw new Error(`companies house ${res.status}`);
  const c = await res.json();
  let officers: { name: string; role: string }[] = [];
  const o = await f(`${base}/company/${number}/officers?items_per_page=50`, { headers });
  if (o.ok) {
    const body = await o.json();
    officers = (body.items ?? [])
      .filter((i: { resigned_on?: string }) => !i.resigned_on)
      .map((i: { name: string; officer_role: string }) => ({
        name: String(i.name),
        role: String(i.officer_role),
      }));
  }
  return {
    name: String(c.company_name ?? ""),
    status: String(c.company_status ?? ""),
    type: String(c.type ?? ""),
    incorporated_on: c.date_of_creation ?? null,
    town: c.registered_office_address?.locality ?? null,
    postcode: c.registered_office_address?.postal_code ?? null,
    sic_codes: Array.isArray(c.sic_codes) ? c.sic_codes.map(String) : [],
    officers,
  };
}
