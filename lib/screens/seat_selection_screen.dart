import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/api_models.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/app_lottie.dart';
import '../widgets/feedback_helpers.dart';
import '../widgets/liquid_glass.dart';
import 'passenger_screen.dart';

/// Wagon & live seat-map selection screen wired to `GET /api/checkout/seats?href=...`.
class SeatSelectionScreen extends ConsumerStatefulWidget {
  const SeatSelectionScreen({
    super.key,
    required this.checkoutHref,
    this.trainCode = '',
    this.trainName = '',
    this.routeSubtitle = '',
    this.initialClass = '',
    this.initialPrice = 0,
    this.requiredPassengers = 1,
  });

  final String checkoutHref;
  final String trainCode;
  final String trainName;
  final String routeSubtitle;
  final String initialClass;
  final double initialPrice;
  final int requiredPassengers;

  @override
  ConsumerState<SeatSelectionScreen> createState() =>
      _SeatSelectionScreenState();
}

class _SeatSelectionScreenState extends ConsumerState<SeatSelectionScreen> {
  int? _activeWagonId;
  bool _isProgrammaticScroll = false;
  bool _showEmptySelectionError = false;
  bool _showSeatLimitNotice = false;

  /// Selected `(wagon, seat)` pairs keyed by `seat.id` so every seat ID maps
  /// cleanly back to its `CheckoutWagon` for `POST /api/checkout/book`.
  final Map<int, ({CheckoutWagon wagon, SeatInfo seat})> _selectedSeats = {};

  late final ScrollController _feedScrollController;
  final GlobalKey _feedViewportKey = GlobalKey();
  final Map<int, GlobalKey> _wagonKeys = {};
  final Map<int, GlobalKey> _pillKeys = {};
  List<CheckoutWagon> _lastKnownWagons = const [];

  @override
  void initState() {
    super.initState();
    _feedScrollController = ScrollController()..addListener(_onFeedScroll);
  }

  @override
  void dispose() {
    _feedScrollController.removeListener(_onFeedScroll);
    _feedScrollController.dispose();
    super.dispose();
  }

  GlobalKey _wagonKeyFor(int wagonId) =>
      _wagonKeys.putIfAbsent(wagonId, GlobalKey.new);

  GlobalKey _pillKeyFor(int wagonId) =>
      _pillKeys.putIfAbsent(wagonId, GlobalKey.new);

  CheckoutWagon _resolveActiveWagon(List<CheckoutWagon> wagons) {
    if (_activeWagonId != null) {
      for (final w in wagons) {
        if (w.id == _activeWagonId) return w;
      }
    }
    for (final w in wagons) {
      if (!w.isFull) return w;
    }
    return wagons.first;
  }

  int get _maxSeats => widget.requiredPassengers < 1 ? 1 : widget.requiredPassengers;

  void _toggleSeat(CheckoutWagon wagon, SeatInfo seat) {
    if (!seat.available) return;
    setState(() {
      _showEmptySelectionError = false;
      _showSeatLimitNotice = false;
      if (_selectedSeats.containsKey(seat.id)) {
        _selectedSeats.remove(seat.id);
        return;
      }
      if (_maxSeats == 1) {
        // Single passenger: replacing keeps selection single-tap smooth.
        _selectedSeats.clear();
      } else if (_selectedSeats.length >= _maxSeats) {
        // Never allow more seats than passengers — the extras could not be
        // booked and would silently be dropped.
        _showSeatLimitNotice = true;
        return;
      }
      _selectedSeats[seat.id] = (wagon: wagon, seat: seat);
    });
  }

  void _scrollPillIntoView(int wagonId) {
    final pillContext = _pillKeys[wagonId]?.currentContext;
    if (pillContext != null) {
      unawaited(
        Scrollable.ensureVisible(
          pillContext,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
          alignment: 0.5,
        ),
      );
    }
  }

  Future<void> _selectWagonFromStrip(CheckoutWagon wagon) async {
    if (wagon.isFull) return;
    setState(() => _activeWagonId = wagon.id);
    _scrollPillIntoView(wagon.id);

    final targetContext = _wagonKeys[wagon.id]?.currentContext;
    if (targetContext == null) return;

    _isProgrammaticScroll = true;
    await Scrollable.ensureVisible(
      targetContext,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOut,
      alignment: 0.0,
    );
    if (mounted) {
      _isProgrammaticScroll = false;
    }
  }

