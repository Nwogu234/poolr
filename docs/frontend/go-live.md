# Member app: go-live checklist

What has to be set, replaced or switched on before the member app (iOS, Android) and the member web pages (invite links, web sign-up) talk to the real backend. Without these the app runs on sample data, which is what every test and golden uses.

The vendor portal has its own notes: [vendor-go-live.md](vendor-go-live.md).

## 1. Build settings (`--dart-define`)

| Define | Needed for | Example | Notes |
| --- | --- | --- | --- |
| `SUPABASE_URL` | backend | `https://<ref>.supabase.co` | Must be `https://`. |
| `SUPABASE_PUBLISHABLE_KEY` | backend | `sb_publishable_...` | The publishable (anon) key only. The app refuses a secret or service key at start-up. **This is the switch:** when it is empty the app uses the mock repositories and sample data. |
| `APP_URL` | share links, vendor apply link | `https://poolr.co.uk` | Default `https://poolr.co.uk`. |
| `STRIPE_PUBLISHABLE_KEY` | add card (Stripe element / payment sheet) | `pk_live_...` | Publishable key only; the secret key lives in the backend's secrets. |
| `STRIPE_MERCHANT_ID` | Apple Pay | `merchant.co.uk.poolr` | Optional; Apple Pay is offered only when set. |
| `STRIPE_LIVE` | Google Pay | `true` | Leave out for test mode. |
| `ALLOW_SAMPLE_DATA` | demo builds only | `true` | Lets a release build without `SUPABASE_PUBLISHABLE_KEY` run on sample data (any six digits sign in). **Never use it for a build published to the App Store, Google Play or the live website.** Without it, such a build shows "This build isn't set up". |

Example release build:

```sh
flutter build appbundle --release \
  --dart-define=SUPABASE_URL=https://<ref>.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_... \
  --dart-define=APP_URL=https://poolr.co.uk \
  --dart-define=STRIPE_PUBLISHABLE_KEY=pk_live_... \
  --dart-define=STRIPE_LIVE=true \
  -PAPP_HOST=poolr.co.uk
```

Use the same defines for `flutter build ipa` and `flutter build web` (web: add `--no-web-resources-cdn`, see section 3).

Sessions: on iOS and Android the Supabase session is kept in the keychain / keystore (`flutter_secure_storage`), and Android backups and device transfer are switched off (`allowBackup="false"`, `data_extraction_rules.xml`). The web keeps the SDK's default browser storage.

Note: `features/account/privacy_providers.dart` has its own `SUPABASE_URL` default (used only to check data-download links). Passing `SUPABASE_URL` sets both.

## 2. Supabase

