import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/liquid_glass.dart';
import 'passenger_screen.dart';

/// Trains search & results tab faithfully matching `code_trains.html`
/// with full light & dark mode support.
class TrainsTab extends StatefulWidget {
  const TrainsTab({super.key});

  @override
  State<TrainsTab> createState() => _TrainsTabState();
}

class _TrainsTabState extends State<TrainsTab> {
  static const String _todayLabel = 'Thu, 26 Nov';
  static const String _tomorrowLabel = 'Fri, 27 Nov';

  late final TextEditingController _originController;
  late final TextEditingController _destController;
  late final TextEditingController _dateController;
  late final FocusNode _originFocusNode;
  late final FocusNode _destFocusNode;

  bool _isOriginFocused = false;
  bool _isDestFocused = false;
  bool _isTodaySelected = true;
  bool _hasSearched = false;
  int _passengers = 2;

  String _searchedOrigin = 'Aşgabat';
  String _searchedDest = 'Türkmenbaşy';

  @override
  void initState() {
    super.initState();
    _originController = TextEditingController(text: 'Aşgabat');
    _destController = TextEditingController(text: 'Türkmenbaşy');
    _dateController = TextEditingController(text: _todayLabel);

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
    if (_hasSearched) {
      setState(() {
        _searchedOrigin = _originController.text.trim().isEmpty
            ? 'Aşgabat'
            : _originController.text.trim();
        _searchedDest = _destController.text.trim().isEmpty
            ? 'Türkmenbaşy'
            : _destController.text.trim();
      });
    }
  }

  void _selectQuickDate({required bool isToday}) {
    setState(() {
      _isTodaySelected = isToday;
      _dateController.text = isToday ? _todayLabel : _tomorrowLabel;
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
    FocusScope.of(context).unfocus();
    setState(() {
      _hasSearched = true;
      _searchedOrigin = _originController.text.trim().isEmpty
          ? 'Aşgabat'
          : _originController.text.trim();
      _searchedDest = _destController.text.trim().isEmpty
          ? 'Türkmenbaşy'
          : _destController.text.trim();
    });
  }

  String get _passengersLabel =>
      _passengers == 1 ? '1 Adult' : '$_passengers Adults';

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final topInset = MediaQuery.viewPaddingOf(context).top;
    final topBarHeight = topInset + 56.0;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, topBarHeight + 8, 16, 96 + bottomInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Find your train',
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
            passengersLabel: _passengersLabel,
            onSwap: _swapStations,
            onSelectToday: () => _selectQuickDate(isToday: true),
            onSelectTomorrow: () => _selectQuickDate(isToday: false),
            onDecrementPax: _decrementPassengers,
            onIncrementPax: _incrementPassengers,
            onSearch: _searchTrains,
          ),
          if (_hasSearched) ...[
            const SizedBox(height: 20),
            _TrainResultsSection(
              origin: _searchedOrigin,
              destination: _searchedDest,
              passengers: _passengers,
            ),
          ],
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
    required this.passengersLabel,
    required this.onSwap,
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
  final String passengersLabel;
  final VoidCallback onSwap;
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
                    label: 'From',
                    icon: Icons.trip_origin,
                    iconColor: palette.onSurfaceVariant,
                    controller: originController,
                    focusNode: originFocusNode,
                    isFocused: isOriginFocused,
                  ),
                  const SizedBox(height: 10),
                  _StationField(
                    label: 'To',
                    icon: Icons.location_on_outlined,
                    iconColor: palette.secondary,
                    controller: destController,
                    focusNode: destFocusNode,
                    isFocused: isDestFocused,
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
                      'Departure',
                      style: AppTextStyles.labelSm(
                        color: palette.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: palette.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(AppRadii.md),
                        border: Border.all(color: palette.outlineVariant),
                      ),
                      child: TextField(
                        controller: dateController,
                        readOnly: true,
                        style: AppTextStyles.bodyMd(
                          color: palette.onSurface,
                          tabular: true,
                        ),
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
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Passengers',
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
                label: 'Today',
                isSelected: isTodaySelected,
                onTap: onSelectToday,
              ),
              const SizedBox(width: 8),
              _QuickDatePill(
                label: 'Tomorrow',
                isSelected: !isTodaySelected,
                onTap: onSelectTomorrow,
              ),
            ],
          ),
          const SizedBox(height: 12),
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
                onTap: onSearch,
                borderRadius: BorderRadius.circular(AppRadii.md),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.search,
                        size: 16,
                        color: AppColors.onEmerald,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Search Trains',
                        style: AppTextStyles.labelLg(),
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