  void _onFeedScroll() {
    if (_isProgrammaticScroll || !mounted || _lastKnownWagons.isEmpty) return;
    final viewportBox =
        _feedViewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (viewportBox == null || !viewportBox.hasSize) return;

    final viewportTop = viewportBox.localToGlobal(Offset.zero).dy;
    final triggerY = viewportTop + 48;

    var detectedId = _activeWagonId ?? _lastKnownWagons.first.id;
    for (final w in _lastKnownWagons) {
      if (w.isFull) continue;
      final ctx = _wagonKeys[w.id]?.currentContext;
      final box = ctx?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final top = box.localToGlobal(Offset.zero).dy;
      final bottom = top + box.size.height;
      if (top <= triggerY && bottom > triggerY) {
        detectedId = w.id;
        break;
      }
    }

    if (detectedId != _activeWagonId) {
      setState(() => _activeWagonId = detectedId);
      _scrollPillIntoView(detectedId);
    }
  }

  String _summarySeatsText(String classLabel) {
    if (_showSeatLimitNotice) {
      return 'Iň köp $_maxSeats orun saýlap bilersiňiz';
    }
    if (_showEmptySelectionError) {
      return 'Azyndan 1 orun saýlaň';
    }
    if (_selectedSeats.isEmpty) {
      return 'Saýlamak üçin ýaşyl orna basyň';
    }
    return _selectedSeats.values
        .map(
          (entry) =>
              'W${entry.wagon.number.padLeft(2, '0')}: ${entry.seat.label.padLeft(2, '0')}(${entry.seat.tierLabel})',
        )
        .join(' · ');
  }

