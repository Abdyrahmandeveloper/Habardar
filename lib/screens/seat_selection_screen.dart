import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/liquid_glass.dart';

class _WagonData {
  const _WagonData({
    required this.id,
    required this.label,
    required this.occupied,
  });

  final int id;
  final String label;
  final Set<int> occupied;

  int get freeCount => 60 - occupied.length;
  bool get isFull => freeCount == 0;
}

/// Wagon & 60-seat selection screen faithfully matching
/// `demir_ol_seat_selection.html` with full light & dark mode support.
class SeatSelectionScreen extends StatefulWidget {
  const SeatSelectionScreen({
    super.key,
    this.trainCode = '062Ş',
    this.trainName = 'Hazar Express',
    this.routeSubtitle = 'Aşgabat → Türkmenbaşy · 19:45',
    this.initialClass = 'kupe',
  });

  final String trainCode;
  final String trainName;
  final String routeSubtitle;
  final String initialClass;

  @override
  State<SeatSelectionScreen> createState() => _SeatSelectionScreenState();
}

class _SeatSelectionScreenState extends State<SeatSelectionScreen> {
  static final List<_WagonData> _wagons = [
    _WagonData(
      id: 1,
      label: 'Wagon 01',
      occupied: {
        1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,
        15, 16, 17, 18, 19, 20, 21, 22,
        25, 26, 27, 28, 29, 30, 31, 32,
        35, 36, 37, 38,
        41, 42, 43, 44, 45, 46,
        49, 50, 51, 52,
      },
    ),
    _WagonData(
      id: 2,
      label: 'Wagon 02',
      occupied: {
        1, 2, 3, 4, 5, 6,
        9, 10, 11, 12, 13, 14,
        17, 18,
        21, 22, 23, 24,
        27, 28, 29, 30,
        33, 34,
        37, 38, 39, 40,
        43, 44, 45, 46,
        49, 50,
        53, 54, 55, 56, 57, 58, 59, 60,
      },
    ),
    _WagonData(
      id: 3,
      label: 'Wagon 03',
      occupied: {
        for (int i = 1; i <= 52; i++) i,
        55,
        56,
      },
    ),
    _WagonData(
      id: 4,
      label: 'Wagon 04',
      occupied: {for (int i = 1; i <= 56; i++) i},
    ),
    _WagonData(
      id: 5,
      label: 'Wagon 05',
      occupied: {
        1, 2, 5, 6, 9, 10, 13, 14, 17, 18,
        21, 22, 25, 26, 29, 30, 33, 34, 37, 38,
        41, 42, 45, 46, 49, 50, 53, 54, 57, 58,
      },
    ),
    _WagonData(
      id: 6,
      label: 'Wagon 06',
      occupied: {for (int i = 1; i <= 60; i++) i},
    ),
  ];

  late String _currentClass;
  int _activeWagonId = 1;
  bool _isProgrammaticScroll = false;
  bool _showEmptySelectionError = false;

  late final Map<int, Set<int>> _selectedByWagon;
  late final ScrollController _feedScrollController;
  final GlobalKey _feedViewportKey = GlobalKey();
  late final Map<int, GlobalKey> _wagonKeys;
  late final Map<int, GlobalKey> _pillKeys;

  @override
  void initState() {
    super.initState();
    _currentClass =
        widget.initialClass.toLowerCase() == 'platskart' ? 'platskart' : 'kupe';
    _selectedByWagon = {
      1: {13, 14},
      2: <int>{},
      3: <int>{},
      4: <int>{},
      5: <int>{},
      6: <int>{},
    };
    _wagonKeys = {for (final w in _wagons) w.id: GlobalKey()};
    _pillKeys = {for (final w in _wagons) w.id: GlobalKey()};
    _feedScrollController = ScrollController()..addListener(_onFeedScroll);
  }

  @override
  void dispose() {
    _feedScrollController.removeListener(_onFeedScroll);
    _feedScrollController.dispose();
    super.dispose();
  }

  String get _classLabel => _currentClass == 'kupe' ? 'Kupe' : 'Platskart';
  int get _classPrice => _currentClass == 'kupe' ? 85 : 45;

  String _tierLabel(int seatNum) {
    final pos = ((seatNum - 1) % 6) + 1;
    if (pos == 1 || pos == 2) return '1 gat';
    if (pos == 3 || pos == 4) return '2 gat';
    return '3 gat';
  }

  _WagonData get _activeWagon =>
      _wagons.firstWhere((w) => w.id == _activeWagonId);

  int get _totalSelectedCount {
    var count = 0;
    for (final set in _selectedByWagon.values) {
      count += set.length;
    }
    return count;
  }

