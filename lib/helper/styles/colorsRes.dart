import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:project/helper/utils/generalImports.dart';

class ColorsRes {
  static MaterialColor appColor = MaterialColor(0xffFF9900, <int, Color>{
    50: Color(0xffFF9900),
    100: Color(0xffFF9900),
    200: Color(0xffFF9900),
    300: Color(0xffFF9900),
    400: Color(0xffFF9900),
    500: Color(0xffFF9900),
    600: Color(0xffFF9900),
    700: Color(0xffFF9900),
    800: Color(0xffFF9900),
    900: Color(0xffFF9900),
  });

  static Color appColorLight = Color(0xffe1ffeb);
  static Color appColorLightHalfTransparent = Color(0x2655AE7B);

  static List<Color> sellerStatisticsColors = [
    Color(0xff406fc6),
    Color(0xfffe9670),
    Color(0xff3c8dbc),
    Color(0xff64c77a),
  ];

  static Color gradient1 = Color(0xffFF9900);
  static Color gradient2 = Color(0xffFF9900);

  static Color defaultPageInnerCircle = Color(0x1A999999);
  static Color defaultPageOuterCircle = Color(0x0d999999);

  static Color mainTextColor = Colors.black;
  static Color subTitleTextColor = Color(0xff999999);

  static Color bgColorLight = Color(0xfff7f7f7);
  static Color bgColorDark = Color(0xff141A1F);

  static Color cardColorLight = Color(0xffffffff);
  static Color cardColorDark = Color(0xff202934);

  //This will remain same in dark and light theme as well
  static Color lightThemeTextColor = Colors.black;
  static Color darkThemeTextColor = Colors.white;

  static MaterialColor grey = Colors.grey;
  static Color appColorWhite = Colors.white;
  static Color appColorBlack = Colors.black;
  static MaterialColor appColorRed = Colors.red;
  static Color appColorOrange = Colors.orange;
  static Color appColorGreen = Colors.green;
  static Color appColorTransparent = Colors.transparent;
  static Color appColorAmber = Colors.amber;
  static MaterialColor appColorYellow = Colors.yellow;
  static Color appColorBlack45 = Colors.black45;
  static Color appColorBlack38 = Colors.black38;

  static Color greyBox = Color(0x0a000000);
  static Color lightGreyBox = Color.fromARGB(9, 213, 212, 212);

  //It will be same for both theme
  static Color shimmerBaseColor = Colors.white;
  static Color shimmerHighlightColor = Colors.white;
  static Color shimmerContentColor = Colors.white;

  //Dark theme shimmer color
  static Color shimmerBaseColorDark = Colors.grey.withValues(alpha: 0.05);
  static Color shimmerHighlightColorDark = Colors.grey.withValues(alpha: 0.005);
  static Color shimmerContentColorDark = Colors.black;

  //Light theme shimmer color
  static Color shimmerBaseColorLight = Colors.black.withValues(alpha: 0.05);
  static Color shimmerHighlightColorLight = Colors.black.withValues(
    alpha: 0.005,
  );
  static Color shimmerContentColorLight = Colors.white;

  static ThemeData lightTheme = ThemeData(
    primaryColor: appColor,
    brightness: Brightness.light,
    scaffoldBackgroundColor: bgColorLight,
    cardColor: cardColorLight,
    iconTheme: IconThemeData(color: Colors.black),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      iconTheme: IconThemeData(color: Colors.black),
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.white,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
    ),
    colorScheme: ColorScheme.fromSwatch(
      primarySwatch: ColorsRes.appColor,
      accentColor: ColorsRes.appColor,
    ).copyWith(surface: Colors.white, brightness: Brightness.light),
  );

  static ThemeData darkTheme = ThemeData(
    primaryColor: appColor,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: bgColorDark,
    cardColor: cardColorDark,
    iconTheme: IconThemeData(color: Colors.white),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.black,
      surfaceTintColor: Colors.transparent,
      iconTheme: IconThemeData(color: Colors.white),
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.black,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
    ),
    colorScheme: ColorScheme.fromSwatch(
      primarySwatch: ColorsRes.appColor,
      accentColor: ColorsRes.appColor,
    ).copyWith(surface: Colors.grey, brightness: Brightness.dark),
  );

  /// Points the brightness-dependent statics at the light or dark values.
  ///
  /// These four are read from ~320 places that have no `BuildContext` to hand,
  /// so they cannot come from `Theme.of(context)` without touching every one of
  /// them. Until they do, this is the seam: [ThemeModeCubit] calls it once
  /// when the mode changes, rather than `setAppTheme()` mutating globals from
  /// inside `MaterialApp`'s build — which made a widget's colour depend on
  /// whether it happened to build before or after the theme did.
  ///
  /// It is also why the theme swap is a hard cut rather than the customer app's
  /// 300ms crossfade: `ThemeData` would animate but these would jump, and half
  /// an animation looks worse than none. Give them a context and the crossfade
  /// is one line.
  static void applyBrightness(bool isDark) {
    if (isDark) {
      mainTextColor = darkThemeTextColor;
      shimmerBaseColor = shimmerBaseColorDark;
      shimmerHighlightColor = shimmerHighlightColorDark;
      shimmerContentColor = shimmerContentColorDark;
    } else {
      mainTextColor = lightThemeTextColor;
      shimmerBaseColor = shimmerBaseColorLight;
      shimmerHighlightColor = shimmerHighlightColorLight;
      shimmerContentColor = shimmerContentColorLight;
    }
  }

  /// The theme for the currently applied brightness.
  ///
  /// Kept for callers outside `MaterialApp`, which now takes [lightTheme] and
  /// [darkTheme] directly and picks between them via `themeMode`. Unlike the
  /// old version this only reads state — it no longer writes to the session or
  /// mutates statics during a build.
  static ThemeData setAppTheme() {
    final bool isDark = Constant.session.getBoolData(
      SessionManager.isDarkTheme,
    );
    return isDark ? darkTheme : lightTheme;
  }
}
