import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Static shared tokens and light/dark palette definitions matching the Stitch
/// Tailwind configuration across `code.html`, `code_home.html`, and `code_trains.html`.
abstract final class AppColors {
  static const Color emerald = Color(0xFF10B981);
  static const Color onEmerald = Color(0xFF0F172A);
  static const Color emeraldDeep = Color(0xFF047857);
  static const Color onEmeraldDeep = Color(0xFFFFFFFF);
  static const Color emeraldContainer = Color(0xFFD1FAE5);
  static const Color onEmeraldContainer = Color(0xFF065F46);

  static const Color lightPrimary = Color(0xFF0F172A);
  static const Color lightOnPrimary = Color(0xFFFFFFFF);
  static const Color lightError = Color(0xFFBA1A1A);
  static const Color lightSurface = Color(0xFFF8FAFC);
  static const Color lightSurfaceContainerLowest = Color(0xFFFFFFFF);
  static const Color lightSurfaceContainerLow = Color(0xFFF1F5F9);
  static const Color lightSurfaceContainer = Color(0xFFE2E8F0);
  static const Color lightSurfaceContainerHigh = Color(0xFFCBD5E1);
  static const Color lightOnSurface = Color(0xFF0F172A);
  static const Color lightOnSurfaceVariant = Color(0xFF475569);
  static const Color lightOutlineVariant = Color(0xFFCBD5E1);

  static const Color darkPrimary = Color(0xFFE2E8F0);
  static const Color darkOnPrimary = Color(0xFF0F172A);
  static const Color darkSecondary = Color(0xFF10B981);
  static const Color darkOnSecondary = Color(0xFF0F172A);
  static const Color darkSecondaryContainer = Color(0xFF064E3B);
  static const Color darkOnSecondaryContainer = Color(0xFFD1FAE5);
  static const Color darkError = Color(0xFFFFB4AB);
  static const Color darkSurface = Color(0xFF0B1120);
  static const Color darkSurfaceContainerLowest = Color(0xFF0F172A);
  static const Color darkSurfaceContainerLow = Color(0xFF1E293B);
  static const Color darkSurfaceContainer = Color(0xFF334155);
  static const Color darkSurfaceContainerHigh = Color(0xFF475569);
  static const Color darkOnSurface = Color(0xFFF8FAFC);
  static const Color darkOnSurfaceVariant = Color(0xFF94A3B8);
  static const Color darkOutlineVariant = Color(0xFF334155);
}

/// Radius tokens extracted directly from Stitch config.
abstract final class AppRadii {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double full = 9999;
}

