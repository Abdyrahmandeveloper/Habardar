import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/stations.dart';
import '../providers/app_providers.dart';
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

/// Opens a searchable modal bottom sheet listing all supported stations,
/// keeping priority hubs at the top followed alphabetically by all others.
Future<StationOption?> showStationPickerSheet(
  BuildContext context, {
  required String title,
  required String selectedId,
}) {
  return showModalBottomSheet<StationOption>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => _StationPickerSheet(
      title: title,
      selectedId: selectedId,
    ),
  );
}

class _StationPickerSheet extends StatefulWidget {
  const _StationPickerSheet({
    required this.title,
    required this.selectedId,
  });

  final String title;
  final String selectedId;

  @override
  State<_StationPickerSheet> createState() => _StationPickerSheetState();
}

class _StationPickerSheetState extends State<_StationPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  ProviderContainer? _container;
  ProviderSubscription<StationsState>? _subscription;
  late StationsState _stationsState;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _stationsState = StationsState(stations: activeStations);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_subscription != null) return;
    ProviderContainer? found;
    try {
      found = ProviderScope.containerOf(context, listen: false);
    } catch (_) {
      found = null;
    }
    if (found != null) {
      _container = found;
      _subscription = found.listen<StationsState>(
        stationsNotifierProvider,
        (_, next) {
          if (mounted) {
            setState(() => _stationsState = next);
          }
        },
        fireImmediately: true,
      );
    }
  }

  @override
  void dispose() {
    _subscription?.close();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    final allStations = _stationsState.stations;
    var filtered = allStations
        .where((s) => stationMatchesQuery(s, _query))
        .toList();
    // Pin the currently selected station to the very top of the list.
    if (widget.selectedId.isNotEmpty && _query.trim().isEmpty) {
      final selectedIdx =
          filtered.indexWhere((s) => s.id == widget.selectedId);
      if (selectedIdx > 0) {
        final selected = filtered.removeAt(selectedIdx);
        filtered = [selected, ...filtered];
      }
    }
    final listHeight = math.min(440.0, screenHeight * 0.56);

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, 16 + viewInsetsBottom),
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: AppTextStyles.headlineTitleMd(
                        color: palette.onSurface,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: palette.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(AppRadii.full),
                    ),
                    child: Text(
                      _query.trim().isEmpty
                          ? '${allStations.length} stansiýa'
                          : '${filtered.length} / ${allStations.length}',
                      style: AppTextStyles.labelSm(
                        color: palette.onSurfaceVariant,
                        tabular: true,
                      ),
                    ),
                  ),
                  if (_container != null) ...[
                    const SizedBox(width: 6),
                    IconButton(
                      onPressed: _stationsState.isRefreshing
                          ? null
                          : () => unawaited(
                                _container!
                                    .read(stationsNotifierProvider.notifier)
                                    .loadStations(refresh: true),
                              ),
                      tooltip: 'Stansiýalary täzele',
                      visualDensity: VisualDensity.compact,
                      icon: _stationsState.isRefreshing
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: palette.primary,
                              ),
                            )
                          : Icon(
                              Icons.refresh_rounded,
                              size: 20,
                              color: palette.primary,
                            ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
                style: AppTextStyles.bodyMd(color: palette.onSurface),
                cursorColor: palette.primary,
                decoration: InputDecoration(
                  hintText: 'Stansiýa gözle (ady ýa-da kody)...',
                  hintStyle: AppTextStyles.bodySm(
                    color: palette.onSurfaceVariant,
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 18,
                    color: palette.onSurfaceVariant,
                  ),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                          icon: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: palette.onSurfaceVariant,
                          ),
                        ),
                  filled: true,
                  fillColor: palette.surfaceContainerLowest,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadii.md),
                    borderSide: BorderSide(color: palette.outlineVariant),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadii.md),
                    borderSide: BorderSide(color: palette.outlineVariant),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadii.md),
                    borderSide: BorderSide(color: palette.primary, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: listHeight,
                child: filtered.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.train_outlined,
                              size: 36,
                              color: palette.onSurfaceVariant,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Stansiýa tapylmady',
                              style: AppTextStyles.bodyMd(
                                color: palette.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final station = filtered[index];
                          final isSelected = station.id == widget.selectedId;
                          final isPriority = isPriorityStationId(station.id);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Material(
                              color: isSelected
                                  ? palette.secondaryContainer
                                  : palette.surfaceContainerLowest,
                              borderRadius: BorderRadius.circular(AppRadii.md),
                              child: InkWell(
                                onTap: () => Navigator.of(context).pop(station),
                                borderRadius:
                                    BorderRadius.circular(AppRadii.md),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 11,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Flexible(
                                                  child: Text(
                                                    station.name,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style:
                                                        AppTextStyles.titleMd(
                                                      color: isSelected
                                                          ? palette
                                                              .onSecondaryContainer
                                                          : palette.onSurface,
                                                    ),
                                                  ),
                                                ),
                                                if (isPriority) ...[
                                                  const SizedBox(width: 8),
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 7,
                                                      vertical: 2,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: isSelected
                                                          ? (palette.isDark
                                                              ? Colors.white
                                                                  .withValues(
                                                                    alpha: 0.14,
                                                                  )
                                                              : Colors.black
                                                                  .withValues(
                                                                    alpha: 0.08,
                                                                  ))
                                                          : palette
                                                              .secondaryContainer,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        AppRadii.full,
                                                      ),
                                                    ),
                                                    child: Text(
                                                      'Esasy',
                                                      style: AppTextStyles
                                                          .labelSm(
                                                        color: palette
                                                            .onSecondaryContainer,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                            if (station.titleEn.isNotEmpty &&
                                                station.titleEn !=
                                                    station.name) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                station.titleEn,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: AppTextStyles.bodySm(
                                                  color:
                                                      palette.onSurfaceVariant,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        station.id,
                                        style: AppTextStyles.monoSm(
                                          color: palette.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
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
      ),
    );
  }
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
