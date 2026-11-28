import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/liquid_glass.dart';
import 'profile_tab.dart';
import 'trains_tab.dart';

/// Main authenticated shell hosting the Home and Trains tabs with the shared
/// liquid glass background, top bar, and floating pill navigation bar.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedNavIndex = 0;

  void _onSelectTab(int index) {
    if (index == 0 || index == 1 || index == 3) {
      setState(() => _selectedNavIndex = index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return Scaffold(
      backgroundColor: palette.surface,
      body: Stack(
        children: [
          const Positioned.fill(child: LiquidCanvasBackground()),
          // Content fills the whole screen, scrolls under the glass bars.
          Positioned.fill(
            child: IndexedStack(
              index: _selectedNavIndex,
              children: const [
                _HomeTab(),
                TrainsTab(),
                SizedBox.shrink(),
                ProfileTab(),
              ],
            ),
          ),
          // Frosted-glass top bar floats over content
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AppTopBar(isProfileTab: _selectedNavIndex == 3),
          ),
          // Frosted-glass pill bottom nav bar
          Positioned(
            left: 12,
            right: 12,
            bottom: 16 + bottomInset,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: FloatingBottomNavBar(
                  selectedIndex: _selectedNavIndex,
                  onSelect: _onSelectTab,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeTab extends StatefulWidget {
  const _HomeTab();

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> {
  late final TextEditingController _originController;
  late final TextEditingController _destController;
  late final TextEditingController _dateController;
  late final TextEditingController _classController;

  @override
  void initState() {
    super.initState();
    _originController = TextEditingController(text: 'Aşgabat');
    _destController = TextEditingController(text: 'Türkmenbaşy');
    _dateController = TextEditingController(text: '29 Noýabr');
    _classController = TextEditingController(
      text: 'Kupe / Platskart / Islendik',
    );
  }

  @override
  void dispose() {
    _originController.dispose();
    _destController.dispose();
    _dateController.dispose();
    _classController.dispose();
    super.dispose();
  }

  void _swapStations() {
    final temp = _originController.text;
    _originController.text = _destController.text;
    _destController.text = temp;
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final topInset = MediaQuery.viewPaddingOf(context).top;
    // Top bar height: status bar + 56 dp approx (12+text+12 padding in bar)
    final topBarHeight = topInset + 56.0;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, topBarHeight + 8, 16, 96 + bottomInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _HeroGreetingSection(),
          const SizedBox(height: 20),
          _TicketAlertCard(
            originController: _originController,
            destController: _destController,
            dateController: _dateController,
            classController: _classController,
            onSwap: _swapStations,
          ),
          const SizedBox(height: 20),
          const _ActiveTrackersSection(),
        ],
      ),
    );
  }
}

class _HeroGreetingSection extends StatelessWidget {
  const _HeroGreetingSection();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              'Nirä gitmek isleýäň? Bilet çykan badyna habar bereli!',
              style: AppTextStyles.headlineLgMobile(color: palette.onSurface),
            ),
          ),
          const SizedBox(width: 12),
          const _HeroEmblem(),
        ],
      ),
    );
  }
}

