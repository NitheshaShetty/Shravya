// Builds the Light and Dark ThemeData from the tokens (plan 4.1).
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// A text style in one of the app's fonts. The fonts are variable fonts, so
/// the weight is also set on the `wght` axis; [FontWeight] alone would not
/// change how they look.
TextStyle shravyaStyle({
  required String family,
  required double size,
  required int weight,
  Color? color,
  double? letterSpacing,
  double? height,
}) {
  return TextStyle(
    fontFamily: family,
    fontFamilyFallback: const [ShravyaFonts.devanagari],
    fontSize: size,
    fontWeight: FontWeight(weight),
    fontVariations: [FontVariation('wght', weight.toDouble())],
    color: color,
    letterSpacing: letterSpacing,
    height: height,
  );
}

/// The same style with another weight, on both the weight and the axis.
TextStyle withWeight(TextStyle style, int weight) => style.copyWith(
  fontWeight: FontWeight(weight),
  fontVariations: [FontVariation('wght', weight.toDouble())],
);

TextTheme _textTheme(ShravyaColors c) {
  TextStyle body(double size, int weight, {Color? color}) => shravyaStyle(
    family: ShravyaFonts.body,
    size: size,
    weight: weight,
    color: color ?? c.text,
  );
  TextStyle heading(double size, int weight) => shravyaStyle(
    family: ShravyaFonts.heading,
    size: size,
    weight: weight,
    color: c.text,
    letterSpacing: -0.5,
    height: 1.2,
  );
  return TextTheme(
    // Screen titles.
    headlineLarge: heading(
      ShravyaText.screenTitle,
      ShravyaText.screenTitleWeight,
    ),
    // Top bar titles (pushed screens).
    titleLarge: heading(ShravyaText.barTitle, 700),
    // Hero card title.
    headlineSmall: heading(ShravyaText.heroTitle, 800),
    titleMedium: body(ShravyaText.cardTitle, 600),
    bodyLarge: body(ShravyaText.body, 400),
    bodyMedium: body(ShravyaText.label, 400),
    bodySmall: body(ShravyaText.small, 400, color: c.textSecondary),
    labelLarge: body(ShravyaText.label, 600),
    // Section labels (shown in capitals).
    labelMedium: body(
      ShravyaText.sectionLabel,
      600,
      color: c.textSecondary,
    ).copyWith(letterSpacing: ShravyaText.sectionLabelSpacing),
    labelSmall: body(ShravyaText.tabLabel, 500, color: c.textSecondary),
  );
}

ThemeData buildTheme(Brightness brightness, {ShravyaColors? colors}) {
  final c =
      colors ??
      (brightness == Brightness.dark
          ? ShravyaColors.dark
          : ShravyaColors.light);
  final text = _textTheme(c);
  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.accentText,
    onPrimary: brightness == Brightness.dark ? c.background : c.onAccent,
    primaryContainer: c.chip,
    onPrimaryContainer: c.text,
    secondary: c.highlight,
    onSecondary: c.text,
    // Error text must stay readable on both backgrounds (ST-11 messages).
    error: brightness == Brightness.dark
        ? const Color(0xFFF2B8B5)
        : const Color(0xFFB3261E),
    onError: brightness == Brightness.dark
        ? const Color(0xFF601410)
        : c.onAccent,
    surface: c.card,
    onSurface: c.text,
    onSurfaceVariant: c.textSecondary,
    surfaceContainerLowest: c.background,
    surfaceContainerLow: c.background,
    surfaceContainer: c.card,
    surfaceContainerHigh: c.card,
    surfaceContainerHighest: c.card,
    outline: c.border,
    outlineVariant: c.border,
    surfaceTint: Colors.transparent,
  );

  TextStyle tabLabel(bool selected) => withWeight(
    text.labelSmall!,
    selected ? 600 : 500,
  ).copyWith(color: selected ? c.accentText : c.textSecondary);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.background,
    canvasColor: c.background,
    dividerColor: c.border,
    fontFamily: ShravyaFonts.body,
    fontFamilyFallback: const [ShravyaFonts.devanagari],
    textTheme: text,
    extensions: [c],
    appBarTheme: AppBarTheme(
      backgroundColor: c.background,
      foregroundColor: c.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.bar,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      indicatorColor: Colors.transparent,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => tabLabel(states.contains(WidgetState.selected)),
      ),
    ),
  );
}

/// The player's theme: dark in both app themes (ST-14 spec 4.11).
ThemeData playerTheme() =>
    buildTheme(Brightness.dark, colors: ShravyaColors.player);

/// Status bar and Android navigation bar style for a brightness: icons that
/// can be read on the app's background, and the bar colour from the tokens.
SystemUiOverlayStyle systemBarsStyle(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final c = dark ? ShravyaColors.dark : ShravyaColors.light;
  return (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
      .copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: c.bar,
        systemNavigationBarDividerColor: c.border,
      );
}
