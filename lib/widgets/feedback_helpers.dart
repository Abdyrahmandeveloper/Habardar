import 'dart:async';

import 'package:flutter/material.dart';

import '../core/stations.dart';
import '../theme/app_theme.dart';
import '../widgets/liquid_glass.dart';

/// Formats a TMT monetary amount without trailing `.00` when whole.
String formatTmtAmount(double amount) {
  if ((amount - amount.roundToDouble()).abs() < 0.005) {
    return amount.toStringAsFixed(0);
  }
  return amount.toStringAsFixed(2);
}

OverlayEntry? _activeAlertEntry;

/// Dismisses any currently visible top Liquid Glass alert banner.
void clearAppAlerts() {
  final entry = _activeAlertEntry;
  _activeAlertEntry = null;
  if (entry != null && entry.mounted) {
    entry.remove();
  }
}

/// Displays a floating Liquid Glass alert banner anchored at the top of the screen
/// so it never collides with bottom navigation or action bars.
void showAppAlert(
  BuildContext context,
  String message, {
  bool isError = false,
  String? title,
  Duration? duration,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;

  clearAppAlerts();

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (overlayContext) => _TopGlassAlertOverlay(
      entry: entry,
      message: message,
      isError: isError,
      title: title,
      duration: duration ?? const Duration(seconds: 4),
      onRemove: () {
        if (identical(_activeAlertEntry, entry)) {
          _activeAlertEntry = null;
        }
        if (entry.mounted) {
          entry.remove();
        }
      },
    ),
  );

  _activeAlertEntry = entry;
  overlay.insert(entry);
}

class _TopGlassAlertOverlay extends StatefulWidget {
  const _TopGlassAlertOverlay({
    required this.entry,
    required this.message,
    required this.isError,
    required this.duration,
    required this.onRemove,
    this.title,
  });

  final OverlayEntry entry;
  final String message;
  final bool isError;
  final String? title;
  final Duration duration;
  final VoidCallback onRemove;

  @override
  State<_TopGlassAlertOverlay> createState() => _TopGlassAlertOverlayState();
}

