import 'package:flutter/material.dart';

abstract final class AppColors {
  static const accent = Color(0xFF2A5BE8);
  static const onAccent = Color(0xFFFFFFFF);
  static const groupedBackground = Color(0xFFF7F7FA);
  static const card = Color(0xFFFDFBFF);
  static const background = Color(0xFFFFFFFF);
  static const label = Color(0xFF1B1B1F);
  static const secondaryLabel = Color(0xFF5F6068);
  static const tertiaryLabel = Color(0xFF777780);
  static const separator = Color(0xFFD8D9DF);
  static const fill = Color(0xFFE7E8EE);
  static const tertiaryFill = Color(0xFFF1F1F6);
  static const green = Color(0xFF2E7D32);
  static const orange = Color(0xFFB54708);
  static const red = Color(0xFFB3261E);
  static const yellow = Color(0xFFF9A825);
  static const mapLand = Color(0xFFEEF0EA);

  static const _darkAccent = Color(0xFF9BB4FF);
  static const _darkOnAccent = Color(0xFF142B60);
  static const _darkGroupedBackground = Color(0xFF121318);
  static const _darkCard = Color(0xFF1E1F26);
  static const _darkBackground = Color(0xFF191A20);
  static const _darkLabel = Color(0xFFE4E2E9);
  static const _darkSecondaryLabel = Color(0xFFC4C6D0);
  static const _darkTertiaryLabel = Color(0xFFA6A7B0);
  static const _darkSeparator = Color(0xFF484951);
  static const _darkFill = Color(0xFF2A2B32);
  static const _darkTertiaryFill = Color(0xFF363740);
  static const _darkGreen = Color(0xFF8DD58C);
  static const _darkOrange = Color(0xFFFFB86B);
  static const _darkRed = Color(0xFFFFB4AB);
  static const _darkYellow = Color(0xFFF2C94C);
  static const _darkMapLand = Color(0xFF1E2023);
}

abstract final class AppTheme {
  static final light = _build(Brightness.light);
  static final dark = _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.accent, brightness: brightness).copyWith(
      primary: dark ? AppColors._darkAccent : AppColors.accent,
      onPrimary: dark ? AppColors._darkOnAccent : AppColors.onAccent,
      surface: dark ? AppColors._darkGroupedBackground : AppColors.groupedBackground,
      surfaceContainerLowest: dark ? AppColors._darkBackground : AppColors.background,
      surfaceContainerLow: dark ? AppColors._darkCard : AppColors.card,
      surfaceContainer: dark ? AppColors._darkFill : AppColors.fill,
      surfaceContainerHigh: dark ? AppColors._darkTertiaryFill : AppColors.tertiaryFill,
      surfaceContainerHighest: dark ? AppColors._darkTertiaryFill : AppColors.tertiaryFill,
      onSurface: dark ? AppColors._darkLabel : AppColors.label,
      onSurfaceVariant: dark ? AppColors._darkSecondaryLabel : AppColors.secondaryLabel,
      outline: dark ? AppColors._darkTertiaryLabel : AppColors.tertiaryLabel,
      outlineVariant: dark ? AppColors._darkSeparator : AppColors.separator,
      error: dark ? AppColors._darkRed : AppColors.red,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: 'Roboto',
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(backgroundColor: scheme.surface, foregroundColor: scheme.onSurface, elevation: 0),
    );
  }
}

abstract final class TextStyles {
  static const largeTitle = TextStyle(fontSize: 32, height: 40 / 32, fontWeight: FontWeight.w500);
  static const title2 = TextStyle(fontSize: 22, height: 28 / 22, fontWeight: FontWeight.w500);
  static const title3 = TextStyle(fontSize: 20, height: 26 / 20, fontWeight: FontWeight.w500);
  static const headline = TextStyle(fontSize: 16, height: 24 / 16, fontWeight: FontWeight.w600);
  static const body = TextStyle(fontSize: 16, height: 24 / 16);
  static const subheadline = TextStyle(fontSize: 14, height: 20 / 14);
  static const footnote = TextStyle(fontSize: 12, height: 16 / 12);
  static const caption2 = TextStyle(fontSize: 11, height: 16 / 11);

  static const tabular = [FontFeature.tabularFigures()];
}

abstract final class Spacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
}

abstract final class Radii {
  static const card = 16.0;
  static const sheet = 28.0;
}

extension ResolveColor on BuildContext {
  Color resolve(Color color) {
    final scheme = Theme.of(this).colorScheme;
    if (color == AppColors.accent) return scheme.primary;
    if (color == AppColors.onAccent) return scheme.onPrimary;
    if (color == AppColors.groupedBackground) return scheme.surface;
    if (color == AppColors.card) return scheme.surfaceContainerLow;
    if (color == AppColors.background) return scheme.surfaceContainerLowest;
    if (color == AppColors.label) return scheme.onSurface;
    if (color == AppColors.secondaryLabel) return scheme.onSurfaceVariant;
    if (color == AppColors.tertiaryLabel) return scheme.outline;
    if (color == AppColors.separator) return scheme.outlineVariant;
    if (color == AppColors.fill) return scheme.surfaceContainer;
    if (color == AppColors.tertiaryFill) return scheme.surfaceContainerHigh;
    if (color == AppColors.red) return scheme.error;

    return switch (color) {
      AppColors.green => scheme.brightness == Brightness.dark ? AppColors._darkGreen : AppColors.green,
      AppColors.orange => scheme.brightness == Brightness.dark ? AppColors._darkOrange : AppColors.orange,
      AppColors.yellow => scheme.brightness == Brightness.dark ? AppColors._darkYellow : AppColors.yellow,
      AppColors.mapLand => scheme.brightness == Brightness.dark ? AppColors._darkMapLand : AppColors.mapLand,
      _ => color,
    };
  }
}

class AppText extends StatelessWidget {
  const AppText(
    this.data, {
    super.key,
    required this.style,
    this.color = AppColors.label,
    this.maxLines,
    this.textAlign,
    this.weight,
    this.tabular = false,
  });

  final String data;
  final TextStyle style;
  final Color color;
  final int? maxLines;
  final TextAlign? textAlign;
  final FontWeight? weight;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    return Text(
      data,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
      textAlign: textAlign,
      style: style.copyWith(
        color: context.resolve(color),
        fontWeight: weight ?? style.fontWeight,
        fontFeatures: tabular ? TextStyles.tabular : null,
      ),
    );
  }
}
