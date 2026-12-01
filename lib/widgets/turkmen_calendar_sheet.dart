import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'liquid_glass.dart';

const List<String> _turkmenMonths = [
  'Ýanwar',
  'Fewral',
  'Mart',
  'Aprel',
  'Maý',
  'Iýun',
  'Iýul',
  'Awgust',
  'Sentýabr',
  'Oktýabr',
  'Noýabr',
  'Dekabr',
];

const List<String> _turkmenMonthsShort = [
  'Ýan',
  'Few',
  'Mar',
  'Apr',
  'Maý',
  'Iýun',
  'Iýul',
  'Awg',
  'Sen',
  'Okt',
  'Noý',
  'Dek',
];

const List<String> _turkmenWeekdaysShort = [
  'Du',
  'Si',
  'Ça',
  'Pe',
  'An',
  'Şe',
  'Ýe',
];

const List<String> _turkmenWeekdaysFull = [
  'Duşenbe',
  'Sişenbe',
  'Çarşenbe',
  'Penşenbe',
  'Anna',
  'Şenbe',
  'Ýekşenbe',
];

/// Formats a [DateTime] in Turkmen, e.g. `01 Dek · Sişenbe`.
String formatTurkmenFullDateLabel(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = _turkmenMonthsShort[date.month - 1];
  final weekday = _turkmenWeekdaysFull[date.weekday - 1];
  return '$day $month · $weekday';
}

/// Opens a custom Liquid Glass calendar picker localized in Turkmen.
Future<DateTime?> showTurkmenCalendarSheet(
  BuildContext context, {
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  DateTime? today,
  bool showQuickPills = true,
  String title = 'Sene saýlaň',
}) {
  final normalizedFirst = DateTime(firstDate.year, firstDate.month, firstDate.day);
  final normalizedLast = DateTime(lastDate.year, lastDate.month, lastDate.day);
  final rawInitial = DateTime(initialDate.year, initialDate.month, initialDate.day);
  final clampedInitial = rawInitial.isBefore(normalizedFirst)
      ? normalizedFirst
      : (rawInitial.isAfter(normalizedLast) ? normalizedLast : rawInitial);

  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => _TurkmenCalendarModal(
      title: title,
      initialDate: clampedInitial,
      firstDate: normalizedFirst,
      lastDate: normalizedLast,
      today: today != null
          ? DateTime(today.year, today.month, today.day)
          : normalizedFirst,
      showQuickPills: showQuickPills,
    ),
  );
}

class _TurkmenCalendarModal extends StatefulWidget {
  const _TurkmenCalendarModal({
    required this.title,
    required this.initialDate,
    required this.firstDate,
    required this.lastDate,
    required this.today,
    required this.showQuickPills,
  });

  final String title;
  final DateTime initialDate;
  final DateTime firstDate;
  final DateTime lastDate;
  final DateTime today;
  final bool showQuickPills;

  @override
  State<_TurkmenCalendarModal> createState() => _TurkmenCalendarModalState();
}

class _TurkmenCalendarModalState extends State<_TurkmenCalendarModal> {
  late DateTime _selectedDate;
  late DateTime _visibleMonth;
  bool _pickingYear = false;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate;
    _visibleMonth = DateTime(widget.initialDate.year, widget.initialDate.month);
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool _isInRange(DateTime day) =>
      !day.isBefore(widget.firstDate) && !day.isAfter(widget.lastDate);

  bool get _canGoPrevMonth {
    final firstMonth = DateTime(widget.firstDate.year, widget.firstDate.month);
    return _visibleMonth.isAfter(firstMonth);
  }

  bool get _canGoNextMonth {
    final lastMonth = DateTime(widget.lastDate.year, widget.lastDate.month);
    return _visibleMonth.isBefore(lastMonth);
  }