/// Adaptive theme extension providing light and dark surface, text, glass,
/// and semantic tokens from the Stitch Tailwind palette.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.isDark,
    required this.primary,
    required this.onPrimary,
    required this.secondary,
    required this.secondaryContainer,
    required this.onSecondaryContainer,
    required this.error,
    required this.surface,
    required this.surfaceContainerLowest,
    required this.surfaceContainerLow,
    required this.surfaceContainer,
    required this.surfaceContainerHigh,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.outlineVariant,
    required this.cardShadowColor,
    required this.glassPanelBg,
    required this.glassPanelBorder,
    required this.glassPillBg,
    required this.glassPillBorder,
    required this.floatingNavBg,
    required this.floatingNavBorder,
    required this.highlightedWagonBg,
  });

  final bool isDark;
  final Color primary;
  final Color onPrimary;
  final Color secondary;
  final Color secondaryContainer;
  final Color onSecondaryContainer;
  final Color error;
  final Color surface;
  final Color surfaceContainerLowest;
  final Color surfaceContainerLow;
  final Color surfaceContainer;
  final Color surfaceContainerHigh;
  final Color onSurface;
  final Color onSurfaceVariant;
  final Color outlineVariant;
  final Color cardShadowColor;
  final Color glassPanelBg;
  final Color glassPanelBorder;
  final Color glassPillBg;
  final Color glassPillBorder;
  final Color floatingNavBg;
  final Color floatingNavBorder;
  final Color highlightedWagonBg;

  static const AppPalette light = AppPalette(
    isDark: false,
    primary: AppColors.lightPrimary,
    onPrimary: AppColors.lightOnPrimary,
    secondary: AppColors.emeraldDeep,
    secondaryContainer: AppColors.emeraldContainer,
    onSecondaryContainer: AppColors.onEmeraldContainer,
    error: AppColors.lightError,
    surface: AppColors.lightSurface,
    surfaceContainerLowest: AppColors.lightSurfaceContainerLowest,
    surfaceContainerLow: AppColors.lightSurfaceContainerLow,
    surfaceContainer: AppColors.lightSurfaceContainer,
    surfaceContainerHigh: AppColors.lightSurfaceContainerHigh,
    onSurface: AppColors.lightOnSurface,
    onSurfaceVariant: AppColors.lightOnSurfaceVariant,
    outlineVariant: AppColors.lightOutlineVariant,
    cardShadowColor: Color.fromRGBO(15, 23, 42, 0.06),
    glassPanelBg: Color.fromRGBO(255, 255, 255, 0.78),
    glassPanelBorder: Color.fromRGBO(255, 255, 255, 0.9),
    glassPillBg: Color.fromRGBO(255, 255, 255, 0.65),
    glassPillBorder: Color.fromRGBO(255, 255, 255, 0.85),
    floatingNavBg: Color.fromRGBO(255, 255, 255, 0.72),
    floatingNavBorder: Color.fromRGBO(255, 255, 255, 0.88),
    highlightedWagonBg: Color(0x4DD1FAE5),
  );

  static const AppPalette dark = AppPalette(
    isDark: true,
    primary: AppColors.darkPrimary,
    onPrimary: AppColors.darkOnPrimary,
    secondary: AppColors.darkSecondary,
    secondaryContainer: AppColors.darkSecondaryContainer,
    onSecondaryContainer: AppColors.darkOnSecondaryContainer,
    error: AppColors.darkError,
    surface: AppColors.darkSurface,
    surfaceContainerLowest: AppColors.darkSurfaceContainerLowest,
    surfaceContainerLow: AppColors.darkSurfaceContainerLow,
    surfaceContainer: AppColors.darkSurfaceContainer,
    surfaceContainerHigh: AppColors.darkSurfaceContainerHigh,
    onSurface: AppColors.darkOnSurface,
    onSurfaceVariant: AppColors.darkOnSurfaceVariant,
    outlineVariant: AppColors.darkOutlineVariant,
    cardShadowColor: Color.fromRGBO(0, 0, 0, 0.35),
    glassPanelBg: Color.fromRGBO(15, 23, 42, 0.76),
    glassPanelBorder: Color.fromRGBO(51, 65, 85, 0.85),
    glassPillBg: Color.fromRGBO(30, 41, 59, 0.72),
    glassPillBorder: Color.fromRGBO(71, 85, 105, 0.65),
    floatingNavBg: Color.fromRGBO(15, 23, 42, 0.82),
    floatingNavBorder: Color.fromRGBO(71, 85, 105, 0.70),
    highlightedWagonBg: Color.fromRGBO(6, 78, 59, 0.35),
  );

  @override
  AppPalette copyWith({
    bool? isDark,
    Color? primary,
    Color? onPrimary,
    Color? secondary,
    Color? secondaryContainer,
    Color? onSecondaryContainer,
    Color? error,
    Color? surface,
    Color? surfaceContainerLowest,
    Color? surfaceContainerLow,
    Color? surfaceContainer,
    Color? surfaceContainerHigh,
    Color? onSurface,
    Color? onSurfaceVariant,
    Color? outlineVariant,
    Color? cardShadowColor,
    Color? glassPanelBg,
    Color? glassPanelBorder,
    Color? glassPillBg,
    Color? glassPillBorder,
    Color? floatingNavBg,
    Color? floatingNavBorder,
    Color? highlightedWagonBg,
  }) {
    return AppPalette(
      isDark: isDark ?? this.isDark,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      secondary: secondary ?? this.secondary,
      secondaryContainer: secondaryContainer ?? this.secondaryContainer,
      onSecondaryContainer: onSecondaryContainer ?? this.onSecondaryContainer,
      error: error ?? this.error,
      surface: surface ?? this.surface,
      surfaceContainerLowest:
          surfaceContainerLowest ?? this.surfaceContainerLowest,
      surfaceContainerLow: surfaceContainerLow ?? this.surfaceContainerLow,
      surfaceContainer: surfaceContainer ?? this.surfaceContainer,
      surfaceContainerHigh: surfaceContainerHigh ?? this.surfaceContainerHigh,
      onSurface: onSurface ?? this.onSurface,
      onSurfaceVariant: onSurfaceVariant ?? this.onSurfaceVariant,
      outlineVariant: outlineVariant ?? this.outlineVariant,
      cardShadowColor: cardShadowColor ?? this.cardShadowColor,
      glassPanelBg: glassPanelBg ?? this.glassPanelBg,
      glassPanelBorder: glassPanelBorder ?? this.glassPanelBorder,
      glassPillBg: glassPillBg ?? this.glassPillBg,
      glassPillBorder: glassPillBorder ?? this.glassPillBorder,
      floatingNavBg: floatingNavBg ?? this.floatingNavBg,
      floatingNavBorder: floatingNavBorder ?? this.floatingNavBorder,
      highlightedWagonBg: highlightedWagonBg ?? this.highlightedWagonBg,
    );
  }

  @override
  AppPalette lerp(covariant ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      isDark: t < 0.5 ? isDark : other.isDark,
      primary: Color.lerp(primary, other.primary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      secondaryContainer: Color.lerp(
        secondaryContainer,
        other.secondaryContainer,
        t,
      )!,
      onSecondaryContainer: Color.lerp(
        onSecondaryContainer,
        other.onSecondaryContainer,
        t,
      )!,
      error: Color.lerp(error, other.error, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceContainerLowest: Color.lerp(
        surfaceContainerLowest,
        other.surfaceContainerLowest,
        t,
      )!,
      surfaceContainerLow: Color.lerp(
        surfaceContainerLow,
        other.surfaceContainerLow,
        t,
      )!,
      surfaceContainer: Color.lerp(
        surfaceContainer,
        other.surfaceContainer,
        t,
      )!,
      surfaceContainerHigh: Color.lerp(
        surfaceContainerHigh,
        other.surfaceContainerHigh,
        t,
      )!,
      onSurface: Color.lerp(onSurface, other.onSurface, t)!,
      onSurfaceVariant: Color.lerp(
        onSurfaceVariant,
        other.onSurfaceVariant,
        t,
      )!,
      outlineVariant: Color.lerp(outlineVariant, other.outlineVariant, t)!,
      cardShadowColor: Color.lerp(cardShadowColor, other.cardShadowColor, t)!,
      glassPanelBg: Color.lerp(glassPanelBg, other.glassPanelBg, t)!,
      glassPanelBorder: Color.lerp(
        glassPanelBorder,
        other.glassPanelBorder,
        t,
      )!,
      glassPillBg: Color.lerp(glassPillBg, other.glassPillBg, t)!,
      glassPillBorder: Color.lerp(glassPillBorder, other.glassPillBorder, t)!,
      floatingNavBg: Color.lerp(floatingNavBg, other.floatingNavBg, t)!,
      floatingNavBorder: Color.lerp(
        floatingNavBorder,
        other.floatingNavBorder,
        t,
      )!,
      highlightedWagonBg: Color.lerp(
        highlightedWagonBg,
        other.highlightedWagonBg,
        t,
      )!,
    );
  }
}