1. Project URL and publishable key: Supabase dashboard > Project Settings > API. Put them in the build defines above (CI secrets, never in the repo).
2. Auth > Providers > Email: email OTP on, 6-digit code, "Confirm email" on. Set the email template to show the code (`{{ .Token }}`), not a magic link.
3. Auth > URL configuration: site URL `https://poolr.co.uk`.
4. Deploy the migrations and edge functions (Backend's runbook). Edge-function secrets the member app relies on: Companies House key (`company-lookup`), Stripe, Resend, `APP_URL`, `FCM_SERVICE_ACCOUNT` (push).
5. Gaps to close with Backend before launch: `companies-house-lookup` (search by name on O4) is in the contract but not yet in `supabase/functions`; the values of `p_size_band` are not in the contract (the app sends `1`, `2-9`, `10-49`, `50+`).

## 3. Web hosting (member web build)

Build: `flutter build web --release --no-web-resources-cdn <defines>` and publish `build/web`.

- `--no-web-resources-cdn` serves CanvasKit from our own host, so the Content-Security-Policy can stay on `'self'`.
- The app uses real paths (`/p/<slug>`, not `#/p/<slug>`), so every path must serve `index.html`. `web/_redirects` does this on Netlify / Cloudflare Pages; on other hosts add a single-page-app fallback that does not override real files (so `/.well-known/*` still serves the files).
- `web/_headers` (Netlify / Cloudflare Pages format) sets the headers below. **Replace `SUPABASE_PROJECT_REF`** with the project's ref first. Other hosts (Vercel, Firebase Hosting, S3/CloudFront, nginx): copy the same values into that host's config.

| Header | Value |
| --- | --- |
| `Content-Security-Policy` | `default-src 'self'`; `script-src 'self' 'wasm-unsafe-eval' https://js.stripe.com`; `style-src 'self' 'unsafe-inline'`; `img-src 'self' data: blob: https://<ref>.supabase.co https://*.stripe.com`; `font-src 'self' https://fonts.gstatic.com`; `connect-src 'self' https://<ref>.supabase.co wss://<ref>.supabase.co https://api.stripe.com https://fonts.gstatic.com`; `frame-src https://js.stripe.com https://hooks.stripe.com`; `worker-src 'self' blob:`; `object-src 'none'`; `base-uri 'self'`; `form-action 'self'`; `frame-ancestors 'none'` |
| `X-Frame-Options` | `DENY` |
| `Referrer-Policy` | `strict-origin-when-cross-origin` |
| `X-Content-Type-Options` | `nosniff` |
| `Strict-Transport-Security` | `max-age=63072000; includeSubDomains` |

After deploying, open `https://poolr.co.uk/p/<a real slug>` with the browser console open: no CSP errors should show. Check the headers with `curl -I https://poolr.co.uk/`.

## 4. Invite links open the app (App Links / Universal Links)

Invite links look like `https://poolr.co.uk/p/<slug>`. The router accepts only slugs of 4 to 64 letters, digits or hyphens; anything else, or a slug the backend doesn't know (`NOT_FOUND`), shows "This pool link doesn't work any more."

The template files are in `apps/member/web/.well-known/` and are published with the web build at `https://poolr.co.uk/.well-known/`. Both contain placeholders that **must** be replaced. `flutter build web` copies everything in `web/`, `.well-known/` included; make sure the host or deploy step doesn't drop dot-folders.

### Android (App Links)

1. Play Console > your app > Test and release > App integrity > App signing: copy the **SHA-256 certificate fingerprint of the app signing key** (not the upload key).
2. In `web/.well-known/assetlinks.json`, replace `PLACEHOLDER_REPLACE_WITH_PLAY_APP_SIGNING_SHA256_...` with it (format `AB:CD:...`). Add the upload / debug key's fingerprint as a second entry only if you want those builds to open links too.
3. Package name is `co.poolr.poolr_member` (change both the file and `android/app/build.gradle.kts` if it changes).
4. Host: the manifest's intent-filter uses the Gradle property `APP_HOST` (default `poolr.co.uk`); pass `-PAPP_HOST=...` for another host.
5. Serve the file as `application/json` over https with no redirects. Check: `https://digitalassetlinks.googleapis.com/v1/statements:list?source.web.site=https://poolr.co.uk&relation=delegate_permission/common.handle_all_urls`, and on a device `adb shell pm get-app-links co.poolr.poolr_member` shows `verified`.

### iOS (Universal Links)

1. Apple Developer > Membership: copy the **Team ID**.
2. In `web/.well-known/apple-app-site-association` (no file extension), replace `PLACEHOLDER_TEAM_ID` with it. Bundle id is `co.poolr.poolrMember`.
3. Apple Developer > Identifiers > the app: turn on **Associated Domains**, then regenerate the provisioning profiles.
4. `ios/Runner/Runner.entitlements` lists `applinks:poolr.co.uk`; change it there if the host changes.
5. Serve the file as `application/json` over https with no redirects (the `_headers` file sets the type). Apple's CDN caches it: check `https://app-site-association.cdn-apple.com/a/v1/poolr.co.uk`.

## 5. Stripe
- **Pro price:** the Pro screen's button shows a fixed price (£9 a month, from the design). Before go-live it must match the real Pro price in Stripe, or be read from the backend.

- App: `STRIPE_PUBLISHABLE_KEY` (`pk_live_...` for production, `pk_test_...` otherwise), `STRIPE_MERCHANT_ID` for Apple Pay, `STRIPE_LIVE=true` for live Google Pay.
- Backend (not the app): secret key and webhook signing secret as edge-function secrets.
- Apple Pay: create the merchant id in Apple Developer, upload Stripe's CSR, add the Apple Pay capability to the app.
- Web: the CSP above already allows `js.stripe.com`, `api.stripe.com` and `hooks.stripe.com`.

## 6. Push notifications (FCM)

Push is not wired in the app yet. To switch it on:

1. Create a Firebase project; add the Android app (`co.poolr.poolr_member`) and the iOS app (`co.poolr.poolrMember`); put `google-services.json` in `android/app/` and `GoogleService-Info.plist` in `ios/Runner/` (both via CI secrets, not committed).
2. iOS: upload an APNs auth key to Firebase; add the Push Notifications capability and Background Modes > Remote notifications.
3. App: add `firebase_messaging`, ask permission on the "Turn on notifications" step, call `register_push_token(p_token, p_platform)` after sign-in and whenever the token changes, and override `pushTokenProvider` (in `providers.dart`) to return the current token, so sign-out calls `remove_push_token` for it.
4. Backend: set the `FCM_SERVICE_ACCOUNT` secret (service account JSON) for `notify-dispatch`.

## 7. Store submission

- **Both:** app name, icons and launch screen (still the Flutter defaults), privacy policy URL, support URL, screenshots at the required sizes, age rating, release build with the defines above.
- **Apple:** App Store Connect record for `co.poolr.poolrMember`; App Privacy answers (email, name, business details, payment info via Stripe, device id for security); export compliance (standard HTTPS only); a demo account with an inbox the reviewer can read codes from, or a review note explaining the email code; microphone and speech permission texts are in `Info.plist`.
- **Google Play:** Play Console app for `co.poolr.poolr_member`; enrol in Play App Signing (its SHA-256 goes in `assetlinks.json`); Data safety form (same data as Apple's); upload keystore kept outside the repo and the release `signingConfig` set in `android/app/build.gradle.kts` (it still signs release with the debug key); the `RECORD_AUDIO` permission declaration.
- **After the first release:** check an invite link opens the app on a real iPhone and Android phone, and the web page when the app isn't installed.