  void _onContinue(CheckoutSeatsResponse data) {
    if (_selectedSeats.isEmpty) {
      setState(() => _showEmptySelectionError = true);
      return;
    }
    if (_selectedSeats.length > _maxSeats) {
      setState(() => _showSeatLimitNotice = true);
      return;
    }
    final primary = _selectedSeats.values.first;
    final extras = data.extras;
    final extrasTotal = extras.extrasTotal(
      beddingType: extras.beddingDefault,
      hasMediaWifi: extras.mediaWifiDefault,
      hasHygienicSupplies: extras.hygienicDefault,
    );
    final basePrice =
        data.basePrice > 0 ? data.basePrice : widget.initialPrice;

    final effectiveTrainCode = data.trainRunNumber.isNotEmpty
        ? data.trainRunNumber
        : widget.trainCode;

    final selectedSeats = _selectedSeats.values.toList(growable: false);
    final draft = CheckoutBookingDraft(
      checkoutHref: widget.checkoutHref,
      tripId: data.tripId,
      journeyId: data.journeyId,
      seats: [
        for (final entry in selectedSeats)
          BookingSeat(
            seatId: entry.seat.id,
            trainWagonId: entry.wagon.id,
            wagonTypeId: entry.wagon.wagonTypeId,
            wagonNumber: entry.wagon.number,
            seatLabel: entry.seat.label,
          ),
      ],
      wagonTypeTitle: primary.wagon.wagonTypeTitle,
      trainCode: effectiveTrainCode,
      beddingType: extras.beddingDefault,
      hasMediaWifi: extras.mediaWifiDefault,
      hasHygienicSupplies: extras.hygienicDefault,
      extrasTotalTmt: extrasTotal,
      basePriceTmt: basePrice,
      defaultPhone: data.defaultPhone,
      defaultEmail: data.defaultEmail,
      savedPassengers: data.savedPassengers,
    );

    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PassengerScreen(
            draft: draft,
            extras: extras,
            trainCode: effectiveTrainCode,
            wagonClass: primary.wagon.wagonTypeTitle.isNotEmpty
                ? primary.wagon.wagonTypeTitle
                : widget.initialClass,
            requiredPassengers: widget.requiredPassengers,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final seatsAsync = ref.watch(checkoutSeatsProvider(widget.checkoutHref));

    return Scaffold(
      backgroundColor: palette.surface,
      body: seatsAsync.when(
        loading: () => _SeatsLoadingView(
          trainCode: widget.trainCode,
          trainName: widget.trainName.isNotEmpty
              ? widget.trainName
              : 'Ýolagçy otly',
          routeSubtitle: widget.routeSubtitle,
          onBack: () => Navigator.of(context).pop(),
        ),
        error: (error, _) => _SeatsErrorView(
          trainCode: widget.trainCode,
          message: error.toString(),
          onBack: () => Navigator.of(context).pop(),
          onRetry: () =>
              ref.invalidate(checkoutSeatsProvider(widget.checkoutHref)),
        ),
        data: (data) {
          if (data.wagons.isEmpty) {
            return _SeatsErrorView(
              trainCode: widget.trainCode,
              message: 'Bu otly üçin elýeterli wagon tapylmady.',
              onBack: () => Navigator.of(context).pop(),
              onRetry: () =>
                  ref.invalidate(checkoutSeatsProvider(widget.checkoutHref)),
            );
          }

          _lastKnownWagons = data.wagons;
          final activeWagon = _resolveActiveWagon(data.wagons);
          final trainCode = data.trainRunNumber.isNotEmpty
              ? data.trainRunNumber
              : widget.trainCode;
          final trainName = widget.trainName.isNotEmpty
              ? widget.trainName
              : (data.serviceType.isNotEmpty
                  ? data.serviceType
                  : 'Ýolagçy otly');
          final routeSubtitle = data.source.isNotEmpty && data.destination.isNotEmpty
              ? '${data.source} → ${data.destination}'
              : widget.routeSubtitle;
          final classLabel = activeWagon.wagonTypeTitle.isNotEmpty
              ? activeWagon.wagonTypeTitle
              : widget.initialClass;

          final selectedCount = _selectedSeats.length;
          final basePrice =
              data.basePrice > 0 ? data.basePrice : widget.initialPrice;
          final extrasTotal = data.extras.extrasTotal(
            beddingType: data.extras.beddingDefault,
            hasMediaWifi: data.extras.mediaWifiDefault,
            hasHygienicSupplies: data.extras.hygienicDefault,
          );
          final totalWithExtras =
              (basePrice + extrasTotal) *
                  (selectedCount > 0 ? selectedCount : 1);

          return Stack(
            children: [
              const Positioned.fill(child: LiquidCanvasBackground()),
              SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    _UnifiedStickyHeader(
                      trainCode: trainCode,
                      trainName: trainName,
                      routeSubtitle: routeSubtitle,
                      classBadgeText: classLabel,
                      activeWagon: activeWagon,
                      wagons: data.wagons,
                      pillKeyBuilder: _pillKeyFor,
                      onBack: () => Navigator.of(context).pop(),
                      onSelectWagon: (w) =>
                          unawaited(_selectWagonFromStrip(w)),
                    ),
                    Expanded(
                      key: _feedViewportKey,
                      child: SingleChildScrollView(
                        controller: _feedScrollController,
                        padding: EdgeInsets.fromLTRB(
                          12,
                          4,
                          12,
                          144 + bottomInset,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: List.generate(data.wagons.length, (index) {
                            final wagon = data.wagons[index];
                            return Padding(
                              padding: EdgeInsets.only(
                                bottom:
                                    index < data.wagons.length - 1 ? 20 : 0,
                              ),
                              child: _WagonBlock(
                                key: _wagonKeyFor(wagon.id),
                                wagon: wagon,
                                selectedSeatIds: _selectedSeats.keys.toSet(),
                                onSeatTap: (seat) => _toggleSeat(wagon, seat),
                              ),
                            );
                          }),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 12 + bottomInset,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 448),
                    child: _BottomSeatCheckoutBar(
                      summarySeatsText: _summarySeatsText(classLabel),
                      summaryMetaText: selectedCount > 0
                          ? '$selectedCount orun saýlandy · $classLabel'
                          : 'Orun saýlanmady · $classLabel',
                      totalPriceText: selectedCount > 0
                          ? (basePrice > 0
                              ? '${formatTmtAmount(totalWithExtras)} TMT'
                              : '+$extrasTotal TMT goşmaça')
                          : (basePrice > 0
                              ? '${formatTmtAmount(basePrice)} TMT · ${data.totalAvailable} boş'
                              : '${data.totalAvailable} boş'),
                      onContinue: () => _onContinue(data),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SeatsLoadingView extends StatelessWidget {
  const _SeatsLoadingView({
    required this.trainCode,
    required this.trainName,
    required this.routeSubtitle,
    required this.onBack,
  });

  final String trainCode;
  final String trainName;
  final String routeSubtitle;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Stack(
      children: [
        const Positioned.fill(child: LiquidCanvasBackground()),
        SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: onBack,
                      icon: Icon(Icons.arrow_back, color: palette.onSurface),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            trainName,
                            style: AppTextStyles.headlineTitleMd(
                              color: palette.onSurface,
                            ),
                          ),
                          if (routeSubtitle.isNotEmpty)
                            Text(
                              routeSubtitle,
                              style: AppTextStyles.bodySm(
                                color: palette.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: AppLottieShowcaseCard(
                      assetPath: AppAnimations.ticketScanLoader,
                      animationHeight: 195,
                      fallbackIcon: Icons.event_seat_outlined,
                      child: Text(
                        'Orun kartasy ýüklenýär...',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodyMd(
                          color: palette.onSurface,
                        ),
                      ),
                    ),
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

class _SeatsErrorView extends StatelessWidget {
  const _SeatsErrorView({
    required this.trainCode,
    required this.message,
    required this.onBack,
    required this.onRetry,
  });

  final String trainCode;
  final String message;
  final VoidCallback onBack;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Stack(
      children: [
        const Positioned.fill(child: LiquidCanvasBackground()),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    onPressed: onBack,
                    icon: Icon(Icons.arrow_back, color: palette.onSurface),
                  ),
                ),
                const Spacer(),
                AppLottieShowcaseCard(
                  assetPath: AppAnimations.brokenWifi,
                  animationHeight: 190,
                  borderColor: palette.error.withValues(alpha: 0.45),
                  fallbackIcon: Icons.error_outline,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodyMd(
                          color: palette.onSurface,
                        ),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: onRetry,
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Gaýtadan synanyş'),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _UnifiedStickyHeader extends StatelessWidget {
  const _UnifiedStickyHeader({
    required this.trainCode,
    required this.trainName,
    required this.routeSubtitle,
    required this.classBadgeText,
    required this.activeWagon,
    required this.wagons,
    required this.pillKeyBuilder,
    required this.onBack,
    required this.onSelectWagon,
  });

  final String trainCode;
  final String trainName;
  final String routeSubtitle;
  final String classBadgeText;
  final CheckoutWagon activeWagon;
  final List<CheckoutWagon> wagons;
  final GlobalKey Function(int wagonId) pillKeyBuilder;
  final VoidCallback onBack;
  final ValueChanged<CheckoutWagon> onSelectWagon;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: GlassContainer(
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
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                GestureDetector(
                  onTap: onBack,
                  behavior: HitTestBehavior.opaque,
                  child: Semantics(
                    button: true,
                    label: 'Otlylara gaýt',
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
                      padding: const EdgeInsets.all(10),
                      child: Icon(
                        Icons.arrow_back,
                        size: 16,
                        color: palette.onSurface,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (trainCode.isNotEmpty && trainCode != '—') ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: palette.primary,
                                borderRadius: BorderRadius.circular(AppRadii.sm),
                              ),
                              child: Text(
                                trainCode.startsWith('№')
                                    ? trainCode
                                    : '№ $trainCode',
                                style: AppTextStyles.monoSm(
                                  color: palette.onPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Expanded(
                            child: Text(
                              trainName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.headlineTitleMd(
                                color: palette.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        routeSubtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySm(
                          color: palette.onSurfaceVariant,
                          tabular: true,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: palette.secondaryContainer,
                    borderRadius: BorderRadius.circular(AppRadii.full),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        wagonClassIcon(classBadgeText),
                        size: 14,
                        color: palette.onSecondaryContainer,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        classBadgeText,
                        style: AppTextStyles.labelSm(
                          color: palette.onSecondaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: palette.surfaceContainer),
                ),
              ),
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Wagon saýlaň',
                        style: AppTextStyles.labelLg(color: palette.onSurface),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Wagon ${activeWagon.number} · ${activeWagon.availableCount} boş · ${activeWagon.totalSeats} orun',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.labelSm(
                            color: palette.secondary,
                            tabular: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Row(
                      children: List.generate(wagons.length, (index) {
                        final wagon = wagons[index];
                        final isActive = wagon.id == activeWagon.id;
                        return Padding(
                          padding: EdgeInsets.only(
                            right: index < wagons.length - 1 ? 6 : 0,
                          ),
                          child: _WagonStripPill(
                            key: pillKeyBuilder(wagon.id),
                            wagon: wagon,
                            isActive: isActive,
                            onTap: () => onSelectWagon(wagon),
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: palette.surfaceContainer),
                ),
              ),
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      _LegendItem(
                        label: 'Boş',
                        box: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: palette.secondaryContainer,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: AppColors.emerald,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      _LegendItem(
                        label: 'Alnan',
                        box: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: palette.surfaceContainer,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: palette.outlineVariant),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      _LegendItem(
                        label: 'Saýlanan',
                        box: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: palette.primary,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '1 gat · 2 gat · 3 gat',
                    style: AppTextStyles.monoSm(
                      color: palette.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WagonStripPill extends StatelessWidget {
  const _WagonStripPill({
    super.key,
    required this.wagon,
    required this.isActive,
    required this.onTap,
  });

  final CheckoutWagon wagon;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isFull = wagon.isFull;
    final statusText = isFull ? 'Doly' : '${wagon.availableCount}';
    final label = 'Wagon ${wagon.number.padLeft(2, '0')}';

    if (isFull) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: palette.surfaceContainer,
          borderRadius: BorderRadius.circular(AppRadii.full),
          border: Border.all(color: palette.outlineVariant),
        ),
        child: Text(
          '$label · $statusText',
          style: AppTextStyles.labelSm(
            color: palette.onSurfaceVariant,
            tabular: true,
          ),
        ),
      );
    }

    if (isActive) {
      return GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: palette.primary,
            borderRadius: BorderRadius.circular(AppRadii.full),
          ),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$label · ',
                  style: AppTextStyles.labelSm(
                    color: palette.onPrimary,
                    tabular: true,
                  ),
                ),
                TextSpan(
                  text: statusText,
                  style: AppTextStyles.labelSm(
                    color: palette.isDark
                        ? AppColors.emerald
                        : AppColors.emeraldContainer,
                    tabular: true,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '$label · ',
                style: AppTextStyles.labelSm(
                  color: palette.onSurface,
                  tabular: true,
                ),
              ),
              TextSpan(
                text: statusText,
                style: AppTextStyles.labelSm(
                  color: palette.secondary,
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

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.label, required this.box});

  final String label;
  final Widget box;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        box,
        const SizedBox(width: 4),
        Text(
          label,
          style: AppTextStyles.labelSm(color: palette.onSurfaceVariant),
        ),
      ],
    );
  }
}

/// Groups wagon seats into compartment sections ordered sequentially by seat
/// number (`01..06` for 3-tier Plaskart, `01..04` for 2-tier Kupe, `01..02` for VIP).
List<List<SeatInfo>> groupSeatsIntoCompartments(List<SeatInfo> seats) {
  if (seats.isEmpty) return const [];
  final ordered = List<SeatInfo>.from(seats)
    ..sort((a, b) => a.numericLabel.compareTo(b.numericLabel));

  final hasTier3 = ordered.any((s) => s.level.trim() == '3');
  final hasTier2 = ordered.any((s) => s.level.trim() == '2');
  final perCompartment = hasTier3 ? 6 : (hasTier2 ? 4 : 2);

  final compartments = <List<SeatInfo>>[];
  for (var i = 0; i < ordered.length; i += perCompartment) {
    final end = (i + perCompartment < ordered.length)
        ? i + perCompartment
        : ordered.length;
    compartments.add(ordered.sublist(i, end));
  }
  return compartments;
}

class _WagonBlock extends StatelessWidget {
  const _WagonBlock({
    super.key,
    required this.wagon,
    required this.selectedSeatIds,
    required this.onSeatTap,
  });

  final CheckoutWagon wagon;
  final Set<int> selectedSeatIds;
  final ValueChanged<SeatInfo> onSeatTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isFull = wagon.isFull;
    final wagonNumber = wagon.number.padLeft(2, '0');
    final compartments = groupSeatsIntoCompartments(wagon.seats);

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
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: palette.surfaceContainer),
              ),
            ),
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: palette.primary,
                          borderRadius: BorderRadius.circular(AppRadii.sm),
                        ),
                        child: Text(
                          'WAGON $wagonNumber',
                          style: AppTextStyles.monoMd(color: palette.onPrimary),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '${wagon.wagonTypeTitle} · ${wagon.totalSeats} orun',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.headlineTitleMd(
                            color: palette.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: isFull
                        ? palette.surfaceContainer
                        : palette.secondaryContainer,
                    borderRadius: BorderRadius.circular(AppRadii.full),
                  ),
                  child: Text(
                    isFull ? 'Doly' : '${wagon.availableCount} boş',
                    style: AppTextStyles.labelSm(
                      color: isFull
                          ? palette.onSurfaceVariant
                          : palette.onSecondaryContainer,
                      tabular: true,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (isFull || compartments.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
              decoration: BoxDecoration(
                color: palette.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppRadii.md),
              ),
              alignment: Alignment.center,
              child: Text(
                'Wagon $wagonNumber doly — boş orun ýok.',
                style: AppTextStyles.bodySm(color: palette.onSurfaceVariant),
              ),
            )
          else ...[
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 28,
                    child: _DashedBorderContainer(
                      borderRadius: AppRadii.md,
                      borderColor: palette.outlineVariant,
                      backgroundColor:
                          palette.surfaceContainerLow.withValues(alpha: 0.70),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: List.generate(3, (_) {
                          return RotatedBox(
                            quarterTurns: 1,
                            child: Text(
                              'Geçelge',
                              style: AppTextStyles.labelSm(
                                color: palette.onSurfaceVariant,
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      children: List.generate(compartments.length, (secIndex) {
                        final group = compartments[secIndex];
                        final splitAt = (group.length / 2).ceil();
                        final topSeats = group.sublist(0, splitAt);
                        final bottomSeats = group.sublist(splitAt);
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: secIndex < compartments.length - 1 ? 6 : 0,
                          ),
                          child: _CompartmentCard(
                            topSeats: topSeats,
                            bottomSeats: bottomSeats,
                            selectedSeatIds: selectedSeatIds,
                            onSeatTap: onSeatTap,
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            _DashedBorderContainer(
              borderRadius: AppRadii.sm,
              borderColor: palette.outlineVariant,
              backgroundColor: palette.surfaceContainerLow,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.wc,
                        size: 14,
                        color: palette.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Tuwalet',
                        style: AppTextStyles.labelSm(
                          color: palette.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'Wagon $wagonNumber',
                    style: AppTextStyles.labelSm(
                      color: palette.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CompartmentCard extends StatelessWidget {
  const _CompartmentCard({
    required this.topSeats,
    required this.bottomSeats,
    required this.selectedSeatIds,
    required this.onSeatTap,
  });

  final List<SeatInfo> topSeats;
  final List<SeatInfo> bottomSeats;
  final Set<int> selectedSeatIds;
  final ValueChanged<SeatInfo> onSeatTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    const cardRadius = BorderRadius.only(
      topLeft: Radius.circular(AppRadii.sm),
      bottomLeft: Radius.circular(AppRadii.sm),
      topRight: Radius.circular(AppRadii.md),
      bottomRight: Radius.circular(AppRadii.md),
    );

    return Stack(
      children: [
        Container(
          decoration: BoxDecoration(
            color: palette.surfaceContainerLowest.withValues(alpha: 0.90),
            borderRadius: cardRadius,
            border: Border.all(color: palette.outlineVariant),
          ),
          padding: const EdgeInsets.fromLTRB(24, 6, 8, 6),
          child: Column(
            children: [
              if (topSeats.isNotEmpty)
                _SeatRow(
                  seats: topSeats,
                  selectedSeatIds: selectedSeatIds,
                  onSeatTap: onSeatTap,
                ),
              if (topSeats.isNotEmpty && bottomSeats.isNotEmpty)
                const SizedBox(height: 4),
              if (bottomSeats.isNotEmpty)
                _SeatRow(
                  seats: bottomSeats,
                  selectedSeatIds: selectedSeatIds,
                  onSeatTap: onSeatTap,
                ),
            ],
          ),
        ),
        Positioned(
          right: 0,
          top: 0,
          bottom: 0,
          width: 4,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.emerald.withValues(alpha: 0.40),
              borderRadius: const BorderRadius.only(
                topRight: Radius.circular(AppRadii.md),
                bottomRight: Radius.circular(AppRadii.md),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          child: Center(
            child: Container(
              width: 20,
              height: 24,
              decoration: BoxDecoration(
                color: palette.surfaceContainerLow,
                borderRadius: const BorderRadius.only(
                  topRight: Radius.circular(AppRadii.sm),
                  bottomRight: Radius.circular(AppRadii.sm),
                ),
                border: Border.all(color: palette.outlineVariant),
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.arrow_forward,
                size: 13,
                color: palette.primary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SeatRow extends StatelessWidget {
  const _SeatRow({
    required this.seats,
    required this.selectedSeatIds,
    required this.onSeatTap,
  });

  final List<SeatInfo> seats;
  final Set<int> selectedSeatIds;
  final ValueChanged<SeatInfo> onSeatTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(seats.length, (index) {
        final seat = seats[index];
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: index < seats.length - 1 ? 4 : 0),
            child: _SeatButton(
              seat: seat,
              isSelected: selectedSeatIds.contains(seat.id),
              onTap: () => onSeatTap(seat),
            ),
          ),
        );
      }),
    );
  }
}

class _SeatButton extends StatelessWidget {
  const _SeatButton({
    required this.seat,
    required this.isSelected,
    required this.onTap,
  });

  final SeatInfo seat;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final numStr = seat.label.padLeft(2, '0');
    final isOccupied = !seat.available;

    final Color backgroundColor;
    final Color textColor;
    final Border? border;
    final List<BoxShadow>? shadow;

    if (isOccupied) {
      backgroundColor = palette.surfaceContainer;
      textColor = palette.onSurfaceVariant;
      border = Border.all(color: palette.outlineVariant);
      shadow = null;
    } else if (isSelected) {
      backgroundColor = palette.primary;
      textColor = palette.onPrimary;
      border = null;
      shadow = const [
        BoxShadow(
          color: Color.fromRGBO(0, 0, 0, 0.06),
          blurRadius: 2,
          offset: Offset(0, 1),
        ),
      ];
    } else {
      backgroundColor = palette.isDark
          ? AppColors.darkSecondaryContainer.withValues(alpha: 0.45)
          : AppColors.emeraldContainer.withValues(alpha: 0.45);
      textColor = palette.onSecondaryContainer;
      border = Border.all(color: AppColors.emerald, width: 2);
      shadow = null;
    }

    return GestureDetector(
      onTap: isOccupied ? null : onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(AppRadii.sm),
          border: border,
          boxShadow: shadow,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              numStr,
              style: AppTextStyles.monoMd(color: textColor),
            ),
            const SizedBox(width: 2),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  seat.tierLabel,
                  style: AppTextStyles.labelSm(color: textColor),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedBorderContainer extends StatelessWidget {
  const _DashedBorderContainer({
    required this.borderRadius,
    required this.borderColor,
    required this.backgroundColor,
    required this.child,
    this.padding,
  });

  final double borderRadius;
  final Color borderColor;
  final Color backgroundColor;
  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedRRectPainter(
        radius: borderRadius,
        color: borderColor,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Container(
          color: backgroundColor,
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter({required this.radius, required this.color});

  final double radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);

    const dashLength = 4.0;
    const gapLength = 3.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + dashLength).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashLength + gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) =>
      oldDelegate.radius != radius || oldDelegate.color != color;
}

class _BottomSeatCheckoutBar extends StatelessWidget {
  const _BottomSeatCheckoutBar({
    required this.summarySeatsText,
    required this.summaryMetaText,
    required this.totalPriceText,
    required this.onContinue,
  });

  final String summarySeatsText;
  final String summaryMetaText;
  final String totalPriceText;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return GlassContainer(
      borderRadius: BorderRadius.circular(AppRadii.xl),
      backgroundColor: palette.floatingNavBg,
      borderColor: palette.floatingNavBorder,
      blurSigma: 24,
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      summarySeatsText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleMd(
                        color: palette.onSurface,
                        tabular: true,
                      ),
                    ),
                    Text(
                      summaryMetaText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySm(
                        color: palette.onSurfaceVariant,
                        tabular: true,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                totalPriceText,
                style: AppTextStyles.headlineTitleLg(color: palette.primary),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.emerald,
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
                onTap: onContinue,
                borderRadius: BorderRadius.circular(AppRadii.md),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          'Ýolagçy maglumatlaryna geç',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.labelLg(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.arrow_forward,
                        size: 16,
                        color: AppColors.onEmerald,
                      ),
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
