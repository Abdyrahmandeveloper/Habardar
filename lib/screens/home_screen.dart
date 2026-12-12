import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_localizations.dart';
import '../core/failure.dart';
import '../core/result.dart';
import '../core/stations.dart';
import '../models/api_models.dart';
import '../providers/app_providers.dart';
import '../providers/service_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/app_lottie.dart';
import '../widgets/feedback_helpers.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/turkmen_calendar_sheet.dart';
import 'profile_tab.dart';
import 'tickets_tab.dart';
import 'trains_tab.dart';

/// Main authenticated shell hosting Home, Trains, Tickets, and Profile tabs
/// with the shared liquid glass background, top bar, and floating pill navigation bar.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final selectedNavIndex = ref.watch(homeTabIndexProvider);

    return Scaffold(
      backgroundColor: palette.surface,
      body: Stack(
        children: [
          const Positioned.fill(child: LiquidCanvasBackground()),
          Positioned.fill(
            child: IndexedStack(
              index: selectedNavIndex,
              children: const [
                _HomeTab(),
                TrainsTab(),
                TicketsTab(),
                ProfileTab(),
              ],
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AppTopBar(isProfileTab: selectedNavIndex == 3),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 16 + bottomInset,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: FloatingBottomNavBar(
                  selectedIndex: selectedNavIndex,
                  onSelect: (index) =>
                      ref.read(homeTabIndexProvider.notifier).selectTab(index),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeTab extends ConsumerStatefulWidget {
  const _HomeTab();

  @override
  ConsumerState<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends ConsumerState<_HomeTab> {
  late final TextEditingController _originController;
  late final TextEditingController _destController;
  late final TextEditingController _dateController;
  late final TextEditingController _classController;

  String _sourceId = '';
  String _destId = '';
  late String _apiDate;
  String _wagonClass = '';

  @override
  void initState() {
    super.initState();
    final monitor = ref.read(monitorNotifierProvider);
    final clock = ref.read(clockProvider);
    _sourceId = monitor.source;
    _destId = monitor.destination;
    _apiDate = monitor.date.isNotEmpty
        ? monitor.date
        : formatApiDate(clock.now().add(const Duration(days: 1)));
    _wagonClass = monitor.classFilter;

    _originController = TextEditingController(
      text: monitor.source.isNotEmpty
          ? stationNameForId(_sourceId)
          : 'Saýla',
    );
    _destController = TextEditingController(
      text: monitor.destination.isNotEmpty
          ? stationNameForId(_destId)
          : 'Saýla',
    );
    _dateController = TextEditingController(
      text: formatDisplayDateShort(_apiDate),
    );
    _classController = TextEditingController(
      text: _wagonClass.isEmpty ? 'Islendik (Hemmesi)' : _wagonClass,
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
    final tmpText = _originController.text;
    _originController.text = _destController.text;
    _destController.text = tmpText;
    setState(() {
      final tmpId = _sourceId;
      _sourceId = _destId;
      _destId = tmpId;
    });
  }

  Future<void> _pickStation({required bool isOrigin}) async {
    final picked = await showStationPickerSheet(
      context,
      title: isOrigin ? 'Ugraýan stansiýasy' : 'Barýan stansiýasy',
      selectedId: isOrigin ? _sourceId : _destId,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isOrigin) {
        _sourceId = picked.id;
        _originController.text = picked.name;
      } else {
        _destId = picked.id;
        _destController.text = picked.name;
      }
    });
  }

  Future<void> _pickDate() async {
    final now = ref.read(clockProvider).now();
    final initial = tryParseApiDate(_apiDate) ?? now.add(const Duration(days: 1));
    final picked = await showTurkmenCalendarSheet(
      context,
      initialDate: initial.isBefore(now) ? now : initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 90)),
      today: now,
      title: 'Gidiş senesi',
    );
    if (picked == null || !mounted) return;
    final formatted = formatApiDate(picked);
    setState(() {
      _apiDate = formatted;
      _dateController.text = formatDisplayDateShort(formatted);
    });
  }

  Future<void> _pickWagonClass() async {
    final picked = await showWagonClassPickerSheet(
      context,
      selectedValue: _wagonClass,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _wagonClass = picked.value;
      _classController.text = picked.label;
    });
  }

  void _startAlert() {
    unawaited(_performStartAlert());
  }

  Future<void> _performStartAlert() async {
    FocusScope.of(context).unfocus();

    final resolvedSrc =
        resolveStationId(_originController.text) ?? _sourceId;
    final resolvedDst =
        resolveStationId(_destController.text) ?? _destId;

    if (resolvedSrc.isEmpty || resolvedDst.isEmpty) {
      showAppAlert(
        context,
        'Ugraýan we barýan stansiýalary saýlaň.',
        isError: true,
      );
      return;
    }
    if (resolvedSrc == resolvedDst) {
      showAppAlert(
        context,
        'Ugraýan we barýan stansiýalar tapawutly bolmaly.',
        isError: true,
      );
      return;
    }

    _sourceId = resolvedSrc;
    _destId = resolvedDst;
    _originController.text = stationNameForId(resolvedSrc);
    _destController.text = stationNameForId(resolvedDst);

    final request = MonitorStartRequest(
      source: resolvedSrc,
      destination: resolvedDst,
      date: _apiDate,
      adult: 1,
      child: 0,
      interval: 30,
      wagonClass: _wagonClass,
      fetchSeats: true,
    );

    final result =
        await ref.read(monitorNotifierProvider.notifier).startMonitor(request);
    if (!mounted) return;

    switch (result) {
      case Ok(:final value):
        final isCompleted = value.status == 'completed' ||
            ref.read(monitorNotifierProvider).totalAvailableSeats > 0;
        showAppAlert(
          context,
          isCompleted
              ? 'Bilet bar! ${stationNameForId(resolvedSrc)} → ${stationNameForId(resolvedDst)} üçin gözegçilik tamamlandy.'
              : 'Bilet gözegçiligi başlady: ${stationNameForId(resolvedSrc)} → ${stationNameForId(resolvedDst)}',
        );
      case Err(:final failure):
        showAppAlert(
          context,
          describeApiFailure(failure),
          isError: true,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final topInset = MediaQuery.viewPaddingOf(context).top;
    final topBarHeight = topInset + 56.0;
    ref.listen<MonitorState>(monitorNotifierProvider, (previous, next) {
      final triggeredByPoll = !(previous?.audioAlert ?? false) &&
          next.audioAlert &&
          !next.running &&
          (previous?.running ?? false);
      if (triggeredByPoll && context.mounted) {
        showAppAlert(
          context,
          'Bilet tapyldy! ${next.totalAvailableSeats} orun açyldy — gözegçilik tamamlandy.',
        );
      }
    });
    final monitor = ref.watch(monitorNotifierProvider);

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
            isMutating: monitor.isMutating,
            onSwap: _swapStations,
            onPickOrigin: () => unawaited(_pickStation(isOrigin: true)),
            onPickDest: () => unawaited(_pickStation(isOrigin: false)),
            onPickDate: () => unawaited(_pickDate()),
            onPickClass: () => unawaited(_pickWagonClass()),
            onStartAlert: _startAlert,
          ),
          const SizedBox(height: 20),
          _ActiveTrackersSection(
            monitor: monitor,
            onStopMonitor: () {
              unawaited(
                ref.read(monitorNotifierProvider.notifier).stopMonitor(),
              );
            },
            onViewTrains: () {
              ref.read(homeTabIndexProvider.notifier).selectTab(1);
            },
          ),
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
              context.l10n.t('home_greeting'),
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
    required this.isMutating,
    required this.onSwap,
    required this.onPickOrigin,
    required this.onPickDest,
    required this.onPickDate,
    required this.onPickClass,
    required this.onStartAlert,
  });

  final TextEditingController originController;
  final TextEditingController destController;
  final TextEditingController dateController;
  final TextEditingController classController;
  final bool isMutating;
  final VoidCallback onSwap;
  final VoidCallback onPickOrigin;
  final VoidCallback onPickDest;
  final VoidCallback onPickDate;
  final VoidCallback onPickClass;
  final VoidCallback onStartAlert;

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
            context.l10n.t('home_alert_title'),
            style: AppTextStyles.headlineTitleMd(color: palette.onSurface),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _HomeStationPill(
                  label: context.l10n.t('home_from'),
                  icon: Icons.trip_origin,
                  iconColor: palette.primary,
                  controller: originController,
                  onTap: onPickOrigin,
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: palette.surfaceContainerLowest,
                shape: CircleBorder(
                  side: BorderSide(color: palette.outlineVariant),
                ),
                child: InkWell(
                  onTap: onSwap,
                  customBorder: const CircleBorder(),
                  child: SizedBox(
                    width: 34,
                    height: 34,
                    child: Icon(
                      Icons.swap_horiz_rounded,
                      size: 18,
                      color: palette.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _HomeStationPill(
                  label: context.l10n.t('home_to'),
                  icon: Icons.location_on_outlined,
                  iconColor: palette.secondary,
                  controller: destController,
                  onTap: onPickDest,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 5,
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: dateController,
                  builder: (context, value, _) => GlassPickerField(
                    icon: Icons.calendar_month_rounded,
                    text: value.text,
                    onTap: onPickDate,
                    textStyle: AppTextStyles.bodyMd(
                      color: palette.onSurface,
                      tabular: true,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 7,
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: classController,
                  builder: (context, value, _) => GlassPickerField(
                    icon: wagonClassIcon(value.text),
                    text: value.text,
                    onTap: onPickClass,
                    textStyle: AppTextStyles.bodySm(color: palette.onSurface),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DecoratedBox(
            decoration: BoxDecoration(
              color: isMutating
                  ? palette.primary.withValues(alpha: 0.72)
                  : palette.primary,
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
                onTap: isMutating ? null : onStartAlert,
                borderRadius: BorderRadius.circular(AppRadii.full),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  child: isMutating
                      ? Center(
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: palette.onPrimary,
                            ),
                          ),
                        )
                      : Text(
                          context.l10n.t('home_start_alert'),
                          textAlign: TextAlign.center,
                          style: AppTextStyles.labelLg(
                            color: palette.onPrimary,
                          ),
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

class _HomeStationPill extends StatelessWidget {
  const _HomeStationPill({
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.controller,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color iconColor;
  final TextEditingController controller;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Material(
      color: palette.surfaceContainerLowest,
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 12, color: iconColor),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelSm(
                        color: palette.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: palette.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 3),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, _) => Text(
                  value.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.titleMd(color: palette.onSurface),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActiveTrackersSection extends StatelessWidget {
  const _ActiveTrackersSection({
    required this.monitor,
    required this.onStopMonitor,
    required this.onViewTrains,
  });

  final MonitorState monitor;
  final VoidCallback onStopMonitor;
  final VoidCallback onViewTrains;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final hasActivity = monitor.running ||
        monitor.lastStatus.isNotEmpty ||
        monitor.trains.isNotEmpty ||
        monitor.logs.isNotEmpty;

    final routeTitle =
        '${stationNameForId(monitor.source)} → ${stationNameForId(monitor.destination)} · ${formatDisplayDateShort(monitor.date)}';
    final classLabel =
        monitor.classFilter.isEmpty ? 'Islendik' : monitor.classFilter;
    final seatsCount = monitor.totalAvailableSeats;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.l10n.t('home_active_trackers'),
          style: AppTextStyles.headlineTitleMd(color: palette.onSurface),
        ),
        const SizedBox(height: 10),
        if (!hasActivity)
          AppLottieShowcaseCard(
            assetPath: AppAnimations.boardingPass,
            animationHeight: 165,
            fallbackIcon: Icons.confirmation_number_outlined,
            child: Text(
              context.l10n.t('home_no_trackers'),
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySm(
                color: palette.onSurfaceVariant,
              ),
            ),
          )
        else ...[
          _TrackerCard(
            routeTitle: routeTitle,
            wagonClass: '$classLabel · ${monitor.interval}s',
            isRunning: monitor.running,
            isSseConnected: monitor.isSseConnected,
            lastCheckTime: monitor.lastCheckTime,
            statusWidget: seatsCount > 0
                ? GestureDetector(
                    onTap: onViewTrains,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: palette.secondaryContainer,
                        borderRadius: BorderRadius.circular(AppRadii.full),
                      ),
                      child: Text(
                        '$seatsCount ýer açyldy! — Bilet al',
                        style: AppTextStyles.labelSm(
                          color: palette.onSecondaryContainer,
                          tabular: true,
                        ),
                      ),
                    ),
                  )
                : Text(
                    (monitor.running &&
                            (monitor.lastStatus.isEmpty ||
                                monitor.lastStatus
                                    .toLowerCase()
                                    .contains('tapylmady')))
                        ? 'Gözegçilikde...'
                        : (monitor.lastStatus.isNotEmpty
                            ? monitor.lastStatus
                            : (monitor.running
                                ? 'Gözegçilikde...'
                                : 'Tamamlandy')),
                    style: AppTextStyles.labelSm(
                      color: monitor.running
                          ? palette.secondary
                          : palette.onSurfaceVariant,
                      tabular: true,
                    ),
                  ),
            onStop: monitor.running ? onStopMonitor : null,
            onViewTrains: monitor.trains.isNotEmpty ? onViewTrains : null,
          ),
          if (monitor.logs.isNotEmpty) ...[
            const SizedBox(height: 10),
            GlassContainer(
              borderRadius: BorderRadius.circular(AppRadii.lg),
              backgroundColor: palette.glassPanelBg,
              borderColor: palette.glassPanelBorder,
              blurSigma: 20,
              boxShadow: [
                BoxShadow(
                  color: palette.cardShadowColor,
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Soňky ýazgylar',
                    style: AppTextStyles.labelSm(
                      color: palette.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final entry in monitor.logs.take(4))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        children: [
                          Text(
                            entry.time,
                            style: AppTextStyles.monoSm(
                              color: palette.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              entry.msg,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.bodySm(
                                color: entry.level == 'success'
                                    ? palette.secondary
                                    : (entry.level == 'error'
                                        ? palette.error
                                        : palette.onSurface),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _TrackerCard extends StatelessWidget {
  const _TrackerCard({
    required this.routeTitle,
    required this.wagonClass,
    required this.isRunning,
    required this.isSseConnected,
    required this.lastCheckTime,
    required this.statusWidget,
    this.onStop,
    this.onViewTrains,
  });

  final String routeTitle;
  final String wagonClass;
  final bool isRunning;
  final bool isSseConnected;
  final String lastCheckTime;
  final Widget statusWidget;
  final VoidCallback? onStop;
  final VoidCallback? onViewTrains;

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: palette.isDark
                      ? const Color.fromRGBO(16, 185, 129, 0.14)
                      : palette.surfaceContainerLow,
                  border: Border.all(
                    color: palette.glassPillBorder,
                    width: 0.8,
                  ),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: ClipOval(
                  child: AppLottie(
                    assetPath: AppAnimations.ticketBell,
                    size: 40,
                    repeat: isRunning,
                    fallbackIcon: Icons.train_outlined,
                  ),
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
                              decoration: BoxDecoration(
                                color: isRunning
                                    ? AppColors.emerald
                                    : palette.onSurfaceVariant,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isRunning
                                  ? (isSseConnected ? 'göni' : 'işleýär')
                                  : 'tamamlandy',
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
                          lastCheckTime.isNotEmpty
                              ? '$wagonClass · $lastCheckTime'
                              : wagonClass,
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
          if (onStop != null || onViewTrains != null) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (onViewTrains != null)
                  TextButton(
                    onPressed: onViewTrains,
                    child: const Text('Otlylary gör'),
                  ),
                if (onStop != null)
                  TextButton.icon(
                    onPressed: onStop,
                    icon: Icon(Icons.stop_circle_outlined,
                        size: 16, color: palette.error),
                    label: Text(
                      'Duruz',
                      style: AppTextStyles.labelSm(color: palette.error),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
