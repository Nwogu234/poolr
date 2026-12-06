# Admin portal: go-live and hosting notes

These are the settings the admin portal (`apps/admin`, Flutter Web, Poolr staff only) needs before it talks to the real backend. Without them it runs on sample data with a fake sign-in, which is what every test and golden uses. A sample-data build is **never published**.

## 1. Build settings (`--dart-define`)

| Define | Example | Notes |
| --- | --- | --- |
| `SUPABASE_URL` | `https://<ref>.supabase.co` | Must start with `https://`. |
| `SUPABASE_PUBLISHABLE_KEY` | `sb_publishable_...` | Publishable (anon) key only. The portal refuses a secret or service key at start-up. **This is the switch:** when both values are set, the portal runs on Supabase, and the fake API and fake sign-in throw if anything reaches for them. |
| `POOLR_SAMPLE_DATA` | `true` | For local demos only. It lets a release build with no Supabase settings run on sample data. Without it, that build refuses to start and shows "This build of Poolr admin has no server set up." **Never published.** |

The admin portal takes no Stripe key and loads no Stripe script.

Example release build:

```sh
flutter build web --release --no-web-resources-cdn \
  --dart-define=SUPABASE_URL=https://<ref>.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
```

Keep the values in CI secrets, never in the repo. Publish `build/web` to its own subdomain, for example `admin.<domain>`.

## 2. Web hosting headers

`--no-web-resources-cdn` serves CanvasKit from our own host, so every source can stay on `'self'`. The policy names no third-party hosts. Replace `<ref>` with the Supabase project ref.

| Header | Value |
| --- | --- |
| `Content-Security-Policy` | `default-src 'self'`; `script-src 'self' 'wasm-unsafe-eval'`; `style-src 'self' 'unsafe-inline'`; `img-src 'self' data: blob:`; `font-src 'self'`; `connect-src 'self' https://<ref>.supabase.co wss://<ref>.supabase.co`; `worker-src 'self' blob:`; `object-src 'none'`; `base-uri 'self'`; `form-action 'self'`; `frame-ancestors 'none'` |
| `X-Frame-Options` | `DENY` |
| `Referrer-Policy` | `strict-origin-when-cross-origin` |
| `X-Content-Type-Options` | `nosniff` |
| `Strict-Transport-Security` | `max-age=63072000; includeSubDomains` |
| `Cache-Control` on `index.html` | `no-store`, so staff always get the current build. Hashed assets can be cached. |

After deploying, open the portal with the browser console open and check that no CSP errors appear. Check the headers with `curl -I <admin address>`.

**Don't link to the admin address** from the public site, the apps, emails or the vendor portal.

## 3. Staff accounts (before launch)

- Create **two admins**, each with a password, at least a day before the tools are needed. A second admin is required for refunds over the limit and for staff role changes. A staff password change pauses that person's staff sign-in for 24 hours (`staff.password_change_wait_hours`).
- In the Supabase dashboard, turn on leaked-password protection and set the minimum password length to 12.
- Staff sign in with a password, then an email code. There is no authenticator app.

## 4. How sign-in works (for reviewers)

1. `signInWithPassword`, then `rpc staff_password_ok()`, which returns a one-time token. Then an email code is sent.
2. `verifyOtp`, then `rpc staff_session_start(p_token)`. Role and name are read from `staff` after that call.
3. Every "Confirm it's you" code runs `staff_session_start(token)` again.

- The token is kept only in memory.
- The Supabase session is also kept in memory: the admin build passes `EmptyLocalStorage`, so the browser keeps no session or refresh token. The SDK's PKCE store may still write a code verifier when an email code is requested. It is useless without the emailed link.
- Reloading the page signs staff out.
- A staff session lasts 12 hours from the password step.

## 5. Security notes

- **The router guard only shapes what staff see.** Row Level Security and the RPCs' role checks are the real gate, and the server's `NOT_ALLOWED` is final.
- Bank details and vendor test logins appear only after a fresh email code. They live only in the widget on screen: never in a provider, URL, log or the clipboard.
- The portal reads only the tables and columns listed in `SupabaseAdminApi.tableColumns`.
