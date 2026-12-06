import 'package:material_ui/material_ui.dart';

import 'tokens/colors.dart';
import 'tokens/spacing.dart';
import 'tokens/typography.dart';

/// Builds the Material theme for every Poolr app, so stock widgets
/// (dialogs, text fields, switches, snack bars) match the boards.
abstract final class PoolrTheme {
  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: PoolrColors.blue,
      onPrimary: PoolrColors.white,
      primaryContainer: PoolrColors.lightBlue,
      onPrimaryContainer: PoolrColors.blue,
      secondary: PoolrColors.navy,
      onSecondary: PoolrColors.white,
      error: PoolrColors.red,
      onError: PoolrColors.white,
      surface: PoolrColors.white,
      onSurface: PoolrColors.navy,
      onSurfaceVariant: PoolrColors.slate,
      outline: PoolrColors.field,
      outlineVariant: PoolrColors.line,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: PoolrColors.mist,
      fontFamily: PoolrType.body,
      package: 'poolr_ui',
      splashFactory: InkRipple.splashFactory,
    );

    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(PoolrRadius.md),
      borderSide: const BorderSide(color: PoolrColors.field),
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: PoolrColors.navy,
        displayColor: PoolrColors.navy,
        fontFamily: PoolrType.body,
        package: 'poolr_ui',
      ),
      dividerTheme: const DividerThemeData(color: PoolrColors.divider, thickness: 1, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: PoolrColors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: PoolrType.bodyMd.copyWith(color: PoolrColors.slate),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(borderSide: const BorderSide(color: PoolrColors.blue, width: 1.5)),
        errorBorder: border.copyWith(borderSide: const BorderSide(color: PoolrColors.red)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(PoolrColors.white),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? PoolrColors.blue : PoolrColors.toggleOff,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: PoolrColors.navy,
        contentTextStyle: PoolrType.bodySm.copyWith(color: PoolrColors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PoolrRadius.md)),
      ),
      focusColor: PoolrColors.lightBlue,
      highlightColor: PoolrColors.lightBlue.withValues(alpha: 0.5),
    );
  }
}
