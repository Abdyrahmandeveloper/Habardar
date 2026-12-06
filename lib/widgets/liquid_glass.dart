import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_localizations.dart';
import '../providers/settings_provider.dart';
import '../theme/app_theme.dart';

/// Clean, color-theory-driven canvas background adapting between Light
/// (Mineral Alabaster) and Dark (Midnight Rail Slate) themes.
class LiquidCanvasBackground extends StatelessWidget {
  const LiquidCanvasBackground({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = context.palette.isDark;
    return CustomPaint(
      painter: _LiquidCanvasPainter(isDark: isDark),
    );
  }
}

class _LiquidCanvasPainter extends CustomPainter {
  const _LiquidCanvasPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    final basePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const [0.0, 0.55, 1.0],
        colors: isDark
            ? const [
                Color(0xFF0D141B),
                Color(0xFF0A0F14),
                Color(0xFF080C10),
              ]
            : const [
                Color(0xFFF7FAF9),
                Color(0xFFF4F7F6),
                Color(0xFFEDF2F0),
              ],
      ).createShader(rect);
    canvas.drawRect(rect, basePaint);
  }

  @override
  bool shouldRepaint(covariant _LiquidCanvasPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

/// Frosted glass panel/pill matching `.glass-panel`, `.glass-pill`, and `.floating-glass-pill`.
class GlassContainer extends StatelessWidget {
  const GlassContainer({
    super.key,
    required this.child,
    required this.borderRadius,
    required this.backgroundColor,
    required this.borderColor,
    this.borderWidth = 1,
    required this.blurSigma,
    required this.boxShadow,
    this.padding,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final Color backgroundColor;
  final Color borderColor;
  final double borderWidth;
  final double blurSigma;
  final List<BoxShadow> boxShadow;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: boxShadow,
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: borderRadius,
              border: Border.all(color: borderColor, width: borderWidth),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Compact pill icon button to toggle between light and dark themes.
class ThemeTogglePillButton extends ConsumerWidget {
  const ThemeTogglePillButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    return GestureDetector(
      onTap: () => unawaited(
        ref.read(settingsProvider.notifier).cycleThemeMode(),
      ),
      behavior: HitTestBehavior.opaque,
      child: Semantics(
        button: true,
        label: palette.isDark ? 'Ýagty tema geç' : 'Garaňky tema geç',
        child: GlassContainer(
          borderRadius: BorderRadius.circular(AppRadii.full),
          backgroundColor: palette.glassPillBg,
          borderColor: palette.glassPillBorder,
          blurSigma: 16,
          boxShadow: [
            BoxShadow(
              color: palette.cardShadowColor,
              blurRadius: 14,
              spreadRadius: -2,
              offset: const Offset(0, 4),
            ),
          ],
          padding: const EdgeInsets.all(6),
          child: Icon(
            palette.isDark
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined,
            size: 14,
            color: palette.onSurface,
          ),
        ),
      ),
    );
  }
}

/// Shared sticky top app bar (`Demirýol` + theme toggle + status glass pill).
/// Wrapped in a frosted-glass backdrop so scrolling content shows through.
class AppTopBar extends StatelessWidget {
  const AppTopBar({
    super.key,
    this.isProfileTab = false,
  });

  final bool isProfileTab;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final topPad = MediaQuery.viewPaddingOf(context).top;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          decoration: BoxDecoration(
            color: palette.isDark
                ? const Color.fromRGBO(11, 17, 32, 0.12)
                : const Color.fromRGBO(248, 250, 252, 0.10),
            border: Border(
              bottom: BorderSide(
                color: palette.isDark
                    ? const Color.fromRGBO(71, 85, 105, 0.15)
                    : const Color.fromRGBO(255, 255, 255, 0.28),
                width: 0.6,
              ),
            ),
          ),
          padding: EdgeInsets.fromLTRB(16, topPad + 12, 16, 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.l10n.t('app_title'),
                style: AppTextStyles.headlineTitleLg(
                  color: palette.onSurface,
                  tabular: false,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const ThemeTogglePillButton(),
                  const SizedBox(width: 8),
                  GlassContainer(
                    borderRadius: BorderRadius.circular(AppRadii.full),
                    backgroundColor: palette.glassPillBg,
                    borderColor: palette.glassPillBorder,
                    blurSigma: 16,
                    boxShadow: [
                      BoxShadow(
                        color: palette.cardShadowColor,
                        blurRadius: 14,
                        spreadRadius: -2,
                        offset: const Offset(0, 4),
                      ),
                    ],
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isProfileTab
                              ? Icons.verified_user
                              : Icons.directions_railway_outlined,
                          size: 14,
                          color: isProfileTab
                              ? palette.secondary
                              : palette.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          isProfileTab
                              ? context.l10n.t('ticket_status_confirmed')
                              : 'Göni orunlar',
                          style:
                              AppTextStyles.labelSm(color: palette.onSurface),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shared floating glassmorphic pill bottom navigation bar.
/// Selected tab indicator slides smoothly left/right between items.
class FloatingBottomNavBar extends StatefulWidget {
  const FloatingBottomNavBar({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  State<FloatingBottomNavBar> createState() => _FloatingBottomNavBarState();
}

class _FloatingBottomNavBarState extends State<FloatingBottomNavBar>
    with TickerProviderStateMixin {
  late AnimationController _ctrl;
  late AnimationController _swellCtrl;
  late Animation<double> _indexAnim;
  bool _isDragging = false;
  double _dragIndex = 0.0;

  static const _items = [
    (labelKey: 'nav_home', icon: Icons.home_outlined, activeIcon: Icons.home),
    (
      labelKey: 'nav_trains',
      icon: Icons.train_outlined,
      activeIcon: Icons.train,
    ),
    (
      labelKey: 'nav_tickets',
      icon: Icons.confirmation_number_outlined,
      activeIcon: Icons.confirmation_number,
    ),
    (
      labelKey: 'nav_profile',
      icon: Icons.person_outline,
      activeIcon: Icons.person,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      duration: const Duration(milliseconds: 260),
      vsync: this,
    );
    _swellCtrl = AnimationController(
      duration: const Duration(milliseconds: 160),
      vsync: this,
    );
    // Start already at the correct position – no animation on first build.
    final v = widget.selectedIndex.toDouble();
    _dragIndex = v;
    _indexAnim = Tween<double>(begin: v, end: v).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOutCubic),
    );
  }

  @override
  void didUpdateWidget(FloatingBottomNavBar old) {
    super.didUpdateWidget(old);
    if (!_isDragging && old.selectedIndex != widget.selectedIndex) {
      // Animate from wherever the pill currently is to the new index.
      _indexAnim = Tween<double>(
        begin: _indexAnim.value,
        end: widget.selectedIndex.toDouble(),
      ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOutCubic));
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _swellCtrl.dispose();
    super.dispose();
  }

  double _dxToIndex(double dx, double itemWidth) {
    if (itemWidth <= 0) return widget.selectedIndex.toDouble();
    return ((dx / itemWidth) - 0.5).clamp(0.0, (_items.length - 1).toDouble());
  }

  void _startDrag(double dx, double itemWidth) {
    _ctrl.stop();
    setState(() {
      _isDragging = true;
      _dragIndex = _dxToIndex(dx, itemWidth);
    });
    _swellCtrl.forward();
    final nearest = _dragIndex.round().clamp(0, _items.length - 1);
    if (nearest != widget.selectedIndex) {
      widget.onSelect(nearest);
    }
  }

  void _updateDrag(double dx, double itemWidth) {
    if (!_isDragging) return;
    final nextIndex = _dxToIndex(dx, itemWidth);
    setState(() {
      _dragIndex = nextIndex;
    });
    final nearest = nextIndex.round().clamp(0, _items.length - 1);
    if (nearest != widget.selectedIndex) {
      widget.onSelect(nearest);
    }
  }

  void _endDrag() {
    if (!_isDragging) return;
    final start = _dragIndex;
    final target = widget.selectedIndex.toDouble();
    setState(() {
      _isDragging = false;
    });
    _swellCtrl.reverse();
    _indexAnim = Tween<double>(
      begin: start,
      end: target,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));
    _ctrl.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return GlassContainer(
      borderRadius: BorderRadius.circular(AppRadii.full),
      backgroundColor: palette.floatingNavBg,
      borderColor: palette.floatingNavBorder,
      borderWidth: 1.0,
      blurSigma: 9,
      boxShadow: [
        BoxShadow(
          color: palette.isDark
              ? const Color.fromRGBO(0, 0, 0, 0.28)
              : const Color.fromRGBO(15, 23, 42, 0.08),
          blurRadius: 24,
          spreadRadius: -6,
          offset: const Offset(0, 10),
        ),
      ],
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final itemWidth = constraints.maxWidth / _items.length;

          return GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragStart: (details) =>
                _startDrag(details.localPosition.dx, itemWidth),
            onHorizontalDragUpdate: (details) =>
                _updateDrag(details.localPosition.dx, itemWidth),
            onHorizontalDragEnd: (_) => _endDrag(),
            onHorizontalDragCancel: _endDrag,
            onLongPressStart: (details) =>
                _startDrag(details.localPosition.dx, itemWidth),
            onLongPressMoveUpdate: (details) =>
                _updateDrag(details.localPosition.dx, itemWidth),
            onLongPressEnd: (_) => _endDrag(),
            child: AnimatedBuilder(
              animation: Listenable.merge([_ctrl, _swellCtrl]),
              builder: (context, _) {
                // 0 at start & arrival, peaks at 1.0 mid-flight or while dragging
                // so the mirror glass pill swells while gliding and settles on arrival.
                final currentPos = _isDragging ? _dragIndex : _indexAnim.value;
                final tapPulse =
                    (!_isDragging && _ctrl.isAnimating)
                        ? math.sin(math.pi * _ctrl.value)
                        : 0.0;
                final pulse = math.max(tapPulse, _swellCtrl.value);
                final scaleX = 1.0 + 0.16 * pulse;
                final scaleY = 1.0 + 0.14 * pulse;

                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // ── Sliding mirror-glass pill indicator ──────────────────
                    Positioned(
                      left: currentPos * itemWidth + 2,
                      top: 1,
                      bottom: 1,
                      width: itemWidth - 4,
                      child: Transform.scale(
                      scaleX: scaleX,
                      scaleY: scaleY,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadii.full),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(
                            sigmaX: 10 + 6 * pulse,
                            sigmaY: 10 + 6 * pulse,
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius:
                                  BorderRadius.circular(AppRadii.full),
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                stops: const [0.0, 0.45, 1.0],
                                colors: palette.isDark
                                    ? [
                                        Color.fromRGBO(
                                          255,
                                          255,
                                          255,
                                          0.16 + 0.08 * pulse,
                                        ),
                                        Color.fromRGBO(
                                          148,
                                          163,
                                          184,
                                          0.05 + 0.04 * pulse,
                                        ),
                                        Color.fromRGBO(
                                          56,
                                          189,
                                          248,
                                          0.10 + 0.06 * pulse,
                                        ),
                                      ]
                                    : [
                                        Color.fromRGBO(
                                          255,
                                          255,
                                          255,
                                          0.50 + 0.14 * pulse,
                                        ),
                                        Color.fromRGBO(
                                          255,
                                          255,
                                          255,
                                          0.14 + 0.06 * pulse,
                                        ),
                                        Color.fromRGBO(
                                          186,
                                          230,
                                          253,
                                          0.26 + 0.10 * pulse,
                                        ),
                                      ],
                              ),
                              border: Border.all(
                                color: palette.isDark
                                    ? Color.fromRGBO(
                                        255,
                                        255,
                                        255,
                                        0.24 + 0.14 * pulse,
                                      )
                                    : Color.fromRGBO(
                                        255,
                                        255,
                                        255,
                                        0.70 + 0.12 * pulse,
                                      ),
                                width: 1.0,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: palette.isDark
                                      ? Color.fromRGBO(
                                          56,
                                          189,
                                          248,
                                          0.10 + 0.12 * pulse,
                                        )
                                      : Color.fromRGBO(
                                          15,
                                          23,
                                          42,
                                          0.08 + 0.06 * pulse,
                                        ),
                                  blurRadius: 10 + 8 * pulse,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // ── Tab items (icons + labels) ──────────────────────────
                  Row(
                    children: List.generate(_items.length, (index) {
                      final item = _items[index];
                      final isSelected = index == widget.selectedIndex;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => widget.onSelect(index),
                          behavior: HitTestBehavior.opaque,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 140),
                                  child: Icon(
                                    isSelected ? item.activeIcon : item.icon,
                                    key: ValueKey(isSelected),
                                    size: isSelected ? 24 : 20,
                                    color: isSelected
                                        ? palette.primary
                                        : palette.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                AnimatedDefaultTextStyle(
                                  duration: const Duration(milliseconds: 140),
                                  style: AppTextStyles.labelSm(
                                    color: isSelected
                                        ? palette.primary
                                        : palette.onSurfaceVariant,
                                  ).copyWith(
                                    fontSize: isSelected ? 12 : 11,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                  ),
                                  child: Text(
                                    context.l10n.t(item.labelKey),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              );
            },
          ),
          );
        },
      ),
    );
  }
}