class _StationField extends StatelessWidget {
  const _StationField({
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.controller,
    required this.focusNode,
    required this.isFocused,
  });

  final String label;
  final IconData icon;
  final Color iconColor;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isFocused;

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
              Padding(
                padding: const EdgeInsets.only(left: 12, right: 8),
                child: Icon(icon, size: 16, color: iconColor),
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
  });

  final String origin;
  final String destination;
  final int passengers;

  void _openPassengerScreen(
    BuildContext context, {
    required String trainCode,
    required String wagonClass,
    required int unitPriceTmt,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PassengerScreen(
          trainCode: trainCode,
          wagonClass: wagonClass,
          unitPriceTmt: unitPriceTmt,
          requiredPassengers: passengers,
        ),
      ),
    );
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
              '3 trains',
              style: AppTextStyles.bodySm(
                color: palette.onSurfaceVariant,
                tabular: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _TrainResultCard(
          trainCode: '062Ş',
          isCodePrimary: true,
          trainName: 'Hazar Express',
          badgeLabel: 'Fastest',
          isBadgeHighlight: true,
          departureTime: '19:45',
          departureStation: origin,
          duration: '13h 25m',
          arrivalTime: '09:10',
          arrivalStation: destination,
          classes: [
            _WagonClassItem(
              name: 'Platskart',
              seatsText: '14 seats',
              seatsColor: palette.secondary,
              price: '45 TMT',
              style: _WagonRowStyle.standard,
              onTap: () => _openPassengerScreen(
                context,
                trainCode: '062Ş',
                wagonClass: 'Platskart',
                unitPriceTmt: 45,
              ),
            ),
            _WagonClassItem(
              name: 'Kupe',
              seatsText: '4 seats',
              seatsColor: palette.onSecondaryContainer,
              price: '85 TMT',
              style: _WagonRowStyle.highlighted,
              onTap: () => _openPassengerScreen(
                context,
                trainCode: '062Ş',
                wagonClass: 'Kupe',
                unitPriceTmt: 85,
              ),
            ),
            _WagonClassItem(
              name: 'SV',
              seatsText: 'Sold Out',
              seatsColor: palette.onSurfaceVariant,
              price: '—',
              style: _WagonRowStyle.soldOut,
            ),
          ],
        ),
        const SizedBox(height: 12),
        _TrainResultCard(
          trainCode: '094A',
          isCodePrimary: false,
          trainName: 'Garagum Dayliner',
          badgeLabel: 'Direct',
          isBadgeHighlight: false,
          departureTime: '08:15',
          departureStation: origin,
          duration: '12h 10m',
          arrivalTime: '20:25',
          arrivalStation: destination,
          classes: [
            _WagonClassItem(
              name: 'Platskart',
              seatsText: '22 seats',
              seatsColor: palette.secondary,
              price: '42 TMT',
              style: _WagonRowStyle.standard,
              onTap: () => _openPassengerScreen(
                context,
                trainCode: '094A',
                wagonClass: 'Platskart',
                unitPriceTmt: 42,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

enum _WagonRowStyle { standard, highlighted, soldOut }

class _WagonClassItem {
  const _WagonClassItem({
    required this.name,
    required this.seatsText,
    required this.seatsColor,
    required this.price,
    required this.style,
    this.onTap,
  });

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

    final Color backgroundColor;
    final Border border;
    if (isHighlighted) {
      backgroundColor = palette.highlightedWagonBg;
      border = Border.all(color: AppColors.emerald, width: 2);
    } else if (isSoldOut) {
      backgroundColor = palette.surfaceContainerLow;
      border = Border.all(color: palette.outlineVariant);
    } else {
      backgroundColor = palette.surfaceContainerLowest;
      border = Border.all(color: palette.outlineVariant);
    }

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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (isSoldOut)
                Text(
                  '${item.name} · ${item.seatsText}',
                  style: AppTextStyles.labelMd(color: palette.onSurfaceVariant),
                )
              else
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${item.name} · ',
                        style: AppTextStyles.labelMd(color: palette.onSurface),
                      ),
                      TextSpan(
                        text: item.seatsText,
                        style: AppTextStyles.labelMd(color: item.seatsColor),
                      ),
                    ],
                  ),
                ),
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