class _TopGlassAlertOverlayState extends State<_TopGlassAlertOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slideAnimation;
  late final Animation<double> _fadeAnimation;
  Timer? _autoDismissTimer;
  bool _isDismissing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      reverseDuration: const Duration(milliseconds: 200),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -0.35),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeIn,
    );

    unawaited(_controller.forward());
    _autoDismissTimer = Timer(widget.duration, _dismissAnimated);
  }

  @override
  void dispose() {
    _autoDismissTimer?.cancel();
    _controller.dispose();
    if (identical(_activeAlertEntry, widget.entry)) {
      _activeAlertEntry = null;
    }
    super.dispose();
  }

  void _dismissAnimated() {
    if (!mounted || _isDismissing) return;
    _isDismissing = true;
    _autoDismissTimer?.cancel();
    unawaited(
      _controller.reverse().then((_) {
        if (mounted) {
          widget.onRemove();
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final topInset = MediaQuery.viewPaddingOf(context).top;
    final accentColor = widget.isError
        ? (palette.isDark
            ? const Color(0xFFF87171)
            : const Color(0xFFDC2626))
        : (palette.isDark ? AppColors.emerald : AppColors.emeraldDeep);
    final resolvedTitle =
        widget.title ?? (widget.isError ? 'Duýduryş' : 'Üstünlik');

    return Positioned(
      top: topInset + 10,
      left: 16,
      right: 16,
      child: Material(
        type: MaterialType.transparency,
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: SlideTransition(
            position: _slideAnimation,
            child: Dismissible(
              key: ValueKey<OverlayEntry>(widget.entry),
              direction: DismissDirection.up,
              onDismissed: (_) {
                _autoDismissTimer?.cancel();
                widget.onRemove();
              },
              child: GlassContainer(
                borderRadius: BorderRadius.circular(AppRadii.lg),
                backgroundColor: palette.glassPanelBg,
                borderColor: accentColor.withValues(alpha: 0.42),
                borderWidth: 1.2,
                blurSigma: 24,
                boxShadow: [
                  BoxShadow(
                    color: palette.isDark
                        ? const Color.fromRGBO(0, 0, 0, 0.48)
                        : const Color.fromRGBO(15, 23, 42, 0.14),
                    blurRadius: 28,
                    spreadRadius: -4,
                    offset: const Offset(0, 12),
                  ),
                ],
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(AppRadii.md),
                        border: Border.all(
                          color: accentColor.withValues(alpha: 0.25),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        widget.isError
                            ? Icons.error_outline_rounded
                            : Icons.check_circle_outline_rounded,
                        size: 20,
                        color: accentColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            resolvedTitle,
                            style: AppTextStyles.labelMd(
                              color: accentColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.message,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodySm(
                              color: palette.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: _dismissAnimated,
                      behavior: HitTestBehavior.opaque,
                      child: Semantics(
                        button: true,
                        label: 'Dismiss alert',
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: palette.surfaceContainerLow
                                .withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(AppRadii.full),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: palette.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens a modal bottom sheet allowing the user to pick one of the 5 official stations.
Future<StationOption?> showStationPickerSheet(
  BuildContext context, {
  required String title,
  required String selectedId,
}) {
  final palette = context.palette;
  return showModalBottomSheet<StationOption>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
        child: GlassContainer(
          borderRadius: BorderRadius.circular(AppRadii.xl),
          backgroundColor: palette.glassPanelBg,
          borderColor: palette.glassPanelBorder,
          blurSigma: 24,
          boxShadow: [
            BoxShadow(
              color: palette.cardShadowColor,
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
          padding: const EdgeInsets.all(16),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                Text(
                  title,
                  style: AppTextStyles.headlineTitleMd(color: palette.onSurface),
                ),
                const SizedBox(height: 12),
                for (final station in officialStations)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: station.id == selectedId
                          ? palette.secondaryContainer
                          : palette.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(AppRadii.md),
                      child: InkWell(
                        onTap: () => Navigator.of(sheetContext).pop(station),
                        borderRadius: BorderRadius.circular(AppRadii.md),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                station.name,
                                style: AppTextStyles.titleMd(
                                  color: station.id == selectedId
                                      ? palette.onSecondaryContainer
                                      : palette.onSurface,
                                ),
                              ),
                              Text(
                                '#${station.id}',
                                style: AppTextStyles.monoSm(
                                  color: palette.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            ),
          ),
        ),
      );
    },
  );
}

/// Returns the distinct icon for each wagon class (`Plackart`, `Kupe`, `VIP/SV`, or all).
IconData wagonClassIcon(String wagonType) {
  final lower = wagonType.toLowerCase();
  if (lower.contains('sv') || lower.contains('vip')) {
    return Icons.workspace_premium_rounded;
  }
  if (lower.contains('kupe')) {
    return Icons.meeting_room_rounded;
  }
  if (lower.contains('plac') || lower.contains('plas')) {
    return Icons.airline_seat_recline_normal_rounded;
  }
  return Icons.apps_rounded;
}

/// Interactive pressable selector pill/button so date and wagon class selectors
/// clearly look and behave like tactile buttons rather than plain text fields.
class GlassPickerField extends StatelessWidget {
  const GlassPickerField({
    super.key,
    required this.icon,
    required this.text,
    required this.onTap,
    this.trailingIcon = Icons.keyboard_arrow_down_rounded,
    this.backgroundColor,
    this.textStyle,
  });

  final IconData icon;
  final String text;
  final VoidCallback onTap;
  final IconData trailingIcon;
  final Color? backgroundColor;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Material(
      color: backgroundColor ?? palette.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(AppRadii.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.md),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: Border.all(color: palette.outlineVariant),
          ),
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: palette.secondaryContainer.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(AppRadii.sm),
                ),
                alignment: Alignment.center,
                child: Icon(
                  icon,
                  size: 15,
                  color: palette.onSecondaryContainer,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textStyle ??
                      AppTextStyles.labelMd(color: palette.onSurface),
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                trailingIcon,
                size: 18,
                color: palette.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Wagon class options supported by `/api/monitor/start`.
const List<({String value, String label})> wagonClassOptions = [
  (value: '', label: 'Islendik (Hemmesi)'),
  (value: 'Plackart', label: 'Plaskart'),
  (value: 'Kupe', label: 'Kupe'),
  (value: 'SV', label: 'VIP Kupe (SV)'),
];

Future<({String value, String label})?> showWagonClassPickerSheet(
  BuildContext context, {
  required String selectedValue,
}) {
  final palette = context.palette;
  return showModalBottomSheet<({String value, String label})>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
        child: GlassContainer(
          borderRadius: BorderRadius.circular(AppRadii.xl),
          backgroundColor: palette.glassPanelBg,
          borderColor: palette.glassPanelBorder,
          blurSigma: 24,
          boxShadow: [
            BoxShadow(
              color: palette.cardShadowColor,
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
          padding: const EdgeInsets.all(16),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                Text(
                  'Wagon görnüşi saýlaň',
                  style: AppTextStyles.headlineTitleMd(color: palette.onSurface),
                ),
                const SizedBox(height: 12),
                for (final option in wagonClassOptions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: option.value == selectedValue
                          ? palette.secondaryContainer
                          : palette.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(AppRadii.md),
                      child: InkWell(
                        onTap: () => Navigator.of(sheetContext).pop(option),
                        borderRadius: BorderRadius.circular(AppRadii.md),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: option.value == selectedValue
                                      ? AppColors.emerald.withValues(alpha: 0.2)
                                      : palette.surfaceContainerLow,
                                  borderRadius:
                                      BorderRadius.circular(AppRadii.sm),
                                ),
                                alignment: Alignment.center,
                                child: Icon(
                                  wagonClassIcon(option.value),
                                  size: 18,
                                  color: option.value == selectedValue
                                      ? palette.onSecondaryContainer
                                      : palette.primary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  option.label,
                                  style: AppTextStyles.titleMd(
                                    color: option.value == selectedValue
                                        ? palette.onSecondaryContainer
                                        : palette.onSurface,
                                  ),
                                ),
                              ),
                              if (option.value == selectedValue)
                                Icon(
                                  Icons.check_rounded,
                                  size: 18,
                                  color: palette.onSecondaryContainer,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            ),
          ),
        ),
      );
    },
  );
}
