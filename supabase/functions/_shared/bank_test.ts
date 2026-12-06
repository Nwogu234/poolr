import { assertEquals, assertRejects } from "jsr:@std/assert@1";
import { attachBank } from "./bank.ts";

function fakeAccounts() {
  const calls: unknown[] = [];
  return {
    calls,
    update(id: string, params: { external_account: string }) {
      calls.push([id, params]);
      return Promise.resolve({});
    },
    createExternalAccount() {
      throw new Error("createExternalAccount must never be called for Express accounts");
    },
  };
}

Deno.test("attachBank sets the bank through accounts.update before onboarding", async () => {
  const a = fakeAccounts();
  await attachBank(a, "acct_1", "btok_abcdefgh", false);
  assertEquals(a.calls, [["acct_1", { external_account: "btok_abcdefgh" }]]);
});

Deno.test("attachBank refuses once an Account Link exists", async () => {
  const a = fakeAccounts();
  await assertRejects(() => attachBank(a, "acct_1", "btok_abcdefgh", true));
  assertEquals(a.calls.length, 0);
});

Deno.test("no function calls the external-accounts create API", async () => {
  for await (const dir of Deno.readDir(new URL("..", import.meta.url))) {
    if (!dir.isDirectory) continue;
    for await (const f of Deno.readDir(new URL(`../${dir.name}/`, import.meta.url))) {
      if (!f.name.endsWith(".ts") || f.name.endsWith("_test.ts")) continue;
      const text = await Deno.readTextFile(new URL(`../${dir.name}/${f.name}`, import.meta.url));
      assertEquals(
        text.includes("createExternalAccount("),
        false,
        `${dir.name}/${f.name} calls createExternalAccount`,
      );
    }
  }
});

Deno.test("attachBank maps a late Stripe refusal to BANK_IN_STRIPE", async () => {
  const a = {
    update() {
      return Promise.reject(Object.assign(new Error("locked"), { type: "StripeInvalidRequestError" }));
    },
  };
  const e = await assertRejects(() => attachBank(a, "acct_1", "btok_abcdefgh", false));
  assertEquals((e as { code?: string }).code, "BANK_IN_STRIPE");
});
