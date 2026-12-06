import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/failure.dart';
import '../core/result.dart';
import '../models/api_models.dart';
import '../providers/app_providers.dart';
import '../providers/service_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/feedback_helpers.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/turkmen_calendar_sheet.dart';
import 'booking_screen.dart';

/// Passenger selection & creation screen wired to `GET /api/passengers`
/// and `POST /api/passengers/save`.
class PassengerScreen extends ConsumerStatefulWidget {
  const PassengerScreen({
    super.key,
    this.draft,
    this.extras,
    this.trainCode = '',
    this.wagonClass = '',
    this.requiredPassengers = 1,
  });

  final CheckoutBookingDraft? draft;
  final CheckoutExtras? extras;
  final String trainCode;
  final String wagonClass;
  final int requiredPassengers;

  @override
  ConsumerState<PassengerScreen> createState() => _PassengerScreenState();
}

class _PassengerScreenState extends ConsumerState<PassengerScreen>
    with SingleTickerProviderStateMixin {
  final GlobalKey _formSectionKey = GlobalKey();

  final Set<String> _selectedKeys = {};
  bool _hasAutoSelected = false;

  bool _isCreateFormOpen = false;
  bool _isSaving = false;
  PassengerProfile? _morphingPassenger;
  late final AnimationController _morphController;

  String _selectedGender = 'Erkek';
  String _selectedDocType = 'Pasport';

  late final TextEditingController _firstNameController;
  late final TextEditingController _lastNameController;
  late final TextEditingController _dobController;
  late final TextEditingController _seriesController;
  late final TextEditingController _docNumController;

  late final FocusNode _firstNameFocusNode;
  late final FocusNode _lastNameFocusNode;
  late final FocusNode _dobFocusNode;
  late final FocusNode _seriesFocusNode;
  late final FocusNode _docNumFocusNode;

  @override
  void initState() {
    super.initState();
    _firstNameController = TextEditingController();
    _lastNameController = TextEditingController();
    _dobController = TextEditingController(text: '1996-05-14');
    _seriesController = TextEditingController();
    _docNumController = TextEditingController();

    _firstNameFocusNode = FocusNode();
    _lastNameFocusNode = FocusNode();
    _dobFocusNode = FocusNode();
    _seriesFocusNode = FocusNode();
    _docNumFocusNode = FocusNode();

    _morphController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed &&
            mounted &&
            _morphingPassenger != null) {
          setState(() {
            _morphingPassenger = null;
            _isCreateFormOpen = false;
          });
          _morphController.reset();
        }
      });
  }

  @override
  void dispose() {
    _morphController.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _dobController.dispose();
    _seriesController.dispose();
    _docNumController.dispose();
    _firstNameFocusNode.dispose();
    _lastNameFocusNode.dispose();
    _dobFocusNode.dispose();
    _seriesFocusNode.dispose();
    _docNumFocusNode.dispose();
    super.dispose();
  }

  String get _effectiveTrainCode {
    if (widget.draft != null && widget.draft!.trainCode.isNotEmpty) {
      return widget.draft!.trainCode;
    }
    return widget.trainCode.isNotEmpty ? widget.trainCode : 'Ýolagçy otly';
  }

  String get _headerSubtitle {
    final draft = widget.draft;
    if (draft == null) {
      return widget.wagonClass.isNotEmpty
          ? widget.wagonClass
          : 'Ýatda saklanan ýolagçylar';
    }
    if (draft.seats.length == 1) {
      final seat = draft.seats.first;
      final wNum = seat.wagonNumber.padLeft(2, '0');
      final sNum = seat.seatLabel.padLeft(2, '0');
      return 'Wagon $wNum · ${draft.wagonTypeTitle} · Orun $sNum';
    }
    return '${draft.wagonTypeTitle} · ${draft.seatsSummary}';
  }

  String get _priceChipText {
    final draft = widget.draft;
    if (draft == null) return 'Profil';
    return '+${draft.extrasTotalTmt} TMT';
  }

  void _togglePassenger(String key) {
    if (_selectedKeys.contains(key)) {
      setState(() => _selectedKeys.remove(key));
      return;
    }
    final maxPassengers =
        widget.requiredPassengers < 1 ? 1 : widget.requiredPassengers;
    if (_selectedKeys.length >= maxPassengers) {
      showAppAlert(
        context,
        'Bu bron üçin iň köp $maxPassengers ýolagçy saýlap bilersiňiz. '
        'Goşmaça ýolagçy üçin täze gözleg açyň.',
        isError: true,
      );
      return;
    }
    setState(() => _selectedKeys.add(key));
  }

  void _openCreateForm() {
    if (_morphingPassenger != null || _isSaving) return;
    if (!_isCreateFormOpen) {
      setState(() => _isCreateFormOpen = true);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final targetContext = _formSectionKey.currentContext;
      if (targetContext != null) {
        unawaited(
          Scrollable.ensureVisible(
            targetContext,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOut,
            alignment: 0.5,
          ),
        );
      }
      _firstNameFocusNode.requestFocus();
    });
  }

  void _closeCreateForm() {
    if (_morphingPassenger != null || _isSaving) return;
    FocusScope.of(context).unfocus();
    setState(() => _isCreateFormOpen = false);
  }

  Future<void> _pickDob() async {
    final now = ref.read(clockProvider).now();
    final initial = DateTime.tryParse(_dobController.text) ??
        DateTime(1996, 5, 14);
    final picked = await showTurkmenCalendarSheet(
      context,
      initialDate: initial,
      firstDate: DateTime(1920),
      lastDate: now,
      today: now,
      showQuickPills: false,
      title: 'Doglan senesi',
    );
    if (picked != null && mounted) {
      final month = picked.month.toString().padLeft(2, '0');
      final day = picked.day.toString().padLeft(2, '0');
      setState(() {
        _dobController.text = '${picked.year}-$month-$day';
      });
    }
  }

  String _mapGenderToApi(String uiGender) =>
      uiGender == 'Zenan' ? 'female' : 'male';

  String _mapDocTypeToApi(String uiDocType) => switch (uiDocType) {
        'Dogluş hakynda şahadatnama' => 'birth_certificate',
        'Harby bilet' => 'national_id',
        _ => 'passport',
      };

  void _saveNewPassenger() {
    if (_morphingPassenger != null || _isSaving) return;
    unawaited(_performSavePassenger());
  }

  Future<void> _performSavePassenger() async {
    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final dob = _dobController.text.trim();
    final series = _seriesController.text.trim().toUpperCase();
    final docNum = _docNumController.text.trim();

    if (firstName.isEmpty || lastName.isEmpty || docNum.isEmpty) {
      showAppAlert(
        context,
        'Ady, familiýasy we resminama belgisi hökmanydyr.',
        isError: true,
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isSaving = true);

    final request = SavePassengerRequest(
      name: firstName,
      surname: lastName,
      dob: dob.isEmpty ? '1996-05-14' : dob,
      gender: _mapGenderToApi(_selectedGender),
      identityType: _mapDocTypeToApi(_selectedDocType),
      identityPrefix: series,
      identityNumber: docNum,
      checkoutHref: widget.draft?.checkoutHref ?? '',
    );

    final result = await ref
        .read(passengersNotifierProvider.notifier)
        .savePassenger(request);
    if (!mounted) return;

    switch (result) {
      case Ok(:final value):
        setState(() {
          _isSaving = false;
          _morphingPassenger = value.passenger;
          _selectedKeys.add(value.passenger.stableKey);
          _firstNameController.clear();
          _lastNameController.clear();
          _dobController.text = '1996-05-14';
          _seriesController.clear();
          _docNumController.clear();
        });
        showAppAlert(
          context,
          value.message.isNotEmpty
              ? value.message
              : 'Ýolagçy üstünlikli ýatda saklandy!',
        );
        unawaited(_morphController.forward(from: 0));
      case Err(:final failure):
        setState(() => _isSaving = false);
        showAppAlert(
          context,
          describeApiFailure(failure),
          isError: true,
        );
    }
  }

  void _onContinue(List<PassengerProfile> selectedPassengers) {
    clearAppAlerts();
    final draft = widget.draft;
    if (draft == null) {
      Navigator.of(context).pop();
      return;
    }
    if (selectedPassengers.isEmpty) {
      showAppAlert(
        context,
        'Dowam etmek üçin azyndan 1 ýolagçy saýlaň.',
        isError: true,
      );
      return;
    }
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => BookingScreen(
            draft: draft,
            selectedPassengers: selectedPassengers,
            extras: widget.extras,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final passengersAsync = ref.watch(passengersNotifierProvider);

    final listFromProvider =
        passengersAsync.valueOrNull ?? const <PassengerProfile>[];
    final effectiveList = listFromProvider.isNotEmpty
        ? listFromProvider
        : (widget.draft?.savedPassengers ?? const <PassengerProfile>[]);

    if (!_hasAutoSelected && effectiveList.isNotEmpty) {
      _hasAutoSelected = true;
      for (final p in effectiveList.take(widget.requiredPassengers)) {
        _selectedKeys.add(p.stableKey);
      }
    }

    final selectedPassengers = effectiveList
        .where((p) => _selectedKeys.contains(p.stableKey))
        .toList(growable: false);

    return Scaffold(
      backgroundColor: palette.surface,
      body: Stack(
        children: [
          const Positioned.fill(child: LiquidCanvasBackground()),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                _PassengerHeader(
                  trainCode: _effectiveTrainCode,
                  subtitle: _headerSubtitle,
                  totalPriceText: _priceChipText,
                  onBack: () => Navigator.of(context).pop(),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      8,
                      16,
                      144 + bottomInset,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _SavedPassengersSection(
                          requiredPassengers: widget.requiredPassengers,
                          isLoading:
                              passengersAsync.isLoading && effectiveList.isEmpty,
                          errorText: passengersAsync.hasError &&
                                  effectiveList.isEmpty
                              ? passengersAsync.error.toString()
                              : null,
                          passengers: effectiveList,
                          selectedKeys: _selectedKeys,
                          onTogglePassenger: _togglePassenger,
                          onAddNewTap: _openCreateForm,
                          onRetry: () => unawaited(
                            ref
                                .read(passengersNotifierProvider.notifier)
                                .refresh(),
                          ),
                        ),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          child: _isCreateFormOpen
                              ? AnimatedCrossFade(
                                  duration: const Duration(milliseconds: 420),
                                  sizeCurve: Curves.easeInOutCubic,
                                  firstCurve: const Interval(
                                    0.0,
                                    0.55,
                                    curve: Curves.easeOut,
                                  ),
                                  secondCurve: const Interval(
                                    0.35,
                                    1.0,
                                    curve: Curves.easeOutCubic,
                                  ),
                                  crossFadeState: _morphingPassenger == null
                                      ? CrossFadeState.showFirst
                                      : CrossFadeState.showSecond,
                                  firstChild: Padding(
                                    padding: const EdgeInsets.only(top: 16),
                                    child: _CreatePassengerSection(
                                      key: _formSectionKey,
                                      firstNameController: _firstNameController,
                                      lastNameController: _lastNameController,
                                      dobController: _dobController,
                                      seriesController: _seriesController,
                                      docNumController: _docNumController,
                                      firstNameFocusNode: _firstNameFocusNode,
                                      lastNameFocusNode: _lastNameFocusNode,
                                      dobFocusNode: _dobFocusNode,
                                      seriesFocusNode: _seriesFocusNode,
                                      docNumFocusNode: _docNumFocusNode,
                                      selectedGender: _selectedGender,
                                      selectedDocType: _selectedDocType,
                                      isSaving: _isSaving,
                                      onPickDob: () => unawaited(_pickDob()),
                                      onGenderChanged: (value) => setState(
                                        () => _selectedGender = value,
                                      ),
                                      onDocTypeChanged: (value) => setState(
                                        () => _selectedDocType = value,
                                      ),
                                      onClose: _closeCreateForm,
                                      onSubmit: _saveNewPassenger,
                                    ),
                                  ),
                                  secondChild: _morphingPassenger == null
                                      ? const SizedBox.shrink()
                                      : Padding(
                                          padding: const EdgeInsets.only(
                                            top: 8,
                                          ),
                                          child: _PassengerChoiceCard(
                                            passenger: _morphingPassenger!,
                                            isSelected: true,
                                            onTap: () {},
                                          ),
                                        ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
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
                child: _BottomCheckoutBar(
                  selectedCount: selectedPassengers.length,
                  requiredCount: widget.requiredPassengers,
                  selectedNamesText: selectedPassengers.isEmpty
                      ? 'Ýokardan ýolagçy saýlaň ýa-da täze dörediň'
                      : selectedPassengers.map((p) => p.fullName).join(', '),
                  totalPriceText: _priceChipText,
                  buttonLabel: widget.draft != null ? 'Bileti gör' : 'Tamamla',
                  onViewTicket: () => _onContinue(selectedPassengers),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PassengerHeader extends StatelessWidget {
  const _PassengerHeader({
    required this.trainCode,
    required this.subtitle,
    required this.totalPriceText,
    required this.onBack,
  });

  final String trainCode;
  final String subtitle;
  final String totalPriceText;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            GestureDetector(
              onTap: onBack,
              behavior: HitTestBehavior.opaque,
              child: Semantics(
                button: true,
                label: 'Yza gaýt',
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
                mainAxisSize: MainAxisSize.min,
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
                          style: AppTextStyles.monoSm(color: palette.onPrimary),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Ýolagçy maglumatlary',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.headlineTitleMd(
                            color: palette.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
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
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: palette.secondaryContainer,
                borderRadius: BorderRadius.circular(AppRadii.full),
              ),
              child: Text(
                totalPriceText,
                style: AppTextStyles.labelSm(
                  color: palette.onSecondaryContainer,
                  tabular: true,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SavedPassengersSection extends StatelessWidget {
  const _SavedPassengersSection({
    required this.requiredPassengers,
    required this.isLoading,
    required this.errorText,
    required this.passengers,
    required this.selectedKeys,
    required this.onTogglePassenger,
    required this.onAddNewTap,
    required this.onRetry,
  });

  final int requiredPassengers;
  final bool isLoading;
  final String? errorText;
  final List<PassengerProfile> passengers;
  final Set<String> selectedKeys;
  final ValueChanged<String> onTogglePassenger;
  final VoidCallback onAddNewTap;
  final VoidCallback onRetry;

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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ýolagçy saýla',
                    style: AppTextStyles.headlineTitleMd(
                      color: palette.onSurface,
                    ),
                  ),
                  Text(
                    'Saýlanan orunlar üçin $requiredPassengers ýolagçy gerek',
                    style: AppTextStyles.bodySm(
                      color: palette.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Material(
              color: palette.primary,
              borderRadius: BorderRadius.circular(AppRadii.full),
              elevation: 1,
              shadowColor: const Color.fromRGBO(0, 0, 0, 0.08),
              child: InkWell(
                onTap: onAddNewTap,
                borderRadius: BorderRadius.circular(AppRadii.full),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.person_add_outlined,
                        size: 14,
                        color: palette.onPrimary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Täze goş',
                        style: AppTextStyles.labelSm(color: palette.onPrimary),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (isLoading)
          GlassContainer(
            borderRadius: BorderRadius.circular(AppRadii.lg),
            backgroundColor: palette.glassPanelBg,
            borderColor: palette.glassPanelBorder,
            blurSigma: 22,
            boxShadow: [
              BoxShadow(
                color: palette.cardShadowColor,
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
            padding: const EdgeInsets.all(20),
            child: Center(
              child: CircularProgressIndicator(color: palette.primary),
            ),
          )
        else if (errorText != null)
          GlassContainer(
            borderRadius: BorderRadius.circular(AppRadii.lg),
            backgroundColor: palette.glassPanelBg,
            borderColor: palette.error.withValues(alpha: 0.45),
            blurSigma: 22,
            boxShadow: [
              BoxShadow(
                color: palette.cardShadowColor,
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text(
                  errorText!,
                  style: AppTextStyles.bodySm(color: palette.error),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: onRetry,
                  child: const Text('Gaýtadan ýükle'),
                ),
              ],
            ),
          )
        else if (passengers.isEmpty)
          GlassContainer(
            borderRadius: BorderRadius.circular(AppRadii.lg),
            backgroundColor: palette.glassPanelBg,
            borderColor: palette.glassPanelBorder,
            blurSigma: 22,
            boxShadow: [
              BoxShadow(
                color: palette.cardShadowColor,
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
            padding: const EdgeInsets.all(16),
            child: Text(
              'Heniz ýatda saklanan ýolagçy ýok. "Täze goş" düwmesine basyň.',
              style: AppTextStyles.bodySm(color: palette.onSurfaceVariant),
            ),
          )
        else
          Column(
            children: List.generate(passengers.length, (index) {
              final passenger = passengers[index];
              final key = passenger.stableKey;
              final isSelected = selectedKeys.contains(key);
              return Padding(
                padding: EdgeInsets.only(
                  bottom: index < passengers.length - 1 ? 8 : 0,
                ),
                child: _PassengerChoiceCard(
                  passenger: passenger,
                  isSelected: isSelected,
                  onTap: () => onTogglePassenger(key),
                ),
              );
            }),
          ),
      ],
    );
  }
}

class _PassengerChoiceCard extends StatelessWidget {
  const _PassengerChoiceCard({
    required this.passenger,
    required this.isSelected,
    required this.onTap,
  });

  final PassengerProfile passenger;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final docString = [
      passenger.docTypeDisplay,
      '${passenger.identityPrefix} ${passenger.identityNumber}'.trim(),
      passenger.genderDisplay,
    ].where((s) => s.isNotEmpty).join(' · ');

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: GlassContainer(
        borderRadius: BorderRadius.circular(AppRadii.lg),
        backgroundColor: palette.glassPanelBg,
        borderColor: isSelected ? AppColors.emerald : palette.glassPanelBorder,
        borderWidth: isSelected ? 2 : 1,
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.emerald
                    : palette.surfaceContainerLow,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                isSelected ? Icons.check : Icons.person_outline,
                size: 16,
                color: isSelected
                    ? AppColors.onEmerald
                    : palette.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    passenger.fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodyMd(color: palette.onSurface),
                  ),
                  Text(
                    docString,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.monoSm(
                      color: palette.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              decoration: BoxDecoration(
                color: isSelected
                    ? palette.secondaryContainer
                    : palette.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppRadii.full),
              ),
              child: Text(
                isSelected ? 'Saýlandy' : 'Saýla',
                style: AppTextStyles.labelSm(
                  color: isSelected
                      ? palette.onSecondaryContainer
                      : palette.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CreatePassengerSection extends StatelessWidget {
  const _CreatePassengerSection({
    super.key,
    required this.firstNameController,
    required this.lastNameController,
    required this.dobController,
    required this.seriesController,
    required this.docNumController,
    required this.firstNameFocusNode,
    required this.lastNameFocusNode,
    required this.dobFocusNode,
    required this.seriesFocusNode,
    required this.docNumFocusNode,
    required this.selectedGender,
    required this.selectedDocType,
    required this.isSaving,
    required this.onPickDob,
    required this.onGenderChanged,
    required this.onDocTypeChanged,
    required this.onClose,
    required this.onSubmit,
  });

  final TextEditingController firstNameController;
  final TextEditingController lastNameController;
  final TextEditingController dobController;
  final TextEditingController seriesController;
  final TextEditingController docNumController;
  final FocusNode firstNameFocusNode;
  final FocusNode lastNameFocusNode;
  final FocusNode dobFocusNode;
  final FocusNode seriesFocusNode;
  final FocusNode docNumFocusNode;
  final String selectedGender;
  final String selectedDocType;
  final bool isSaving;
  final VoidCallback onPickDob;
  final ValueChanged<String> onGenderChanged;
  final ValueChanged<String> onDocTypeChanged;
  final VoidCallback onClose;
  final VoidCallback onSubmit;

  static const _docTypes = [
    'Pasport',
    'Dogluş hakynda şahadatnama',
    'Harby bilet',
  ];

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
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: palette.secondaryContainer,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.badge_outlined,
                        size: 16,
                        color: palette.onSecondaryContainer,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Täze ýolagçy döret',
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
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Hökmany',
                    style: AppTextStyles.labelSm(
                      color: palette.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: onClose,
                    behavior: HitTestBehavior.opaque,
                    child: Icon(
                      Icons.close,
                      size: 16,
                      color: palette.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _PassengerTextField(
                  label: 'Ady',
                  hintText: 'Merdan',
                  controller: firstNameController,
                  focusNode: firstNameFocusNode,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _PassengerTextField(
                  label: 'Familiýasy',
                  hintText: 'Ataýew',
                  controller: lastNameController,
                  focusNode: lastNameFocusNode,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Doglan senesi',
                      style: AppTextStyles.labelSm(
                        color: palette.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: dobController,
                      builder: (context, value, _) => GlassPickerField(
                        icon: Icons.calendar_month_rounded,
                        text: value.text.isEmpty ? '1996-05-14' : value.text,
                        onTap: onPickDob,
                        textStyle: AppTextStyles.bodySm(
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
                      'Jynsy',
                      style: AppTextStyles.labelSm(
                        color: palette.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: palette.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(AppRadii.md),
                        border: Border.all(color: palette.outlineVariant),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _GenderSegmentButton(
                              label: 'Erkek',
                              isSelected: selectedGender == 'Erkek',
                              onTap: () => onGenderChanged('Erkek'),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: _GenderSegmentButton(
                              label: 'Zenan',
                              isSelected: selectedGender == 'Zenan',
                              onTap: () => onGenderChanged('Zenan'),
                            ),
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
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Resminamanyň görnüşi',
                style: AppTextStyles.labelSm(color: palette.onSurfaceVariant),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _docTypes.map((docType) {
                  final isSelected = selectedDocType == docType;
                  return GestureDetector(
                    onTap: () => onDocTypeChanged(docType),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? palette.primary
                            : palette.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(AppRadii.full),
                        border: isSelected
                            ? null
                            : Border.all(color: palette.outlineVariant),
                      ),
                      child: Text(
                        docType,
                        style: AppTextStyles.labelSm(
                          color: isSelected
                              ? palette.onPrimary
                              : palette.onSurfaceVariant,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 4,
                child: _PassengerTextField(
                  label: 'Seriýasy',
                  hintText: 'I-AŞ',
                  controller: seriesController,
                  focusNode: seriesFocusNode,
                  isMono: true,
                  textCapitalization: TextCapitalization.characters,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 8,
                child: _PassengerTextField(
                  label: 'Resminama belgisi',
                  hintText: '492810',
                  controller: docNumController,
                  focusNode: docNumFocusNode,
                  isMono: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          DecoratedBox(
            decoration: BoxDecoration(
              color: isSaving
                  ? palette.primary.withValues(alpha: 0.72)
                  : palette.primary,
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
                onTap: isSaving ? null : onSubmit,
                borderRadius: BorderRadius.circular(AppRadii.md),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (isSaving)
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: palette.onPrimary,
                          ),
                        )
                      else ...[
                        Icon(
                          Icons.person_add_outlined,
                          size: 16,
                          color: palette.onPrimary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Ýolagçyny ýatda sakla',
                          style: AppTextStyles.labelLg(
                            color: palette.onPrimary,
                          ),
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

class _PassengerTextField extends StatefulWidget {
  const _PassengerTextField({
    required this.label,
    required this.hintText,
    required this.controller,
    required this.focusNode,
    this.isMono = false,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
  });

  final String label;
  final String hintText;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isMono;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;

  @override
  State<_PassengerTextField> createState() => _PassengerTextFieldState();
}

class _PassengerTextFieldState extends State<_PassengerTextField> {
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_handleFocusChange);
  }

  @override
  void didUpdateWidget(covariant _PassengerTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_handleFocusChange);
      widget.focusNode.addListener(_handleFocusChange);
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_handleFocusChange);
    super.dispose();
  }

  void _handleFocusChange() {
    if (mounted && _isFocused != widget.focusNode.hasFocus) {
      setState(() => _isFocused = widget.focusNode.hasFocus);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textStyle = widget.isMono
        ? AppTextStyles.monoMd(color: palette.onSurface)
        : AppTextStyles.bodyMd(color: palette.onSurface);
    final hintStyle = widget.isMono
        ? AppTextStyles.monoMd(color: palette.onSurfaceVariant)
        : AppTextStyles.bodyMd(color: palette.onSurfaceVariant);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: AppTextStyles.labelSm(color: palette.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
        AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color: palette.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: Border.all(
              color: _isFocused ? palette.primary : palette.outlineVariant,
            ),
            boxShadow: _isFocused
                ? [
                    BoxShadow(
                      color: palette.primary,
                      spreadRadius: 2,
                      blurRadius: 0,
                    ),
                  ]
                : null,
          ),
          child: TextField(
            controller: widget.controller,
            focusNode: widget.focusNode,
            keyboardType: widget.keyboardType,
            textCapitalization: widget.textCapitalization,
            inputFormatters: widget.inputFormatters,
            style: textStyle,
            cursorColor: palette.primary,
            decoration: InputDecoration(
              hintText: widget.hintText,
              hintStyle: hintStyle,
              border: InputBorder.none,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _GenderSegmentButton extends StatelessWidget {
  const _GenderSegmentButton({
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
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? palette.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadii.sm),
        ),
        alignment: Alignment.center,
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

class _BottomCheckoutBar extends StatelessWidget {
  const _BottomCheckoutBar({
    required this.selectedCount,
    required this.requiredCount,
    required this.selectedNamesText,
    required this.totalPriceText,
    required this.buttonLabel,
    required this.onViewTicket,
  });

  final int selectedCount;
  final int requiredCount;
  final String selectedNamesText;
  final String totalPriceText;
  final String buttonLabel;
  final VoidCallback onViewTicket;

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
                      '$selectedCount / $requiredCount ýolagçy saýlandy',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleMd(
                        color: palette.onSurface,
                        tabular: true,
                      ),
                    ),
                    Text(
                      selectedNamesText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySm(
                        color: palette.onSurfaceVariant,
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
          SizedBox(
            width: double.infinity,
            child: DecoratedBox(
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
                  onTap: onViewTicket,
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.confirmation_number_outlined,
                          size: 16,
                          color: AppColors.onEmerald,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            buttonLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.labelLg(),
                          ),
                        ),
                      ],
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
