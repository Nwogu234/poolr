// Setting a vendor's payout bank on an Express Connect account
// (controller.requirement_collection "stripe"). Stripe lets the platform set
// external_account only through accounts.create/update and only until the
// first Account Link exists; the external-accounts API is for
// requirement_collection "application" accounts, so it is never used here.
import { HttpError } from "./http.ts";

type AccountsApi = {
  update(id: string, params: { external_account: string }): Promise<unknown>;
};

/** Attaches the Stripe.js bank token as the account's default bank, or refuses once onboarding has started. */
export async function attachBank(
  accounts: AccountsApi,
  account: string,
  token: string,
  linkMade: boolean,
): Promise<void> {
  if (linkMade) {
    throw new HttpError(
      409,
      "BANK_IN_STRIPE",
      "Change your bank account in your Stripe payouts page, then come back to confirm it.",
    );
  }
  try {
    await accounts.update(account, { external_account: token });
  } catch (e) {
    const code = (e as { code?: string }).code;
    if (code === "token_already_used" || code === "resource_missing" || code === "invalid_request_error") {
      throw new HttpError(400, "INVALID_INPUT", "Please check the bank details and try again.");
    }
    throw e;
  }
}
