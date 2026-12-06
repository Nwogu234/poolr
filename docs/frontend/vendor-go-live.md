# Vendor portal: go-live and hosting notes

What has to be set before the vendor portal (`apps/vendor`, Flutter Web) talks to the real backend. Without these it runs on sample data, signed in as a sample vendor, which is what every test and golden uses. The member app has its own checklist: [go-live.md](go-live.md).

## 1. Build settings (`--dart-define`)

| Define | Needed for | Example | Notes |
| --- | --- | --- | --- |
| `SUPABASE_URL` | backend | `https://<ref>.supabase.co` | Must be `https://`. |
| `SUPABASE_PUBLISHABLE_KEY` | backend | `sb_publishable_...` | The publishable (anon) key only. The portal refuses a secret or service key at start-up. **This is the switch:** with `SUPABASE_URL` and this key set the portal runs on Supabase; without them it runs on sample data. |
| `STRIPE_PUBLISHABLE_KEY` | the bank step (V0): Stripe.js bank tokens | `pk_live_...` | **`pk_` keys only.** Never an `sk_` (secret) or `rk_` (restricted) key: the portal refuses to start with anything that isn't `pk_` (it shows "This build isn't set up"). **If a secret key ever went into a web build, it is public: roll it in the Stripe dashboard at once.** Refusing to use it does not un-leak it. On a real backend with no key, the bank step refuses with "Bank details can't be saved right now. Please contact Poolr." and sends nothing. |
| `ALLOW_SAMPLE_DATA` | demo builds only | `true` | Lets a release build without Supabase settings run on sample data. **Never use it for production.** Without it, such a build shows "This build isn't set up. Poolr needs to set its server address before it can run." |

The portal does not read `APP_URL`. (The backend uses its own `APP_URL` secret for the Stripe onboarding return address.)

Example release build:

```sh
flutter build web --release --no-web-resources-cdn \
  --dart-define=SUPABASE_URL=https://<ref>.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_... \
  --dart-define=STRIPE_PUBLISHABLE_KEY=pk_live_...
```

Keep the values in CI secrets, never in the repo. Publish `build/web`.

## 2. Web hosting headers

`--no-web-resources-cdn` serves CanvasKit from our own host, so the policy can stay on `'self'`. Replace `<ref>` with the Supabase project ref.

| Header | Value |
| --- | --- |
| `Content-Security-Policy` | `default-src 'self'`; `script-src 'self' 'wasm-unsafe-eval' https://js.stripe.com https://*.js.stripe.com`; `style-src 'self' 'unsafe-inline'`; `img-src 'self' data: blob: https://<ref>.supabase.co https://*.stripe.com`; `connect-src 'self' https://<ref>.supabase.co wss://<ref>.supabase.co https://api.stripe.com`; `frame-src https://js.stripe.com https://*.js.stripe.com https://hooks.stripe.com`; `worker-src 'self' blob:`; `object-src 'none'`; `base-uri 'self'`; `form-action 'self'`; `frame-ancestors 'none'` |
| `X-Frame-Options` | `DENY` |
| `Referrer-Policy` | `strict-origin-when-cross-origin` |
| `X-Content-Type-Options` | `nosniff` |
| `Strict-Transport-Security` | `max-age=63072000; includeSubDomains` |

- `frame-ancestors 'none'` and `X-Frame-Options: DENY` stop the portal being framed (clickjacking).
- `script-src` and `frame-src` include `https://js.stripe.com` and `https://*.js.stripe.com` for Stripe.js (Stripe's own CSP list, docs.stripe.com/security/guide); `frame-src` also needs `https://hooks.stripe.com`.
- Do **not** turn on cross-origin isolation headers (`Cross-Origin-Opener-Policy` / `Cross-Origin-Embedder-Policy`) for this portal: Stripe.js does not support cross-origin isolated sites.
- `connect-src` includes the Supabase URL, `wss://` on the same host for realtime, and `https://api.stripe.com` for bank tokens.

After deploying, open the portal with the browser console open: no CSP errors should show. Check the headers with `curl -I <portal address>`.

## 3. Security notes

- **The router guard is for the user experience only.** It keeps people away from pages they can't use, but anyone can call the API directly. Row Level Security (RLS) and the edge functions' own checks are the real gate.
- **Confirmation of Payee is done by Poolr staff during vetting.** The bank step does not confirm the account while the vendor types; it says the account will be confirmed before the first payout.
- **Bank details:** the sort code and name go only to Stripe.js in the browser, which returns a `btok_` token. Only the token and the account number (for Poolr's own Confirmation of Payee check) go to `vendor-bank-account`. The portal never logs or stores bank numbers.

## 4. Order of the bank step and Stripe onboarding

The bank step (V0, `vendor-bank-account`) must run **before** `stripe-connect-onboarding` is first called. Once onboarding has started, Stripe holds the bank account and the backend refuses `vendor-bank-account` with `409 BANK_IN_STRIPE`. V0 then shows: "Change your bank account in your Stripe payouts page, then come back to confirm it."
