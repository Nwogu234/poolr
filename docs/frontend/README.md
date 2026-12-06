# Front end

Owner: the UI/UX agent. Covers `apps/` and `packages/`.

Sources of truth:
- Locked design canvas (64 boards with navigation maps): https://claude.ai/artifact/2JNHDYSMVJA1FSyf6Ydxmv
- Product specification: https://claude.ai/artifact/Nk1jxQmHt1eDYBUb3sczkE
- Data model and API contract: [docs/contract](../contract/)

The build follows the boards screen by screen. Nothing is added that is not on a
board or decided in the spec. Anything a screen needs that is not designed goes in
[design-questions.md](design-questions.md) for approval first.

## Layout

| Path | What |
| --- | --- |
| `packages/poolr_ui` | Design system: colour, type and spacing tokens, the Material theme, shared widgets, bundled fonts and brand images. No business logic. |
| `packages/poolr_core` | Pure Dart: domain models named after the contract, repository interfaces, mock repositories serving the board sample data. Supabase implementations come later. |
| `apps/member` | Member app: iOS, Android, and Flutter Web for the invite link (`/p/:slug`) and web sign-up. |
| `apps/vendor` | Vendor portal: Flutter Web, installable to a phone home screen. |
| `apps/admin` | Admin portal: Flutter Web, staff only. |

The root `pubspec.yaml` is a Dart pub workspace, so one `flutter pub get` at the root
resolves everything and there is a single `pubspec.lock`.

## Practices

- **State:** Riverpod. Screens read providers; providers call repository interfaces; the
  app picks the mock or Supabase implementation in one place.
- **Data:** read through the views the contract lists, write only through RPCs or edge
  functions. Never insert into tables. Money is `*_minor` plus `currency`, formatted with
  `MoneyFormat` for the business's country.
- **Errors:** switch on the contract's error codes (e.g. `POOL_FULL`), not on text.
- **Secrets:** the apps only ever hold the Supabase publishable key and the Stripe
  publishable key, passed in with `--dart-define`. Nothing else.
- **Accessibility:** every tap target is at least 44x44, every icon button has a label,
  text contrast meets WCAG AA (checked in widget tests with `textContrastGuideline`),
  and text scales with the system setting.
- **Tests:** widget tests for behaviour, golden tests for key screens. Goldens are
  rendered with the real fonts (`loadPoolrFonts` in the dev-only `packages/poolr_test`).
  Regenerate with `flutter test --update-goldens` and review the image diff in the PR.

## Running

```sh
flutter pub get
cd packages/poolr_core && dart test
cd packages/poolr_ui && flutter test
```
