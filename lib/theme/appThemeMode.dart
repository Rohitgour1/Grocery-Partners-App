import 'dart:ui';

import 'package:project/helper/utils/labelKeys.dart';

/// The seller's theme choice: follow the device, or force light or dark.
///
/// Single source of truth for mode handling — the persisted string, the
/// translated label and the dark-or-not decision all live on the enum, so the
/// three cannot drift the way `appThemeName` and `isDarkTheme` did while they
/// were written from five different places.
///
/// [system] is kept, unlike the customer app which has only light and dark.
/// The seller app has always stored "System default" as its first-launch value
/// and follows `onPlatformBrightnessChanged` while on it; dropping it would
/// silently pin every existing install to whatever it happened to be showing.
enum AppThemeMode {
  system("System default", themeDisplayNamesSystemDefaultLabel),
  light("Light", themeDisplayNamesLightLabel),
  dark("Dark", themeDisplayNamesDarkLabel);

  /// Value written to SharedPreferences (`SessionManager.appThemeName`).
  /// These are exactly the strings `Constant.themeList` has always held, so an
  /// update keeps the seller's existing selection rather than resetting it.
  final String storageValue;

  /// Translation key for the settings label.
  final String labelKey;

  const AppThemeMode(this.storageValue, this.labelKey);

  /// Parse a persisted value. Unknown or empty falls back to [system], which is
  /// what a fresh install has always started on.
  static AppThemeMode fromStorage(String raw) =>
      values.firstWhere((mode) => mode.storageValue == raw, orElse: () => system);

  /// Whether this mode renders dark, given what the device currently reports.
  ///
  /// [platformBrightness] only matters for [system]; the other two ignore it.
  bool isDarkFor(Brightness platformBrightness) => switch (this) {
        AppThemeMode.dark => true,
        AppThemeMode.light => false,
        AppThemeMode.system => platformBrightness == Brightness.dark,
      };
}
