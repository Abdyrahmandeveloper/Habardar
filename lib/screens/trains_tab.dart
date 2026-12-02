import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
import 'seat_selection_screen.dart';

/// Trains search & live SSE results tab wired to `POST /api/monitor/start`,
/// `POST /api/monitor/stop`, and `GET /api/events`.
class TrainsTab extends ConsumerStatefulWidget {
  const TrainsTab({super.key});

  @override
  ConsumerState<TrainsTab> createState() => _TrainsTabState();
}

class _TrainsTabState extends ConsumerState<TrainsTab> {
  late final TextEditingController _originController;
  late final TextEditingController _destController;
  late final TextEditingController _dateController;
  late final FocusNode _originFocusNode;
  late final FocusNode _destFocusNode;

  bool _isOriginFocused = false;
  bool _isDestFocused = false;
  bool _isTodaySelected = true;
  bool _hasSearched = false;
  int _passengers = 1;

  String _sourceId = '17';
  String _destId = '49';
  late String _apiDate;

  @override
  void initState() {
    super.initState();
    final monitor = ref.read(monitorNotifierProvider);
    final clock = ref.read(clockProvider);
    final today = clock.now();
    final todayApi = formatApiDate(today);

    _sourceId = monitor.source.isNotEmpty ? monitor.source : '17';
    _destId = monitor.destination.isNotEmpty ? monitor.destination : '49';
    _apiDate = monitor.date.isNotEmpty ? monitor.date : todayApi;
    _isTodaySelected = _apiDate == todayApi;
    _hasSearched = monitor.running || monitor.trains.isNotEmpty;

    _originController = TextEditingController(
      text: stationNameForId(_sourceId),
    );
    _destController = TextEditingController(
      text: stationNameForId(_destId),
    );
    _dateController = TextEditingController(
      text: formatDisplayDateShort(_apiDate),
    );

    _originFocusNode = FocusNode()
      ..addListener(() {
        if (mounted && _isOriginFocused != _originFocusNode.hasFocus) {
          setState(() => _isOriginFocused = _originFocusNode.hasFocus);
        }
      });
    _destFocusNode = FocusNode()
      ..addListener(() {
        if (mounted && _isDestFocused != _destFocusNode.hasFocus) {
          setState(() => _isDestFocused = _destFocusNode.hasFocus);
        }
      });
  }

  @override
  void dispose() {
    _originController.dispose();
    _destController.dispose();
    _dateController.dispose();
    _originFocusNode.dispose();
    _destFocusNode.dispose();
    super.dispose();
  }

