import { assertEquals } from "jsr:@std/assert@1";
import { lookupCompany, normaliseCompanyNumber } from "./companies_house.ts";

Deno.test("company numbers are normalised to 8 characters", () => {
  assertEquals(normaliseCompanyNumber("123456"), "00123456");
  assertEquals(normaliseCompanyNumber(" sc12345 "), "SC012345");
  assertEquals(normaliseCompanyNumber("12345678"), "12345678");
  assertEquals(normaliseCompanyNumber("ABC123"), null);
  assertEquals(normaliseCompanyNumber("123456789"), null);
  assertEquals(normaliseCompanyNumber("x; drop"), null);
});

Deno.test("lookup maps the profile and keeps current officers only", async () => {
  const calls: string[] = [];
  const fake = ((url: string, init?: RequestInit) => {
    calls.push(url);
    assertEquals((init?.headers as Record<string, string>).Authorization, `Basic ${btoa("key:")}`);
    if (url.endsWith("/officers?items_per_page=50")) {
      return Promise.resolve(Response.json({
        items: [{ name: "OKAFOR, Aisha", officer_role: "director" }, {
          name: "OLD, Bob",
          officer_role: "director",
          resigned_on: "2020-01-01",
        }],
      }));
    }
    return Promise.resolve(Response.json({
      company_name: "BRIGHT DENTAL LTD",
      company_status: "active",
      type: "ltd",
      date_of_creation: "2019-03-01",
      registered_office_address: { locality: "Enfield", postal_code: "EN1 1AA" },
      sic_codes: ["86230"],
    }));
  }) as typeof fetch;
  const c = await lookupCompany("12345678", "key", fake);
  assertEquals(c?.name, "BRIGHT DENTAL LTD");
  assertEquals(c?.town, "Enfield");
  assertEquals(c?.officers, [{ name: "OKAFOR, Aisha", role: "director" }]);
  assertEquals(calls.length, 2);
});

Deno.test("an unknown company returns null", async () => {
  const fake = (() => Promise.resolve(new Response("", { status: 404 }))) as typeof fetch;
  assertEquals(await lookupCompany("00000000", "key", fake), null);
});
