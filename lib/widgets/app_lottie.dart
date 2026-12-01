import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lottie/lottie.dart';

import '../providers/service_providers.dart';
import '../theme/app_theme.dart';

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
          values: [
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

/// Full-bleed showcase card whose outer surface color matches the animation's
/// own `#FFFFFF` / soft canvas background with zero inner square border,
/// placing text/actions seamlessly below inside the same unified container.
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

  /// Soft luminous canvas matching the bundled animations' white backdrop
  /// while keeping gentle contrast even in Dark Mode.
  static const Color _lightCanvas = Color(0xFFFFFFFF);
  static const Color _darkSoftCanvas = Color(0xFFF3F7F5);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final animationsEnabled = ref.watch(lottieAnimationsEnabledProvider);
    final canvasColor = palette.isDark ? _darkSoftCanvas : _lightCanvas;

    return Container(
      decoration: BoxDecoration(
        color: canvasColor,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(
          color: borderColor ??
              (palette.isDark
                  ? const Color.fromRGBO(255, 255, 255, 0.18)
                  : palette.glassPanelBorder),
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
        child: Column(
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
                  values: [
                    ValueDelegate.color(const ['bg', '**'], value: canvasColor),
                  ],
                ),
                errorBuilder: (_, _, _) => Center(
                  child: Icon(
                    fallbackIcon,
                    size: 48,
                    color: AppColors.lightOnSurfaceVariant,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}