  void _swapStations() {
    final temp = _originController.text;
    _originController.text = _destController.text;
    _destController.text = temp;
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

  void _selectQuickDate({required bool isToday}) {
    final now = ref.read(clockProvider).now();
    final target = isToday ? now : now.add(const Duration(days: 1));
    final apiDate = formatApiDate(target);
    setState(() {
      _isTodaySelected = isToday;
      _apiDate = apiDate;
      _dateController.text = formatDisplayDateShort(apiDate);
    });
  }

  Future<void> _pickDate() async {
    final now = ref.read(clockProvider).now();
    final initial = tryParseApiDate(_apiDate) ?? now;
    final picked = await showTurkmenCalendarSheet(
      context,
      initialDate: initial.isBefore(now) ? now : initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 90)),
      today: now,
      title: 'Gidiş senesi',
    );
    if (picked == null || !mounted) return;
    final apiDate = formatApiDate(picked);
    final todayApi = formatApiDate(now);
    setState(() {
      _apiDate = apiDate;
      _isTodaySelected = apiDate == todayApi;
      _dateController.text = formatDisplayDateShort(apiDate);
    });
  }

  void _decrementPassengers() {
    if (_passengers > 1) {
      setState(() => _passengers--);
    }
  }

  void _incrementPassengers() {
    if (_passengers < 6) {
      setState(() => _passengers++);
    }
  }

  void _searchTrains() {
    unawaited(_performSearchTrains());
  }

  Future<void> _performSearchTrains() async {
    FocusScope.of(context).unfocus();

    final resolvedSrc =
        resolveStationId(_originController.text) ?? _sourceId;
    final resolvedDst =
        resolveStationId(_destController.text) ?? _destId;

    if (resolvedSrc == resolvedDst) {
      showAppAlert(
        context,
        'Ugraýan we barýan stansiýalar tapawutly bolmaly.',
        isError: true,
      );
      return;
    }

    setState(() {
      _hasSearched = true;
      _sourceId = resolvedSrc;
      _destId = resolvedDst;
      _originController.text = stationNameForId(resolvedSrc);
      _destController.text = stationNameForId(resolvedDst);
    });

    final request = MonitorStartRequest(
      source: resolvedSrc,
      destination: resolvedDst,
      date: _apiDate,
      adult: _passengers,
      child: 0,
      interval: 30,
      fetchSeats: true,
    );

    final result =
        await ref.read(monitorNotifierProvider.notifier).startMonitor(request);
    if (!mounted) return;

    if (result case Err(:final failure)) {
      showAppAlert(
        context,
        describeApiFailure(failure),
        isError: true,
      );
    }
  }

  String get _passengersLabel => '$_passengers uly';

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final topInset = MediaQuery.viewPaddingOf(context).top;
    final topBarHeight = topInset + 56.0;
    final monitor = ref.watch(monitorNotifierProvider);
    final showResults =
        _hasSearched || monitor.running || monitor.trains.isNotEmpty;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, topBarHeight + 8, 16, 96 + bottomInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Otly gözle',
            style: AppTextStyles.headlineLgMobile(color: palette.onSurface),
          ),
          const SizedBox(height: 12),
          _TrainSearchCard(
            originController: _originController,
            destController: _destController,
            dateController: _dateController,
            originFocusNode: _originFocusNode,
            destFocusNode: _destFocusNode,
            isOriginFocused: _isOriginFocused,
            isDestFocused: _isDestFocused,
            isTodaySelected: _isTodaySelected,
            isSearching: monitor.isMutating,
            passengersLabel: _passengersLabel,
            onSwap: _swapStations,
            onPickOrigin: () => unawaited(_pickStation(isOrigin: true)),
            onPickDest: () => unawaited(_pickStation(isOrigin: false)),
            onPickDate: () => unawaited(_pickDate()),
            onSelectToday: () => _selectQuickDate(isToday: true),
            onSelectTomorrow: () => _selectQuickDate(isToday: false),
            onDecrementPax: _decrementPassengers,
            onIncrementPax: _incrementPassengers,
            onSearch: _searchTrains,
          ),
          if (showResults) ...[
            const SizedBox(height: 16),
            _LiveMonitorBanner(
              monitor: monitor,
              onStop: () {
                unawaited(
                  ref.read(monitorNotifierProvider.notifier).stopMonitor(),
                );
              },
            ),
            const SizedBox(height: 14),
            _TrainResultsSection(
              origin: stationNameForId(monitor.source),
              destination: stationNameForId(monitor.destination),
              passengers: _passengers,
              trains: monitor.trains,
              isRunning: monitor.running,
              lastStatus: monitor.lastStatus,
            ),
          ],
        ],
      ),
    );
  }
}

class _LiveMonitorBanner extends StatelessWidget {
  const _LiveMonitorBanner({
    required this.monitor,
    required this.onStop,
  });

  final MonitorState monitor;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return GlassContainer(
      borderRadius: BorderRadius.circular(AppRadii.md),
      backgroundColor: palette.glassPanelBg,
      borderColor: monitor.running
          ? AppColors.emerald.withValues(alpha: 0.55)
          : palette.glassPanelBorder,
      blurSigma: 18,
      boxShadow: [
        BoxShadow(
          color: palette.cardShadowColor,
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ],
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color:
                  monitor.running ? AppColors.emerald : palette.onSurfaceVariant,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  monitor.lastStatus.isNotEmpty
                      ? monitor.lastStatus
                      : (monitor.running
                          ? 'Gözegçilik işjeň · ${monitor.interval}s'
                          : 'Gözegçilik duruzyldy'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelMd(color: palette.onSurface),
                ),
                if (monitor.lastCheckTime.isNotEmpty)
                  Text(
                    'Soňky barlag: ${monitor.lastCheckTime}'
                    '${monitor.isSseConnected ? ' · SSE janly' : ''}',
                    style: AppTextStyles.labelSm(
                      color: palette.onSurfaceVariant,
                      tabular: true,
                    ),
                  ),
              ],
            ),
          ),
          if (monitor.running)
            TextButton(
              onPressed: monitor.isMutating ? null : onStop,
              child: Text(
                'Duruz',
                style: AppTextStyles.labelSm(color: palette.error),
              ),
            ),
        ],
      ),
    );
  }
}

