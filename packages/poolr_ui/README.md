# poolr_ui

Poolr's design system, taken from the locked UI canvas.

- `PoolrColors`, `PoolrType`, `PoolrSpace`, `PoolrRadius`: tokens. Only colours on the
  boards are allowed.
- `PoolrTheme.light()`: Material theme so stock widgets match.
- Widgets: `PoolrButton`, `PoolrIconButton`, `PoolrLink`, `PoolrChip`, `ChipRow`,
  `GradeBadge`, `StatusPill`, `ProTag`, `InitialsAvatar`, `VendorLogo`, `PoolrCard`,
  `TermRow`, `PointLine`, `NoticeBox`, `PoolrSearchField`, `PoolrTextField`, `PoolrSwitch`,
  `GroupLabel`, `SettingsGroup`, `SettingsItem`, `PoolrTabBar`, `ScreenHeader`,
  `BottomActionBar`, `SeatDots`, `PoolProgressBar`, `HeroSeatBar`, `TierPrices`,
  `PoolrWordmark`, `PoolrAppIcon`.
- `package:poolr_ui/testing.dart`: `loadPoolrFonts()` and `precacheImages()` for golden tests.

Fonts: Bricolage Grotesque and DM Sans, bundled under the SIL Open Font License
(`assets/fonts/OFL.txt`), so the apps never fetch fonts at runtime.