  String get _summarySeatsText {
    if (_showEmptySelectionError) {
      return 'Please select at least 1 seat';
    }
    final selections = <String>[];
    for (final w in _wagons) {
      final arr = _selectedByWagon[w.id]!.toList()..sort();
      if (arr.isNotEmpty) {
        final formatted = arr
            .map(
              (n) => '${n.toString().padLeft(2, '0')}(${_tierLabel(n)})',
            )
            .join(', ');
        selections.add('W${w.id.toString().padLeft(2, '0')}: $formatted');
      }
    }
    if (selections.isEmpty) {
      return 'Tap any green seat to select';
    }
    return selections.join(' · ');
  }

  void _toggleClass() {
    setState(() {
      _currentClass = _currentClass == 'kupe' ? 'platskart' : 'kupe';
    });
  }

  void _toggleSeat(int wagonId, int seatNum) {
    setState(() {
      _showEmptySelectionError = false;
      final selectedSet = _selectedByWagon[wagonId]!;
      if (selectedSet.contains(seatNum)) {
        selectedSet.remove(seatNum);
      } else {
        selectedSet.add(seatNum);
      }
    });
  }

  void _scrollPillIntoView(int wagonId) {
    final pillContext = _pillKeys[wagonId]?.currentContext;
    if (pillContext != null) {
      Scrollable.ensureVisible(
        pillContext,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        alignment: 0.5,
      );
    }
  }