class _HeroEmblem extends StatelessWidget {
  const _HeroEmblem();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return SizedBox(
      width: 80,
      height: 80,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: palette.glassPanelBorder),
              gradient: RadialGradient(
                center: const Alignment(-0.3, -0.4),
                radius: 0.9,
                stops: const [0.0, 0.6, 1.0],
                colors: palette.isDark
                    ? const [
                        Color.fromRGBO(30, 41, 59, 0.90),
                        Color.fromRGBO(6, 78, 59, 0.45),
                        Color.fromRGBO(56, 189, 248, 0.22),
                      ]
                    : const [
                        Color.fromRGBO(255, 255, 255, 0.85),
                        Color.fromRGBO(209, 250, 229, 0.45),
                        Color.fromRGBO(56, 189, 248, 0.25),
                      ],
              ),
              boxShadow: [
                BoxShadow(
                  color: palette.isDark
                      ? const Color.fromRGBO(0, 0, 0, 0.35)
                      : const Color.fromRGBO(15, 23, 42, 0.12),
                  blurRadius: 28,
                  spreadRadius: -6,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.train_outlined,
              size: 40,
              color: palette.primary,
            ),
          ),
          Positioned(
            right: 6,
            top: 6,
            child: Container(
              width: 24,
              height: 24,
              decoration: const BoxDecoration(
                color: AppColors.emerald,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Color.fromRGBO(0, 0, 0, 0.05),
                    blurRadius: 2,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.notifications_active,
                size: 14,
                color: AppColors.onEmerald,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TicketAlertCard extends StatelessWidget {
  const _TicketAlertCard({
    required this.originController,
    required this.destController,
    required this.dateController,
    required this.classController,
    required this.onSwap,
  });

  final TextEditingController originController;
  final TextEditingController destController;
  final TextEditingController dateController;
  final TextEditingController classController;
  final VoidCallback onSwap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return GlassContainer(
      borderRadius: BorderRadius.circular(AppRadii.lg),
      backgroundColor: palette.glassPanelBg,
      borderColor: palette.glassPanelBorder,
      blurSigma: 22,
      boxShadow: [
        BoxShadow(
          color: palette.isDark
              ? const Color.fromRGBO(0, 0, 0, 0.35)
              : const Color.fromRGBO(15, 23, 42, 0.08),
          blurRadius: 32,
          spreadRadius: -6,
          offset: const Offset(0, 12),
        ),
      ],
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Bilet Alarmy Gur',
            style: AppTextStyles.headlineTitleMd(color: palette.onSurface),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: palette.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(AppRadii.md),
              border: Border.all(color: palette.outlineVariant),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Text(
                        'From:',
                        style: AppTextStyles.bodySm(
                          color: palette.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: TextField(
                          controller: originController,
                          style: AppTextStyles.bodyMd(color: palette.onSurface),
                          cursorColor: palette.primary,
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: onSwap,
                  borderRadius: BorderRadius.circular(AppRadii.full),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: palette.surfaceContainerLow,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.swap_horiz,
                      size: 16,
                      color: palette.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        'To:',
                        style: AppTextStyles.bodySm(
                          color: palette.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: TextField(
                          controller: destController,
                          textAlign: TextAlign.right,
                          style: AppTextStyles.bodyMd(color: palette.onSurface),
                          cursorColor: palette.primary,
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 5,
                child: _ReadOnlySelectField(
                  controller: dateController,
                  style: AppTextStyles.bodyMd(
                    color: palette.onSurface,
                    tabular: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 7,
                child: _ReadOnlySelectField(
                  controller: classController,
                  style: AppTextStyles.bodySm(color: palette.onSurface),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DecoratedBox(
            decoration: BoxDecoration(
              color: palette.primary,
              borderRadius: BorderRadius.circular(AppRadii.full),
              boxShadow: const [
                BoxShadow(
                  color: Color.fromRGBO(0, 0, 0, 0.05),
                  blurRadius: 2,
                  offset: Offset(0, 1),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadii.full),
              child: InkWell(
                onTap: () {},
                borderRadius: BorderRadius.circular(AppRadii.full),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  child: Text(
                    'Bilet çykanda habar ber',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.labelLg(color: palette.onPrimary),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadOnlySelectField extends StatelessWidget {
  const _ReadOnlySelectField({
    required this.controller,
    required this.style,
  });

  final TextEditingController controller;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: palette.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: palette.outlineVariant),
      ),
      child: TextField(
        controller: controller,
        readOnly: true,
        style: style,
        decoration: const InputDecoration(
          border: InputBorder.none,
          isDense: true,
          contentPadding: EdgeInsets.zero,
        ),
      ),
    );
  }
}

class _ActiveTrackersSection extends StatelessWidget {
  const _ActiveTrackersSection();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Aktif Takiplerim',
          style: AppTextStyles.headlineTitleMd(color: palette.onSurface),
        ),
        const SizedBox(height: 10),
        _TrackerCard(
          routeTitle: 'Aşgabat → Mary · 30 Noý',
          wagonClass: 'Kupe',
          statusWidget: Text(
            'Gözegçilikde (2 min öň barlandy)',
            style: AppTextStyles.labelSm(
              color: palette.secondary,
              tabular: true,
            ),
          ),
        ),
        const SizedBox(height: 10),
        _TrackerCard(
          routeTitle: 'Aşgabat → Türkmenbaşy · 28 Noý',
          wagonClass: 'Kupe',
          statusWidget: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: palette.secondaryContainer,
              borderRadius: BorderRadius.circular(AppRadii.full),
            ),
            child: Text(
              '2 ýer açyldy! — Bilet al',
              style: AppTextStyles.labelSm(
                color: palette.onSecondaryContainer,
                tabular: true,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TrackerCard extends StatelessWidget {
  const _TrackerCard({
    required this.routeTitle,
    required this.wagonClass,
    required this.statusWidget,
  });

  final String routeTitle;
  final String wagonClass;
  final Widget statusWidget;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return GlassContainer(
      borderRadius: BorderRadius.circular(AppRadii.lg),
      backgroundColor: palette.glassPanelBg,
      borderColor: palette.glassPanelBorder,
      blurSigma: 22,
      boxShadow: [
        BoxShadow(
          color: palette.isDark
              ? const Color.fromRGBO(0, 0, 0, 0.35)
              : const Color.fromRGBO(15, 23, 42, 0.08),
          blurRadius: 32,
          spreadRadius: -6,
          offset: const Offset(0, 12),
        ),
      ],
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: palette.surfaceContainerLow,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.train_outlined,
              size: 18,
              color: palette.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        routeTitle,
                        style: AppTextStyles.bodyMd(
                          color: palette.onSurface,
                          tabular: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.emerald,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'nabız',
                          style: AppTextStyles.labelSm(
                            color: palette.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      wagonClass,
                      style: AppTextStyles.bodySm(
                        color: palette.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(child: statusWidget),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
