import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lottie/lottie.dart';

import '../providers/service_providers.dart';
import '../theme/app_theme.dart';
import 'liquid_glass.dart';

/// Lifts dark ink fills/strokes in bundled Lottie illustrations so details
/// remain crisp and readable against Dark Mode Liquid Glass surfaces while
/// preserving vibrant emerald, amber, cyan, and coral accents.
Color _adaptLottieColorForDark(Color source) {
  if (source.a == 0) return source;
  final luminance = source.computeLuminance();
  if (luminance >= 0.14) return source;

  final hsl = HSLColor.fromColor(source);
  final liftedLightness = luminance < 0.03
      ? 0.68
      : (hsl.lightness + 0.44).clamp(0.56, 0.78);
  return hsl.withLightness(liftedLightness).toColor();
}

List<ValueDelegate<dynamic>> _darkLottieDelegates({
  bool includeShowcaseMasks = false,
}) {
  return [
    ValueDelegate.color(
      const ['**'],
      callback: (frame) =>
          _adaptLottieColorForDark(frame.startValue ?? Colors.white),
    ),
    ValueDelegate.strokeColor(
      const ['**'],
      callback: (frame) =>
          _adaptLottieColorForDark(frame.startValue ?? Colors.white),
    ),
    if (includeShowcaseMasks) ...[
      ValueDelegate.color(
        const ['ticket_reveal', '**'],
        value: const Color(0xFF131D2E),
      ),
      ValueDelegate.color(
        const ['ground_plate', '**'],
        value: const Color(0xFF1A2538),
      ),
      ValueDelegate.color(
        const ['ground_shadow', '**'],
        value: const Color(0xFF0A111D),
      ),
    ],
    ValueDelegate.opacity(const ['bg', '**'], value: 0),
  ];
}

/// Canonical asset paths for bundled vector Lottie animations in `animasyon/`.
abstract final class AppAnimations {
  static const String logoMorph = 'animasyon/travel_app_logo_morph.json';
  static const String trainLoader = 'animasyon/train_loader.json';
  static const String ticketScanLoader =
      'animasyon/train_ticket_scan_loader.json';
  static const String emptyPlatform = 'animasyon/empty_platform_state.json';
  static const String brokenWifi = 'animasyon/train_stop_broken_wifi.json';
  static const String ticketValidated = 'animasyon/train_ticket_validated.json';
  static const String ticketBell = 'animasyon/ticket_bell_notification.json';
  static const String boardingPass = 'animasyon/train_boarding_pass.json';
}

/// Renders an inline Lottie animation (e.g. inside circular badges) with its
/// white `bg` rectangle stripped so it blends into Liquid Glass surfaces.
class AppLottie extends ConsumerWidget {
  const AppLottie({
    super.key,
    required this.assetPath,
    required this.size,
    this.repeat = true,
    this.fallbackIcon = Icons.directions_railway_outlined,
  });

  final String assetPath;
  final double size;
  final bool repeat;
  final IconData fallbackIcon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final animationsEnabled = ref.watch(lottieAnimationsEnabledProvider);

    return SizedBox(
      width: size,
      height: size,
      child: Lottie.asset(
        assetPath,
        width: size,
        height: size,
        fit: BoxFit.contain,
        repeat: repeat && animationsEnabled,
        animate: animationsEnabled,
        delegates: LottieDelegates(
          values: palette.isDark
              ? _darkLottieDelegates()
              : [
                  ValueDelegate.opacity(const ['bg', '**'], value: 0),
                ],
        ),
        errorBuilder: (_, _, _) => Icon(
          fallbackIcon,
          size: size * 0.45,
          color: palette.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Full-bleed showcase card whose outer surface seamlessly matches Light Mode's
/// pure canvas or Dark Mode's frosted Liquid Glass surface, hiding `bg` rects
/// in Dark Mode and adapting dark vector strokes/masks automatically.
class AppLottieShowcaseCard extends ConsumerWidget {
  const AppLottieShowcaseCard({
    super.key,
    required this.assetPath,
    required this.child,
    this.animationHeight = 190,
    this.repeat = true,
    this.borderColor,
    this.borderWidth = 1,
    this.fallbackIcon = Icons.directions_railway_outlined,
  });

  final String assetPath;
  final Widget child;
  final double animationHeight;
  final bool repeat;
  final Color? borderColor;
  final double borderWidth;
  final IconData fallbackIcon;

  static const Color _lightCanvas = Color(0xFFFFFFFF);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final animationsEnabled = ref.watch(lottieAnimationsEnabledProvider);

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: animationHeight,
          width: double.infinity,
          child: Lottie.asset(
            assetPath,
            width: double.infinity,
            height: animationHeight,
            fit: BoxFit.contain,
            repeat: repeat && animationsEnabled,
            animate: animationsEnabled,
            delegates: LottieDelegates(
              values: palette.isDark
                  ? _darkLottieDelegates(includeShowcaseMasks: true)
                  : [
                      ValueDelegate.color(
                        const ['bg', '**'],
                        value: _lightCanvas,
                      ),
                    ],
            ),
            errorBuilder: (_, _, _) => Center(
              child: Icon(
                fallbackIcon,
                size: 48,
                color: palette.onSurfaceVariant,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
          child: child,
        ),
      ],
    );

    if (palette.isDark) {
      return GlassContainer(
        borderRadius: BorderRadius.circular(AppRadii.lg),
        backgroundColor: palette.glassPanelBg,
        borderColor: borderColor ?? palette.glassPanelBorder,
        borderWidth: borderWidth,
        blurSigma: 22,
        boxShadow: [
          BoxShadow(
            color: palette.cardShadowColor,
            blurRadius: 28,
            spreadRadius: -4,
            offset: const Offset(0, 10),
          ),
        ],
        child: content,
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: _lightCanvas,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(
          color: borderColor ?? palette.glassPanelBorder,
          width: borderWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: palette.cardShadowColor,
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.lg - 1),
        child: content,
      ),
    );
  }
}