  Future<void> _selectWagonFromStrip(_WagonData wagon) async {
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
    if (_isProgrammaticScroll || !mounted) return;
    final viewportBox =
        _feedViewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (viewportBox == null || !viewportBox.hasSize) return;

    final viewportTop = viewportBox.localToGlobal(Offset.zero).dy;
    final triggerY = viewportTop + 48;

    var detectedId = _activeWagonId;
    for (final w in _wagons) {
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

  void _onContinue() {
    if (_totalSelectedCount == 0) {
      setState(() => _showEmptySelectionError = true);
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final selectedCount = _totalSelectedCount;
    final totalPrice = selectedCount * _classPrice;

    return Scaffold(
      backgroundColor: palette.surface,
      body: Stack(
        children: [
          const Positioned.fill(child: LiquidCanvasBackground()),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                _UnifiedStickyHeader(
                  trainCode: widget.trainCode,
                  trainName: widget.trainName,
                  routeSubtitle: widget.routeSubtitle,
                  classBadgeText: '$_classLabel · $_classPrice TMT',
                  activeWagon: _activeWagon,
                  wagons: _wagons,
                  pillKeys: _pillKeys,
                  onBack: () => Navigator.of(context).pop(),
                  onToggleClass: _toggleClass,
                  onSelectWagon: _selectWagonFromStrip,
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
                      children: List.generate(_wagons.length, (index) {
                        final wagon = _wagons[index];
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: index < _wagons.length - 1 ? 20 : 0,
                          ),
                          child: _WagonBlock(
                            key: _wagonKeys[wagon.id],
                            wagon: wagon,
                            classLabel: _classLabel,
                            selectedSeats: _selectedByWagon[wagon.id]!,
                            tierLabelBuilder: _tierLabel,
                            onSeatTap: (seatNum) =>
                                _toggleSeat(wagon.id, seatNum),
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
                  summarySeatsText: _summarySeatsText,
                  summaryMetaText: selectedCount > 0
                      ? '$selectedCount ${selectedCount == 1 ? 'seat' : 'seats'} selected · $_classLabel'
                      : 'No seats selected · $_classLabel',
                  totalPriceText: '$totalPrice TMT',
                  onContinue: _onContinue,
                ),
              ),
            ),
          ),
        ],
      ),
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
    required this.pillKeys,
    required this.onBack,
    required this.onToggleClass,
    required this.onSelectWagon,
  });

  final String trainCode;
  final String trainName;
  final String routeSubtitle;
  final String classBadgeText;
  final _WagonData activeWagon;
  final List<_WagonData> wagons;
  final Map<int, GlobalKey> pillKeys;
  final VoidCallback onBack;
  final VoidCallback onToggleClass;
  final ValueChanged<_WagonData> onSelectWagon;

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
            // Row 1: Back + Train Info + Class Toggle
            Row(
              children: [
                GestureDetector(
                  onTap: onBack,
                  behavior: HitTestBehavior.opaque,
                  child: Semantics(
                    button: true,
                    label: 'Back to trains',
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
                              trainCode,
                              style: AppTextStyles.monoSm(
                                color: palette.onPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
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
                GestureDetector(
                  onTap: onToggleClass,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: palette.secondaryContainer,
                      borderRadius: BorderRadius.circular(AppRadii.full),
                    ),
                    child: Text(
                      classBadgeText,
                      style: AppTextStyles.labelSm(
                        color: palette.onSecondaryContainer,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            // Row 2: Select Wagon Header + Horizontal Auto-Syncing Strip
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
                        'Select Wagon',
                        style: AppTextStyles.labelLg(color: palette.onSurface),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '${activeWagon.label} · ${activeWagon.freeCount} free · 60 seats',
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
                            key: pillKeys[wagon.id],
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
            // Row 3: Compact Legend & 3-Tier Key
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
                        label: 'Free',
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
                        label: 'Taken',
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
                        label: 'Yours',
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

  final _WagonData wagon;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isFull = wagon.isFull;
    final statusText = isFull ? 'Full' : '${wagon.freeCount}';

    if (isFull) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: palette.surfaceContainer,
          borderRadius: BorderRadius.circular(AppRadii.full),
          border: Border.all(color: palette.outlineVariant),
        ),
        child: Text(
          '${wagon.label} · $statusText',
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
            boxShadow: const [
              BoxShadow(
                color: Color.fromRGBO(0, 0, 0, 0.05),
                blurRadius: 2,
                offset: Offset(0, 1),
              ),
            ],
          ),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${wagon.label} · ',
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
                text: '${wagon.label} · ',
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
  const _LegendItem({
    required this.label,
    required this.box,
  });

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

class _WagonBlock extends StatelessWidget {
  const _WagonBlock({
    super.key,
    required this.wagon,
    required this.classLabel,
    required this.selectedSeats,
    required this.tierLabelBuilder,
    required this.onSeatTap,
  });

  final _WagonData wagon;
  final String classLabel;
  final Set<int> selectedSeats;
  final String Function(int) tierLabelBuilder;
  final ValueChanged<int> onSeatTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isFull = wagon.isFull;
    final wagonNumber = wagon.id.toString().padLeft(2, '0');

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
                          '$classLabel · 60 Seats',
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
                    isFull ? 'Full' : '${wagon.freeCount} free',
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
          if (isFull)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
              decoration: BoxDecoration(
                color: palette.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppRadii.md),
              ),
              alignment: Alignment.center,
              child: Text(
                '${wagon.label} has no available seats.',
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
                              'Corridor',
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
                      children: List.generate(10, (secIndex) {
                        final base = secIndex * 6;
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: secIndex < 9 ? 6 : 0,
                          ),
                          child: _CompartmentCard(
                            topSeats: [base + 1, base + 3, base + 5],
                            bottomSeats: [base + 2, base + 4, base + 6],
                            occupied: wagon.occupied,
                            selected: selectedSeats,
                            tierLabelBuilder: tierLabelBuilder,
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
                    wagon.label,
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
    required this.occupied,
    required this.selected,
    required this.tierLabelBuilder,
    required this.onSeatTap,
  });

  final List<int> topSeats;
  final List<int> bottomSeats;
  final Set<int> occupied;
  final Set<int> selected;
  final String Function(int) tierLabelBuilder;
  final ValueChanged<int> onSeatTap;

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
              _SeatRow(
                seats: topSeats,
                occupied: occupied,
                selected: selected,
                tierLabelBuilder: tierLabelBuilder,
                onSeatTap: onSeatTap,
              ),
              const SizedBox(height: 4),
              _SeatRow(
                seats: bottomSeats,
                occupied: occupied,
                selected: selected,
                tierLabelBuilder: tierLabelBuilder,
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
    required this.occupied,
    required this.selected,
    required this.tierLabelBuilder,
    required this.onSeatTap,
  });

  final List<int> seats;
  final Set<int> occupied;
  final Set<int> selected;
  final String Function(int) tierLabelBuilder;
  final ValueChanged<int> onSeatTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(seats.length, (index) {
        final seatNum = seats[index];
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: index < seats.length - 1 ? 4 : 0),
            child: _SeatButton(
              seatNum: seatNum,
              tierLabel: tierLabelBuilder(seatNum),
              isOccupied: occupied.contains(seatNum),
              isSelected: selected.contains(seatNum),
              onTap: () => onSeatTap(seatNum),
            ),
          ),
        );
      }),
    );
  }
}

class _SeatButton extends StatelessWidget {
  const _SeatButton({
    required this.seatNum,
    required this.tierLabel,
    required this.isOccupied,
    required this.isSelected,
    required this.onTap,
  });

  final int seatNum;
  final String tierLabel;
  final bool isOccupied;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final numStr = seatNum.toString().padLeft(2, '0');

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
                  tierLabel,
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
  const _DashedRRectPainter({
    required this.radius,
    required this.color,
  });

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
                          'Continue to Passenger Details',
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