class _TrainSearchCard extends StatelessWidget {
  const _TrainSearchCard({
    required this.originController,
    required this.destController,
    required this.dateController,
    required this.originFocusNode,
    required this.destFocusNode,
    required this.isOriginFocused,
    required this.isDestFocused,
    required this.isTodaySelected,
    required this.isSearching,
    required this.passengersLabel,
    required this.onSwap,
    required this.onPickOrigin,
    required this.onPickDest,
    required this.onPickDate,
    required this.onSelectToday,
    required this.onSelectTomorrow,
    required this.onDecrementPax,
    required this.onIncrementPax,
    required this.onSearch,
  });

  final TextEditingController originController;
  final TextEditingController destController;
  final TextEditingController dateController;
  final FocusNode originFocusNode;
  final FocusNode destFocusNode;
  final bool isOriginFocused;
  final bool isDestFocused;
  final bool isTodaySelected;
  final bool isSearching;
  final String passengersLabel;
  final VoidCallback onSwap;
  final VoidCallback onPickOrigin;
  final VoidCallback onPickDest;
  final VoidCallback onPickDate;
  final VoidCallback onSelectToday;
  final VoidCallback onSelectTomorrow;
  final VoidCallback onDecrementPax;
  final VoidCallback onIncrementPax;
  final VoidCallback onSearch;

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
          Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _StationField(
                    label: 'Nireden',
                    icon: Icons.trip_origin,
                    iconColor: palette.onSurfaceVariant,
                    controller: originController,
                    focusNode: originFocusNode,
                    isFocused: isOriginFocused,
                    onPickTap: onPickOrigin,
                  ),
                  const SizedBox(height: 10),
                  _StationField(
                    label: 'Nirä',
                    icon: Icons.location_on_outlined,
                    iconColor: palette.secondary,
                    controller: destController,
                    focusNode: destFocusNode,
                    isFocused: isDestFocused,
                    onPickTap: onPickDest,
                  ),
                ],
              ),
              Positioned(
                right: 12,
                top: 0,
                bottom: 0,
                child: Center(
                  child: Material(
                    color: palette.surfaceContainerLowest,
                    shape: CircleBorder(
                      side: BorderSide(color: palette.outlineVariant),
                    ),
                    elevation: 1,
                    shadowColor: const Color.fromRGBO(0, 0, 0, 0.2),
                    child: InkWell(
                      onTap: onSwap,
                      customBorder: const CircleBorder(),
                      child: SizedBox(
                        width: 36,
                        height: 36,
                        child: Icon(
                          Icons.swap_vert,
                          size: 16,
                          color: palette.primary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Gidiş senesi',
                      style: AppTextStyles.labelSm(
                        color: palette.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: dateController,
                      builder: (context, value, _) => GlassPickerField(
                        icon: Icons.calendar_month_rounded,
                        text: value.text,
                        backgroundColor: palette.surfaceContainerLow,
                        onTap: onPickDate,
                        textStyle: AppTextStyles.bodyMd(
                          color: palette.onSurface,
                          tabular: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ýolagçylar',
                      style: AppTextStyles.labelSm(
                        color: palette.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: palette.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(AppRadii.md),
                        border: Border.all(color: palette.outlineVariant),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _StepperButton(
                            icon: Icons.remove,
                            onTap: onDecrementPax,
                          ),
                          Text(
                            passengersLabel,
                            style: AppTextStyles.labelMd(
                              color: palette.onSurface,
                            ).copyWith(
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          _StepperButton(
                            icon: Icons.add,
                            onTap: onIncrementPax,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _QuickDatePill(
                label: 'Şu gün',
                isSelected: isTodaySelected,
                onTap: onSelectToday,
              ),
              const SizedBox(width: 8),
              _QuickDatePill(
                label: 'Ertir',
                isSelected: !isTodaySelected,
                onTap: onSelectTomorrow,
              ),
            ],
          ),
          const SizedBox(height: 12),
          DecoratedBox(
            decoration: BoxDecoration(
              color: isSearching
                  ? AppColors.emerald.withValues(alpha: 0.72)
                  : AppColors.emerald,
              borderRadius: BorderRadius.circular(AppRadii.md),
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
              borderRadius: BorderRadius.circular(AppRadii.md),
              child: InkWell(
                onTap: isSearching ? null : onSearch,
                borderRadius: BorderRadius.circular(AppRadii.md),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (isSearching)
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.onEmerald,
                          ),
                        )
                      else ...[
                        const Icon(
                          Icons.search,
                          size: 16,
                          color: AppColors.onEmerald,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Otly gözle',
                          style: AppTextStyles.labelLg(),
                        ),
                      ],
                    ],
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

class _StationField extends StatelessWidget {
  const _StationField({
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.controller,
    required this.focusNode,
    required this.isFocused,
    required this.onPickTap,
  });

  final String label;
  final IconData icon;
  final Color iconColor;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isFocused;
  final VoidCallback onPickTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyles.labelSm(color: palette.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
        AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color: palette.surfaceContainerLow,
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: Border.all(
              color: isFocused ? palette.primary : palette.outlineVariant,
            ),
            boxShadow: isFocused
                ? [
                    BoxShadow(
                      color: palette.primary,
                      spreadRadius: 2,
                      blurRadius: 0,
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              GestureDetector(
                onTap: onPickTap,
                child: Padding(
                  padding: const EdgeInsets.only(left: 12, right: 8),
                  child: Icon(icon, size: 16, color: iconColor),
                ),
              ),
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  style: AppTextStyles.titleMd(color: palette.onSurface),
                  cursorColor: palette.primary,
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.fromLTRB(0, 10, 48, 10),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    required this.icon,
    required this.onTap,
  });

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: palette.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(AppRadii.sm),
          border: Border.all(color: palette.outlineVariant),
        ),
        alignment: Alignment.center,
        child: Icon(icon, size: 14, color: palette.onSurface),
      ),
    );
  }
}

class _QuickDatePill extends StatelessWidget {
  const _QuickDatePill({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? palette.primary : palette.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadii.full),
        ),
        child: Text(
          label,
          style: AppTextStyles.labelSm(
            color: isSelected ? palette.onPrimary : palette.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _TrainResultsSection extends StatelessWidget {
  const _TrainResultsSection({
    required this.origin,
    required this.destination,
    required this.passengers,
    required this.trains,
    required this.isRunning,
    required this.lastStatus,
  });

  final String origin;
  final String destination;
  final int passengers;
  final List<TrainSummary> trains;
  final bool isRunning;
  final String lastStatus;

  void _openSeatSelection(
    BuildContext context, {
    required TrainSummary train,
    required WagonSummary wagon,
  }) {
    final parsedPrice = double.tryParse(
          (wagon.price ?? '').replaceAll(',', '.').trim(),
        ) ??
        0;
    final cleanTrainCode =
        (train.train.isEmpty || train.train == '—') ? '' : train.train;
    final resolvedTitle = train.serviceType.isNotEmpty
        ? train.serviceType
        : 'Ýolagçy otly';
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SeatSelectionScreen(
            checkoutHref: wagon.href,
            trainCode: cleanTrainCode,
            trainName: resolvedTitle,
            routeSubtitle: '$origin → $destination · ${train.departure}',
            initialClass: wagon.type,
            initialPrice: parsedPrice,
            requiredPassengers: passengers,
          ),
        ),
      ),
    );
  }

  String _computeDuration(String dep, String arr) {
    final depParts = dep.split(':');
    final arrParts = arr.split(':');
    if (depParts.length != 2 || arrParts.length != 2) return '—';
    final dh = int.tryParse(depParts[0]);
    final dm = int.tryParse(depParts[1]);
    final ah = int.tryParse(arrParts[0]);
    final am = int.tryParse(arrParts[1]);
    if (dh == null || dm == null || ah == null || am == null) return '—';
    var mins = (ah * 60 + am) - (dh * 60 + dm);
    if (mins < 0) mins += 24 * 60;
    final h = mins ~/ 60;
    final m = mins % 60;
    return '$h sag $m min';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                '$origin → $destination',
                style: AppTextStyles.headlineTitleMd(color: palette.onSurface),
              ),
            ),
            Text(
              '${trains.length} otly',
              style: AppTextStyles.bodySm(
                color: palette.onSurfaceVariant,
                tabular: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (trains.isEmpty)
          AppLottieShowcaseCard(
            assetPath: isRunning
                ? AppAnimations.trainLoader
                : AppAnimations.emptyPlatform,
            animationHeight: 195,
            fallbackIcon: Icons.train_outlined,
            child: Text(
              lastStatus.isNotEmpty
                  ? lastStatus
                  : (isRunning
                      ? 'Elýeterli biletler barlanýar...'
                      : 'Bilet tapylmady'),
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMd(
                color: palette.onSurfaceVariant,
              ),
            ),
          )
        else
          for (var i = 0; i < trains.length; i++)
            Padding(
              padding: EdgeInsets.only(bottom: i < trains.length - 1 ? 12 : 0),
              child: _TrainResultCard(
                trainCode: (trains[i].train.isNotEmpty &&
                        trains[i].train != '—')
                    ? (trains[i].train.startsWith('№')
                        ? trains[i].train
                        : '№ ${trains[i].train}')
                    : '',
                isCodePrimary: i == 0,
                trainName: trains[i].serviceType.isNotEmpty
                    ? trains[i].serviceType
                    : 'Ýolagçy otly',
                badgeLabel: trains[i].wagons.any((w) => w.available > 0)
                    ? 'Elýeterli'
                    : 'Satyldy',
                isBadgeHighlight:
                    trains[i].wagons.any((w) => w.available > 0),
                departureTime: trains[i].departure,
                departureStation: origin,
                duration: _computeDuration(
                  trains[i].departure,
                  trains[i].arrival,
                ),
                arrivalTime: trains[i].arrival,
                arrivalStation: destination,
                classes: [
                  for (final wagon in trains[i].wagons)
                    _WagonClassItem(
                      wagonType: wagon.type,
                      name: wagon.type,
                      seatsText: wagon.available > 0
                          ? '${wagon.available} orun'
                          : 'Satyldy',
                      seatsColor: wagon.available > 0
                          ? palette.secondary
                          : palette.onSurfaceVariant,
                      price: wagon.available <= 0
                          ? '—'
                          : (wagon.price?.isNotEmpty == true
                              ? '${wagon.price} TMT'
                              : 'Saýla'),
                      style: wagon.available <= 0 || wagon.href.isEmpty
                          ? _WagonRowStyle.soldOut
                          : _WagonRowStyle.highlighted,
                      onTap: wagon.available > 0 && wagon.href.isNotEmpty
                          ? () => _openSeatSelection(
                                context,
                                train: trains[i],
                                wagon: wagon,
                              )
                          : null,
                    ),
                ],
              ),
            ),
      ],
    );
  }
}

enum _WagonRowStyle { highlighted, soldOut }

class _WagonClassItem {
  const _WagonClassItem({
    required this.wagonType,
    required this.name,
    required this.seatsText,
    required this.seatsColor,
    required this.price,
    required this.style,
    this.onTap,
  });

  final String wagonType;
  final String name;
  final String seatsText;
  final Color seatsColor;
  final String price;
  final _WagonRowStyle style;
  final VoidCallback? onTap;
}

class _TrainResultCard extends StatelessWidget {
  const _TrainResultCard({
    required this.trainCode,
    required this.isCodePrimary,
    required this.trainName,
    required this.badgeLabel,
    required this.isBadgeHighlight,
    required this.departureTime,
    required this.departureStation,
    required this.duration,
    required this.arrivalTime,
    required this.arrivalStation,
    required this.classes,
  });

  final String trainCode;
  final bool isCodePrimary;
  final String trainName;
  final String badgeLabel;
  final bool isBadgeHighlight;
  final String departureTime;
  final String departureStation;
  final String duration;
  final String arrivalTime;
  final String arrivalStation;
  final List<_WagonClassItem> classes;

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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    if (trainCode.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: isCodePrimary
                              ? palette.primary
                              : palette.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(AppRadii.sm),
                        ),
                        child: Text(
                          trainCode,
                          style: AppTextStyles.monoMd(
                            color: isCodePrimary
                                ? palette.onPrimary
                                : palette.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        trainName,
                        style: AppTextStyles.headlineTitleMd(
                          color: palette.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (isBadgeHighlight)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: palette.secondaryContainer,
                    borderRadius: BorderRadius.circular(AppRadii.full),
                  ),
                  child: Text(
                    badgeLabel,
                    style: AppTextStyles.labelSm(
                      color: palette.onSecondaryContainer,
                    ),
                  ),
                )
              else
                Text(
                  badgeLabel,
                  style: AppTextStyles.labelSm(color: palette.onSurfaceVariant),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      departureTime,
                      style: AppTextStyles.headlineLgMobile(
                        color: palette.onSurface,
                      ).copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      departureStation,
                      style: AppTextStyles.bodySm(
                        color: palette.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    children: [
                      Text(
                        duration,
                        style: AppTextStyles.labelSm(
                          color: palette.onSurfaceVariant,
                          tabular: true,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: palette.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                          Expanded(
                            child: SizedBox(
                              height: 1,
                              child: ColoredBox(color: palette.outlineVariant),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Icon(
                              Icons.train_outlined,
                              size: 16,
                              color: palette.primary,
                            ),
                          ),
                          Expanded(
                            child: SizedBox(
                              height: 1,
                              child: ColoredBox(color: palette.outlineVariant),
                            ),
                          ),
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: AppColors.emerald,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      arrivalTime,
                      style: AppTextStyles.headlineLgMobile(
                        color: palette.onSurface,
                      ).copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      arrivalStation,
                      textAlign: TextAlign.right,
                      style: AppTextStyles.bodySm(
                        color: palette.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: palette.surfaceContainer),
              ),
            ),
            padding: const EdgeInsets.only(top: 12),
            child: Column(
              children: List.generate(classes.length, (index) {
                final item = classes[index];
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: index < classes.length - 1 ? 8 : 0,
                  ),
                  child: _WagonClassRow(item: item),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _WagonClassRow extends StatelessWidget {
  const _WagonClassRow({required this.item});

  final _WagonClassItem item;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isHighlighted = item.style == _WagonRowStyle.highlighted;
    final isSoldOut = item.style == _WagonRowStyle.soldOut;

    final backgroundColor = isHighlighted
        ? palette.highlightedWagonBg
        : palette.surfaceContainerLow;
    final border = isHighlighted
        ? Border.all(color: AppColors.emerald, width: 2)
        : Border.all(color: palette.outlineVariant);

    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(AppRadii.md),
      child: InkWell(
        onTap: isSoldOut ? null : item.onTap,
        borderRadius: BorderRadius.circular(AppRadii.md),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: border,
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: isHighlighted
                      ? AppColors.emerald.withValues(alpha: 0.16)
                      : palette.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppRadii.sm),
                ),
                alignment: Alignment.center,
                child: Icon(
                  wagonClassIcon(item.wagonType),
                  size: 16,
                  color: isSoldOut
                      ? palette.onSurfaceVariant
                      : (isHighlighted
                          ? (palette.isDark
                              ? palette.secondary
                              : AppColors.emeraldDeep)
                          : palette.primary),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: isSoldOut
                    ? Text(
                        '${item.name} · ${item.seatsText}',
                        style: AppTextStyles.labelMd(
                          color: palette.onSurfaceVariant,
                        ),
                      )
                    : Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '${item.name} · ',
                              style: AppTextStyles.labelMd(
                                color: palette.onSurface,
                              ),
                            ),
                            TextSpan(
                              text: item.seatsText,
                              style: AppTextStyles.labelMd(
                                color: item.seatsColor,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
              const SizedBox(width: 8),
              Text(
                item.price,
                style: isSoldOut
                    ? AppTextStyles.labelMd(color: palette.onSurfaceVariant)
                    : AppTextStyles.titleMd(
                        color: palette.primary,
                        tabular: true,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