extension AppPaletteBuildContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}

/// Inherited controller allowing runtime toggling between light and dark themes.
class ThemeController extends InheritedNotifier<ValueNotifier<ThemeMode>> {
  const ThemeController({
    super.key,
    required ValueNotifier<ThemeMode> notifier,
    required super.child,
  }) : super(notifier: notifier);

  static ValueNotifier<ThemeMode>? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<ThemeController>()
        ?.notifier;
  }

  static void toggle(BuildContext context) {
    final notifier = maybeOf(context);
    if (notifier == null) return;
    final isCurrentlyDark = Theme.of(context).brightness == Brightness.dark;
    notifier.value = isCurrentlyDark ? ThemeMode.light : ThemeMode.dark;
  }
}

abstract final class AppThemes {
  static ThemeData light() => ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: AppColors.lightSurface,
    colorScheme: const ColorScheme.light(
      primary: AppColors.lightPrimary,
      onPrimary: AppColors.lightOnPrimary,
      secondary: AppColors.emeraldDeep,
      onSecondary: AppColors.onEmeraldDeep,
      surface: AppColors.lightSurface,
      onSurface: AppColors.lightOnSurface,
    ),
    extensions: const [AppPalette.light],
  );

  static ThemeData dark() => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.darkSurface,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.darkPrimary,
      onPrimary: AppColors.darkOnPrimary,
      secondary: AppColors.darkSecondary,
      onSecondary: AppColors.darkOnSecondary,
      surface: AppColors.darkSurface,
      onSurface: AppColors.darkOnSurface,
    ),
    extensions: const [AppPalette.dark],
  );
}

