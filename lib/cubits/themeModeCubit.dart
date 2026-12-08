import 'dart:ui';

import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_bloc/flutter_bloc.dart' show Cubit;
import 'package:project/helper/utils/generalImports.dart';

/// The theme choice and the device brightness it is resolved against.
///
/// Both are held because [isDark] needs both: [AppThemeMode.system] renders
/// light or dark depending on the device, so the mode alone cannot say what is
/// on screen. (The customer app's `ThemeModeCubit` has `AppThemeMode` as its
/// whole state — it resolves `system` inside `MaterialApp` instead of tracking
/// the platform itself.)
class ThemeState {
  const ThemeState({required this.mode, required this.platformBrightness});

  /// The seller's choice, which is not the same as what is on screen.
  final AppThemeMode mode;

  /// What the device last reported.
  final Brightness platformBrightness;

  /// What is actually rendered right now.
  bool get isDark => mode.isDarkFor(platformBrightness);

  ThemeMode get themeMode => switch (mode) {
        AppThemeMode.system => ThemeMode.system,
        AppThemeMode.light => ThemeMode.light,
        AppThemeMode.dark => ThemeMode.dark,
      };

  ThemeState copyWith({AppThemeMode? mode, Brightness? platformBrightness}) =>
      ThemeState(
        mode: mode ?? this.mode,
        platformBrightness: platformBrightness ?? this.platformBrightness,
      );
}

/// Owns the theme choice and its persistence.
///
/// Before this existed the choice lived in two session keys (`appThemeName`,
/// a string, and `isDarkTheme`, a bool) written from five places: the two
/// duplicated bootstrap blocks in `main.dart`, the profile switch,
/// `onPlatformBrightnessChanged`, and `ColorsRes.setAppTheme()` — which wrote
/// them *during build*. Whether the pair agreed depended on which ran last.
/// Now one object writes both, and [ThemeState.isDark] is derived rather than
/// stored.
///
/// Constructed lazily by `BlocProvider`, which is what keeps the seeding read
/// of `Constant.session` off the path before `MyApp.build` assigns it.
class ThemeModeCubit extends Cubit<ThemeState> {
  ThemeModeCubit()
      : super(
          ThemeState(
            mode: AppThemeMode.fromStorage(
              Constant.session.getData(SessionManager.appThemeName),
            ),
            platformBrightness: PlatformDispatcher.instance.platformBrightness,
          ),
        ) {
    // Seeds both session keys and the palette on first build, so a fresh
    // install and a re-login land on the same values the switch would write.
    _persist(state);
  }

  /// The seller's choice.
  AppThemeMode get mode => state.mode;

  /// What is actually rendered right now.
  bool get isDark => state.isDark;

  ThemeMode get themeMode => state.themeMode;

  /// Sets the mode and persists it. No-op when already on [mode].
  void setThemeMode(AppThemeMode mode) {
    if (state.mode == mode) return;
    final ThemeState next = state.copyWith(mode: mode);
    _persist(next);
    emit(next);
  }

  /// Flips between light and dark.
  ///
  /// From [AppThemeMode.system] this commits to the opposite of what is
  /// currently showing, which is what a seller tapping the switch means.
  void toggleTheme() =>
      setThemeMode(isDark ? AppThemeMode.light : AppThemeMode.dark);

  /// Called when the device switches between light and dark.
  ///
  /// Only matters while on [AppThemeMode.system]; the other modes ignore the
  /// device, so this returns without a rebuild.
  void onPlatformBrightnessChanged(Brightness brightness) {
    if (state.platformBrightness == brightness) return;
    final ThemeState next = state.copyWith(platformBrightness: brightness);
    if (state.mode != AppThemeMode.system) {
      // Still record it, so a later switch to `system` resolves against the
      // current device rather than a stale reading. Nothing on screen changes,
      // so this deliberately does not persist or emit.
      emit(next);
      return;
    }
    _persist(next);
    emit(next);
  }

  /// Writes both session keys and applies the palette.
  ///
  /// `isDarkTheme` is now a cache of a derived value rather than a second
  /// source of truth, but it stays written because [SessionManager] restores it
  /// across a re-login and other code still reads it.
  void _persist(ThemeState next) {
    Constant.session.setData(
      SessionManager.appThemeName,
      next.mode.storageValue,
      false,
    );
    Constant.session.setBoolData(
      SessionManager.isDarkTheme,
      next.isDark,
      false,
    );
    ColorsRes.applyBrightness(next.isDark);
  }
}
