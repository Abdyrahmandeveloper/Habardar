import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Multi-layered radial + linear gradient background adapting between light
/// and dark liquid-glass canvases.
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
        begin: const Alignment(-0.42, -0.91),
        end: const Alignment(0.42, 0.91),
        stops: const [0.0, 0.45, 1.0],
        colors: isDark
            ? const [
                Color(0xFF0B1120),
                Color(0xFF0F172A),
                Color(0xFF0B1120),
              ]
            : const [
                Color(0xFFF0F9FF),
                Color(0xFFECFEFF),
                Color(0xFFF8FAFC),
              ],
      ).createShader(rect);
    canvas.drawRect(rect, basePaint);

    final extent = size.longestSide;

    void drawGlow(Offset centerFraction, Color color, double radiusStop) {
      final center = Offset(
        size.width * centerFraction.dx,
        size.height * centerFraction.dy,
      );
      final radius = extent * radiusStop;
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
          stops: const [0.0, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawRect(rect, paint);
    }

    if (isDark) {
      drawGlow(
        const Offset(0.12, 0.14),
        const Color.fromRGBO(56, 189, 248, 0.16),
        0.45,
      );
      drawGlow(
        const Offset(0.86, 0.18),
        const Color.fromRGBO(16, 185, 129, 0.16),
        0.44,
      );
      drawGlow(
        const Offset(0.78, 0.72),
        const Color.fromRGBO(245, 158, 11, 0.10),
        0.45,
      );
      drawGlow(
        const Offset(0.18, 0.82),
        const Color.fromRGBO(56, 189, 248, 0.12),
        0.44,
      );
    } else {
      drawGlow(
        const Offset(0.12, 0.14),
        const Color.fromRGBO(56, 189, 248, 0.24),
        0.45,
      );
      drawGlow(
        const Offset(0.86, 0.18),
        const Color.fromRGBO(16, 185, 129, 0.22),
        0.44,
      );
      drawGlow(
        const Offset(0.78, 0.72),
        const Color.fromRGBO(245, 158, 11, 0.14),
        0.45,
      );
      drawGlow(
        const Offset(0.18, 0.82),
        const Color.fromRGBO(56, 189, 248, 0.18),
        0.44,
      );
    }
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
class ThemeTogglePillButton extends StatelessWidget {
  const ThemeTogglePillButton({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return GestureDetector(
      onTap: () => ThemeController.toggle(context),
      behavior: HitTestBehavior.opaque,
      child: Semantics(
        button: true,
        label: palette.isDark ? 'Switch to light mode' : 'Switch to dark mode',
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
                'Demirýol',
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
                          isProfileTab ? 'Verified' : 'Live Seats',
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
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _indexAnim;

  static const _items = [
    (label: 'Home', icon: Icons.home_outlined, activeIcon: Icons.home),
    (label: 'Trains', icon: Icons.train_outlined, activeIcon: Icons.train),
    (
      label: 'Tickets',
      icon: Icons.confirmation_number_outlined,
      activeIcon: Icons.confirmation_number,
    ),
    (label: 'Profile', icon: Icons.person_outline, activeIcon: Icons.person),
  ];

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    // Start already at the correct position – no animation on first build.
    final v = widget.selectedIndex.toDouble();
    _indexAnim = Tween<double>(begin: v, end: v).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOutCubic),
    );
  }

  @override
  void didUpdateWidget(FloatingBottomNavBar old) {
    super.didUpdateWidget(old);
    if (old.selectedIndex != widget.selectedIndex) {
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return GlassContainer(
      borderRadius: BorderRadius.circular(AppRadii.full),
      backgroundColor: palette.floatingNavBg,
      borderColor: palette.floatingNavBorder,
      blurSigma: 14,
      boxShadow: [
        BoxShadow(
          color: palette.isDark
              ? const Color.fromRGBO(0, 0, 0, 0.45)
              : const Color.fromRGBO(15, 23, 42, 0.14),
          blurRadius: 32,
          spreadRadius: -4,
          offset: const Offset(0, 12),
        ),
      ],
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final itemWidth = constraints.maxWidth / _items.length;

          return AnimatedBuilder(
            animation: _indexAnim,
            builder: (context, _) {
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  // ── Sliding pill indicator ──────────────────────────────
                  Positioned(
                    left: _indexAnim.value * itemWidth + 2,
                    top: 2,
                    bottom: 2,
                    width: itemWidth - 4,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: palette.isDark
                            ? palette.surfaceContainerLow
                                .withValues(alpha: 0.70)
                            : palette.surfaceContainerLowest
                                .withValues(alpha: 0.80),
                        borderRadius: BorderRadius.circular(AppRadii.full),
                        boxShadow: const [
                          BoxShadow(
                            color: Color.fromRGBO(0, 0, 0, 0.08),
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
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
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Icon colour interpolates along the animation
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 120),
                                  child: Icon(
                                    isSelected ? item.activeIcon : item.icon,
                                    key: ValueKey(isSelected),
                                    size: 16,
                                    color: isSelected
                                        ? palette.primary
                                        : palette.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                AnimatedDefaultTextStyle(
                                  duration: const Duration(milliseconds: 120),
                                  style: AppTextStyles.labelSm(
                                    color: isSelected
                                        ? palette.primary
                                        : palette.onSurfaceVariant,
                                  ),
                                  child: Text(item.label),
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
          );
        },
      ),
    );
  }
}