/// Typography tokens extracted directly from Stitch config.
abstract final class AppTextStyles {
  static TextStyle headlineLgMobile({required Color color}) {
    return GoogleFonts.plusJakartaSans(
      fontSize: 22,
      height: 28 / 22,
      letterSpacing: -0.25,
      fontWeight: FontWeight.w700,
      color: color,
    );
  }

  static TextStyle headlineMd({required Color color}) {
    return GoogleFonts.plusJakartaSans(
      fontSize: 22,
      height: 28 / 22,
      letterSpacing: -0.2,
      fontWeight: FontWeight.w600,
      color: color,
    );
  }

  static TextStyle headlineTitleLg({
    required Color color,
    bool tabular = true,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: 18,
      height: 24 / 18,
      letterSpacing: -0.1,
      fontWeight: FontWeight.w600,
      color: color,
      fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
    );
  }

  static TextStyle headlineTitleMd({required Color color}) {
    return GoogleFonts.plusJakartaSans(
      fontSize: 16,
      height: 22 / 16,
      letterSpacing: 0,
      fontWeight: FontWeight.w600,
      color: color,
    );
  }

  static TextStyle titleMd({
    required Color color,
    bool tabular = false,
  }) {
    return GoogleFonts.inter(
      fontSize: 16,
      height: 22 / 16,
      letterSpacing: 0,
      fontWeight: FontWeight.w600,
      color: color,
      fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
    );
  }

  static TextStyle bodyMd({
    required Color color,
    bool tabular = false,
  }) {
    return GoogleFonts.inter(
      fontSize: 14,
      height: 20 / 14,
      letterSpacing: 0,
      fontWeight: FontWeight.w400,
      color: color,
      fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
    );
  }

  static TextStyle bodySm({
    required Color color,
    bool tabular = false,
  }) {
    return GoogleFonts.inter(
      fontSize: 12,
      height: 16 / 12,
      letterSpacing: 0.1,
      fontWeight: FontWeight.w400,
      color: color,
      fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
    );
  }

  static TextStyle labelLg({Color color = AppColors.onEmerald}) {
    return GoogleFonts.inter(
      fontSize: 14,
      height: 20 / 14,
      letterSpacing: 0,
      fontWeight: FontWeight.w600,
      color: color,
    );
  }

  static TextStyle labelMd({
    required Color color,
    TextDecoration? decoration,
  }) {
    return GoogleFonts.inter(
      fontSize: 12,
      height: 16 / 12,
      letterSpacing: 0.2,
      fontWeight: FontWeight.w600,
      color: color,
      decoration: decoration,
      decorationColor: decoration != null ? color : null,
    );
  }

  static TextStyle labelSm({
    required Color color,
    bool tabular = false,
    TextDecoration? decoration,
  }) {
    return GoogleFonts.inter(
      fontSize: 11,
      height: 14 / 11,
      letterSpacing: 0.3,
      fontWeight: FontWeight.w600,
      color: color,
      fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
      decoration: decoration,
      decorationColor: decoration != null ? color : null,
    );
  }

  static TextStyle monoMd({required Color color}) {
    return GoogleFonts.splineSansMono(
      fontSize: 13,
      height: 18 / 13,
      letterSpacing: 0.2,
      fontWeight: FontWeight.w500,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static TextStyle monoSm({required Color color}) {
    return GoogleFonts.splineSansMono(
      fontSize: 11,
      height: 14 / 11,
      letterSpacing: 0.3,
      fontWeight: FontWeight.w600,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}
