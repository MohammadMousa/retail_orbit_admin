import 'package:flutter/material.dart';

/// RetailOrbit brand: navy ink, cobalt actions and an amber spark on a light slate ground. Green and
/// red are reserved for status. Changing the look is a change in this file.
class Brand {
  static const String fontUi = 'Cairo';
  static const String fontDisplay = 'Cairo';
  static const String fontArabic = 'Cairo';
  /// Only the Saudi Riyal sign (U+20C1); always last in the fallback list.
  static const String fontRiyal = 'SaudiRiyal';

  static const Color saffron = Color(0xFFFBB03B);
  static const Color onSaffron = Color(0xFF131836);

  /// Fixed series color for charts that do not read the theme.
  static const Color chart = Color(0xFF3B5BFD);

  static ColorScheme scheme(Brightness b) {
    final dark = b == Brightness.dark;
    final c = dark ? RetailOrbitColors.dark : RetailOrbitColors.light;
    final base = ColorScheme.fromSeed(seedColor: const Color(0xFF3B5BFD), brightness: b);
    return base.copyWith(
      primary: dark ? const Color(0xFF8EA0FF) : const Color(0xFF2544EB),
      onPrimary: dark ? const Color(0xFF0B0F23) : Colors.white,
      primaryContainer: dark ? const Color(0xFF27305E) : const Color(0xFFE5E9FF),
      onPrimaryContainer: dark ? const Color(0xFFF1F5F9) : const Color(0xFF131836),
      secondary: saffron,
      onSecondary: onSaffron,
      secondaryContainer: c.warnBg,
      onSecondaryContainer: c.warn,
      error: c.bad,
      surface: c.sheet,
      onSurface: c.ink,
      onSurfaceVariant: c.ink2,
      outline: c.ink3,
      outlineVariant: c.rule,
      // Screens paint their background with the lowest container: that is the sheet.
      surfaceContainerLowest: c.sheet,
      surfaceContainerLow: c.sheet2,
      surfaceContainer: c.sheet2,
      surfaceContainerHigh: c.sheet2,
      surfaceContainerHighest: dark ? const Color(0xFF27305E) : const Color(0xFFEEF1F7),
      surfaceTint: Colors.transparent,
      inverseSurface: c.ink,
      onInverseSurface: c.sheet,
    );
  }
}

/// Design tokens that have no slot in [ColorScheme].
class RetailOrbitColors extends ThemeExtension<RetailOrbitColors> {
  final Color ground, sheet, sheet2, ink, ink2, ink3, rule;
  final Color bar, barDim, link, navActive, onNavActive;
  final Color good, goodBg, bad, badBg, warn, warnBg;
  final Color topbar, topbarInk;

  const RetailOrbitColors({
    required this.ground,
    required this.sheet,
    required this.sheet2,
    required this.ink,
    required this.ink2,
    required this.ink3,
    required this.rule,
    required this.bar,
    required this.barDim,
    required this.link,
    required this.navActive,
    required this.onNavActive,
    required this.good,
    required this.goodBg,
    required this.bad,
    required this.badBg,
    required this.warn,
    required this.warnBg,
    required this.topbar,
    required this.topbarInk,
  });

  static const light = RetailOrbitColors(
    ground: Color(0xFFF3F5F9),
    sheet: Color(0xFFFFFFFF),
    sheet2: Color(0xFFF8FAFC),
    ink: Color(0xFF131836),
    ink2: Color(0xFF475569),
    ink3: Color(0xFF64748B),
    rule: Color(0xFFE2E8F0),
    bar: Color(0xFF3B5BFD),
    barDim: Color(0xFFC7D0FE),
    link: Color(0xFF2544EB),
    navActive: Color(0xFF131836),
    onNavActive: Color(0xFFFFFFFF),
    good: Color(0xFF047857),
    goodBg: Color(0xFFD1FAE5),
    bad: Color(0xFFBE123C),
    badBg: Color(0xFFFFE4E6),
    warn: Color(0xFF92400E),
    warnBg: Color(0xFFFEF3C7),
    topbar: Color(0xFF131836),
    topbarInk: Color(0xFFE2E8F0),
  );

  static const dark = RetailOrbitColors(
    ground: Color(0xFF0B0F23),
    sheet: Color(0xFF131836),
    sheet2: Color(0xFF1C234A),
    ink: Color(0xFFF1F5F9),
    ink2: Color(0xFFCBD5E1),
    ink3: Color(0xFF94A3B8),
    rule: Color(0xFF27305E),
    bar: Color(0xFF7B8CFF),
    barDim: Color(0xFF27305E),
    link: Color(0xFFAEBBFF),
    navActive: Color(0xFFFFFFFF),
    onNavActive: Color(0xFF131836),
    good: Color(0xFF34D399),
    goodBg: Color(0xFF0F3A30),
    bad: Color(0xFFFB7185),
    badBg: Color(0xFF4C1424),
    warn: Color(0xFFFBB03B),
    warnBg: Color(0xFF3F2E0B),
    topbar: Color(0xFF0B0F23),
    topbarInk: Color(0xFFE2E8F0),
  );

  static RetailOrbitColors of(BuildContext context) =>
      Theme.of(context).extension<RetailOrbitColors>() ?? light;

  @override
  RetailOrbitColors copyWith() => this;

  @override
  RetailOrbitColors lerp(ThemeExtension<RetailOrbitColors>? other, double t) =>
      t < 0.5 || other is! RetailOrbitColors ? this : other;
}
