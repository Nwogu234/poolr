# Poolr admin portal

Flutter Web, staff only. Built from the "Admin portal" page of the locked
design canvas (boards A1 to A7).

- `lib/src/shell/` – the navy side menu every page sits in.
- `lib/src/widgets/admin_ui.dart` – cards, tables, pills and buttons shared by
  the admin pages. Page-only widgets stay with their page.
- `lib/src/features/<page>/` – one folder per board: `<page>_screen.dart`
  plus `<page>_data.dart` (models, board sample data, provider).
- Strings are English and live in the screens (staff tool, no ARB file).
- Screens run on sample data. Wiring to the admin views and RPCs in
  `docs/contract/` comes later; row level security is the real gate, the
  router guard will only be UX.

```sh
cd apps/admin
flutter test                     # screen and golden tests
flutter test --update-goldens    # after a deliberate visual change
flutter run -d chrome
```