  void _prevMonth() {
    if (!_canGoPrevMonth) return;
    setState(() {
      _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month - 1);
    });
  }

  void _nextMonth() {
    if (!_canGoNextMonth) return;
    setState(() {
      _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month + 1);
    });
  }

  void _selectDay(DateTime date) {
    if (!_isInRange(date)) return;
    setState(() {
      _selectedDate = date;
      _visibleMonth = DateTime(date.year, date.month);
      _pickingYear = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final tomorrow = widget.today.add(const Duration(days: 1));
    final dayAfter = widget.today.add(const Duration(days: 2));

    final showYearSwitcher = widget.lastDate.year - widget.firstDate.year >= 2;

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, 12 + bottomInset),
      child: GlassContainer(
        borderRadius: BorderRadius.circular(AppRadii.xl),
        backgroundColor: palette.glassPanelBg,
        borderColor: palette.glassPanelBorder,
        blurSigma: 26,
        boxShadow: [
          BoxShadow(
            color: palette.isDark
                ? const Color.fromRGBO(0, 0, 0, 0.5)
                : const Color.fromRGBO(15, 23, 42, 0.16),
            blurRadius: 32,
            spreadRadius: -4,
            offset: const Offset(0, 10),
          ),
        ],
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.outlineVariant,
                  borderRadius: BorderRadius.circular(AppRadii.full),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: AppTextStyles.labelSm(
                        color: palette.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatTurkmenFullDateLabel(_selectedDate),
                      style: AppTextStyles.headlineTitleMd(
                        color: palette.onSurface,
                      ),
                    ),
                  ],
                ),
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
                        Icons.calendar_month_rounded,
                        size: 14,
                        color: palette.onSecondaryContainer,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${_selectedDate.year}',
                        style: AppTextStyles.labelSm(
                          color: palette.onSecondaryContainer,
                          tabular: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (widget.showQuickPills) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  if (_isInRange(widget.today))
                    _QuickTurkmenPill(
                      label: 'Şu gün',
                      selected: _isSameDay(_selectedDate, widget.today),
                      onTap: () => _selectDay(widget.today),
                    ),
                  if (_isInRange(widget.today) && _isInRange(tomorrow))
                    const SizedBox(width: 8),
                  if (_isInRange(tomorrow))
                    _QuickTurkmenPill(
                      label: 'Ertir',
                      selected: _isSameDay(_selectedDate, tomorrow),
                      onTap: () => _selectDay(tomorrow),
                    ),
                  if (_isInRange(tomorrow) && _isInRange(dayAfter))
                    const SizedBox(width: 8),
                  if (_isInRange(dayAfter))
                    _QuickTurkmenPill(
                      label: 'Birigün',
                      selected: _isSameDay(_selectedDate, dayAfter),
                      onTap: () => _selectDay(dayAfter),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              decoration: BoxDecoration(
                color: palette.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppRadii.md),
                border: Border.all(color: palette.outlineVariant),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _MonthNavButton(
                    icon: Icons.chevron_left_rounded,
                    enabled: _canGoPrevMonth && !_pickingYear,
                    onTap: _prevMonth,
                  ),
                  GestureDetector(
                    onTap: showYearSwitcher
                        ? () => setState(() => _pickingYear = !_pickingYear)
                        : null,
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${_turkmenMonths[_visibleMonth.month - 1]} ${_visibleMonth.year}',
                            style: AppTextStyles.titleMd(
                              color: palette.onSurface,
                            ),
                          ),
                          if (showYearSwitcher) ...[
                            const SizedBox(width: 4),
                            Icon(
                              _pickingYear
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              size: 18,
                              color: palette.secondary,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  _MonthNavButton(
                    icon: Icons.chevron_right_rounded,
                    enabled: _canGoNextMonth && !_pickingYear,
                    onTap: _nextMonth,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_pickingYear)
              _YearPickerGrid(
                firstYear: widget.firstDate.year,
                lastYear: widget.lastDate.year,
                selectedYear: _visibleMonth.year,
                onYearPicked: (year) {
                  setState(() {
                    _visibleMonth = DateTime(year, _visibleMonth.month);
                    _pickingYear = false;
                  });
                },
              )
            else
              _CalendarDayGrid(
                visibleMonth: _visibleMonth,
                selectedDate: _selectedDate,
                today: widget.today,
                isInRange: _isInRange,
                onSelectDay: _selectDay,
              ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.onSurfaceVariant,
                      side: BorderSide(color: palette.outlineVariant),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.md),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text('Ýatyr'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(_selectedDate),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.emerald,
                      foregroundColor: AppColors.onEmerald,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.md),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: Text(
                      'Saýla',
                      style: AppTextStyles.labelLg(color: AppColors.onEmerald),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickTurkmenPill extends StatelessWidget {
  const _QuickTurkmenPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: selected ? palette.primary : palette.surfaceContainerLow,
      borderRadius: BorderRadius.circular(AppRadii.full),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.full),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.full),
            border: Border.all(
              color: selected ? palette.primary : palette.outlineVariant,
            ),
          ),
          child: Text(
            label,
            style: AppTextStyles.labelSm(
              color: selected ? palette.onPrimary : palette.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _MonthNavButton extends StatelessWidget {
  const _MonthNavButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: enabled ? palette.surfaceContainerLowest : Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadii.sm),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(AppRadii.sm),
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(
            icon,
            size: 20,
            color: enabled
                ? palette.onSurface
                : palette.onSurfaceVariant.withValues(alpha: 0.35),
          ),
        ),
      ),
    );
  }
}

class _CalendarDayGrid extends StatelessWidget {
  const _CalendarDayGrid({
    required this.visibleMonth,
    required this.selectedDate,
    required this.today,
    required this.isInRange,
    required this.onSelectDay,
  });

  final DateTime visibleMonth;
  final DateTime selectedDate;
  final DateTime today;
  final bool Function(DateTime date) isInRange;
  final ValueChanged<DateTime> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final firstOfMonth = DateTime(visibleMonth.year, visibleMonth.month, 1);
    final leadingBlanks = firstOfMonth.weekday - 1; // Monday = 1 -> 0 blanks
    final daysInMonth =
        DateTime(visibleMonth.year, visibleMonth.month + 1, 0).day;
    final totalCells = ((leadingBlanks + daysInMonth + 6) ~/ 7) * 7;
    final weeks = totalCells ~/ 7;

    return Column(
      children: [
        Row(
          children: [
            for (final wd in _turkmenWeekdaysShort)
              Expanded(
                child: Center(
                  child: Text(
                    wd,
                    style: AppTextStyles.labelSm(
                      color: wd == 'Şe' || wd == 'Ýe'
                          ? palette.secondary
                          : palette.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        for (var w = 0; w < weeks; w++)
          Padding(
            padding: EdgeInsets.only(bottom: w < weeks - 1 ? 6 : 0),
            child: Row(
              children: [
                for (var d = 0; d < 7; d++)
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final cellIndex = w * 7 + d;
                        final dayNum = cellIndex - leadingBlanks + 1;
                        if (dayNum < 1 || dayNum > daysInMonth) {
                          return const SizedBox(height: 40);
                        }
                        final cellDate = DateTime(
                          visibleMonth.year,
                          visibleMonth.month,
                          dayNum,
                        );
                        final enabled = isInRange(cellDate);
                        final isSelected = cellDate.year == selectedDate.year &&
                            cellDate.month == selectedDate.month &&
                            cellDate.day == selectedDate.day;
                        final isToday = cellDate.year == today.year &&
                            cellDate.month == today.month &&
                            cellDate.day == today.day;

                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Material(
                            color: isSelected
                                ? AppColors.emerald
                                : (isToday
                                    ? palette.secondaryContainer
                                        .withValues(alpha: 0.45)
                                    : Colors.transparent),
                            borderRadius: BorderRadius.circular(AppRadii.md),
                            child: InkWell(
                              onTap: enabled ? () => onSelectDay(cellDate) : null,
                              borderRadius: BorderRadius.circular(AppRadii.md),
                              child: Container(
                                height: 40,
                                decoration: BoxDecoration(
                                  borderRadius:
                                      BorderRadius.circular(AppRadii.md),
                                  border: isToday && !isSelected
                                      ? Border.all(
                                          color: AppColors.emerald
                                              .withValues(alpha: 0.65),
                                        )
                                      : null,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  '$dayNum',
                                  style: AppTextStyles.labelMd(
                                    color: isSelected
                                        ? AppColors.onEmerald
                                        : (enabled
                                            ? palette.onSurface
                                            : palette.onSurfaceVariant
                                                .withValues(alpha: 0.32)),
                                  ).copyWith(
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _YearPickerGrid extends StatelessWidget {
  const _YearPickerGrid({
    required this.firstYear,
    required this.lastYear,
    required this.selectedYear,
    required this.onYearPicked,
  });

  final int firstYear;
  final int lastYear;
  final int selectedYear;
  final ValueChanged<int> onYearPicked;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final years = [for (var y = lastYear; y >= firstYear; y--) y];
    return SizedBox(
      height: 220,
      child: GridView.builder(
        itemCount: years.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 4,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 2.1,
        ),
        itemBuilder: (context, index) {
          final y = years[index];
          final isSelected = y == selectedYear;
          return Material(
            color: isSelected
                ? AppColors.emerald
                : palette.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(AppRadii.md),
            child: InkWell(
              onTap: () => onYearPicked(y),
              borderRadius: BorderRadius.circular(AppRadii.md),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.emerald
                        : palette.outlineVariant,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  '$y',
                  style: AppTextStyles.labelMd(
                    color:
                        isSelected ? AppColors.onEmerald : palette.onSurface,
                  ).copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
