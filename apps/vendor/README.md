# Poolr vendor portal

Flutter Web portal for vendors, built from the vendor boards V0 to V8 and the
phone boards M1 to M3 on the locked design canvas. On a computer every page sits
beside the navy sidebar; under 760 wide the same portal shows Today, Pools,
Payouts and More at the bottom and installs to the home screen (manifest in
`web/`).

## Layout

| Path | What |
| --- | --- |
| `lib/src/router.dart`, `routes.dart` | Every address. `/pools/:id` is the single-pool page on a phone (M3) and the list with that pool open on a computer (V4). |
| `lib/src/shell/` | Sidebar and phone tab bar. |
| `lib/src/common/portal_widgets.dart` | Page padding, page heading, card and money helpers shared by the pages. |
| `lib/src/features/<page>/` | One folder per board: the screen, its sample data and its providers. |
| `test/<page>_test.dart`, `test/goldens/` | Behaviour and golden tests per page, at 1440x1180 (computer boards) or 390x844 (phone boards). |

Pages run on the boards' sample data (Payflow Ltd, 7pm Saturday 5 December
2026). Wiring to Supabase follows the contract in `docs/contract/`: read through
views under RLS, write only through RPCs.

## Running

```sh
flutter pub get
cd apps/vendor && flutter test
flutter run -d chrome
```
