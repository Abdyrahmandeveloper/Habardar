import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../widgets/liquid_glass.dart';
import 'seat_selection_screen.dart';

class _Passenger {
  const _Passenger({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.dob,
    required this.gender,
    required this.docType,
    required this.series,
    required this.docNum,
  });

  final int id;
  final String firstName;
  final String lastName;
  final String dob;
  final String gender;
  final String docType;
  final String series;
  final String docNum;

  String get fullName => '$firstName $lastName';
}

/// Passenger selection & creation screen faithfully matching `code_passenger.html`
/// with full light & dark mode support.
class PassengerScreen extends StatefulWidget {
  const PassengerScreen({
    super.key,
    this.trainCode = '062Ş',
    this.wagonClass = 'Kupe',
    this.unitPriceTmt = 85,
    this.requiredPassengers = 2,
  });

  final String trainCode;
  final String wagonClass;
  final int unitPriceTmt;
  final int requiredPassengers;

  @override
  State<PassengerScreen> createState() => _PassengerScreenState();
}

class _PassengerScreenState extends State<PassengerScreen>
    with SingleTickerProviderStateMixin {
  final GlobalKey _formSectionKey = GlobalKey();

  late final List<_Passenger> _passengers;
  late final Set<int> _selectedIds;

  bool _isCreateFormOpen = false;
  _Passenger? _morphingPassenger;
  late final AnimationController _morphController;

  String _selectedGender = 'Erkek';
  String _selectedDocType = 'Pasport';
  bool _isSavedBannerVisible = false;
  Timer? _savedTimer;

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
    _passengers = [
      const _Passenger(
        id: 1,
        firstName: 'Merdan',
        lastName: 'Ataýew',
        dob: '1994-03-18',
        gender: 'Erkek',
        docType: 'Pasport',
        series: 'I-AŞ',
        docNum: '492810',
      ),
      const _Passenger(
        id: 2,
        firstName: 'Aýna',
        lastName: 'Ataýewa',
        dob: '1996-08-22',
        gender: 'Zenan',
        docType: 'Pasport',
        series: 'I-AŞ',
        docNum: '518392',
      ),
    ];
    _selectedIds = {
      for (final p in _passengers.take(widget.requiredPassengers)) p.id,
    };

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
            _passengers.add(_morphingPassenger!);
            _morphingPassenger = null;
            _isCreateFormOpen = false;
          });
          _morphController.reset();
        }
      });
  }

  @override
  void dispose() {
    _savedTimer?.cancel();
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

  int get _totalPrice => widget.unitPriceTmt * widget.requiredPassengers;

  String get _seatNumbersLabel {
    final seats = List.generate(
      widget.requiredPassengers,
      (index) => (7 + index).toString().padLeft(2, '0'),
    ).join(', ');
    return 'Wagon 02 · ${widget.wagonClass} · Orunlar $seats';
  }

  void _togglePassenger(int id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _openCreateForm() {
    if (_morphingPassenger != null) return;
    if (!_isCreateFormOpen) {
      setState(() => _isCreateFormOpen = true);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final targetContext = _formSectionKey.currentContext;
      if (targetContext != null) {
        Scrollable.ensureVisible(
          targetContext,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
          alignment: 0.5,
        );
      }
      _firstNameFocusNode.requestFocus();
    });
  }

  void _closeCreateForm() {
    if (_morphingPassenger != null) return;
    FocusScope.of(context).unfocus();
    setState(() => _isCreateFormOpen = false);
  }

  Future<void> _pickDob() async {
    final initial = DateTime.tryParse(_dobController.text) ??
        DateTime(1996, 5, 14);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1920),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) {
      final month = picked.month.toString().padLeft(2, '0');
      final day = picked.day.toString().padLeft(2, '0');
      setState(() {
        _dobController.text = '${picked.year}-$month-$day';
      });
    }
  }

  void _saveNewPassenger() {
    if (_morphingPassenger != null) return;
    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final dob = _dobController.text.trim();
    final series = _seriesController.text.trim().toUpperCase();
    final docNum = _docNumController.text.trim();

    if (firstName.isEmpty ||
        lastName.isEmpty ||
        series.isEmpty ||
        docNum.isEmpty) {
      return;
    }

    final newId = _passengers.length + 1;
    final newPassenger = _Passenger(
      id: newId,
      firstName: firstName,
      lastName: lastName,
      dob: dob.isEmpty ? '1996-05-14' : dob,
      gender: _selectedGender,
      docType: _selectedDocType,
      series: series,
      docNum: docNum,
    );

    setState(() {
      _morphingPassenger = newPassenger;
      _selectedIds.add(newId);
      _firstNameController.clear();
      _lastNameController.clear();
      _dobController.text = '1996-05-14';
      _seriesController.clear();
      _docNumController.clear();
    });
    FocusScope.of(context).unfocus();
    _morphController.forward(from: 0);
  }

  void _onSaveTicketPressed() {
    _savedTimer?.cancel();
    setState(() => _isSavedBannerVisible = true);
    _savedTimer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) {
        setState(() => _isSavedBannerVisible = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final allDisplayedPassengers = [
      ..._passengers,
      ?_morphingPassenger,
    ];
    final selectedPassengers = allDisplayedPassengers
        .where((p) => _selectedIds.contains(p.id))
        .toList();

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
                  trainCode: widget.trainCode,
                  subtitle: _seatNumbersLabel,
                  totalPriceText: '$_totalPrice TMT',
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
                          passengers: _passengers,
                          selectedIds: _selectedIds,
                          onTogglePassenger: _togglePassenger,
                          onAddNewTap: _openCreateForm,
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
                                      onPickDob: _pickDob,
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
                  totalPriceText: '$_totalPrice TMT',
                  isSaved: _isSavedBannerVisible,
                  onSaveTicket: _onSaveTicketPressed,
                  onViewTicket: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SeatSelectionScreen(
                          trainCode: widget.trainCode,
                          initialClass: widget.wagonClass,
                        ),
                      ),
                    );
                  },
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
    required this.passengers,
    required this.selectedIds,
    required this.onTogglePassenger,
    required this.onAddNewTap,
  });

  final int requiredPassengers;
  final List<_Passenger> passengers;
  final Set<int> selectedIds;
  final ValueChanged<int> onTogglePassenger;
  final VoidCallback onAddNewTap;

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
        Column(
          children: List.generate(passengers.length, (index) {
            final passenger = passengers[index];
            final isSelected = selectedIds.contains(passenger.id);
            return Padding(
              padding: EdgeInsets.only(
                bottom: index < passengers.length - 1 ? 8 : 0,
              ),
              child: _PassengerChoiceCard(
                passenger: passenger,
                isSelected: isSelected,
                onTap: () => onTogglePassenger(passenger.id),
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

  final _Passenger passenger;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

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
                    '${passenger.docType} · ${passenger.series} ${passenger.docNum} · ${passenger.gender}',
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
                child: _PassengerTextField(
                  label: 'Doglan senesi',
                  hintText: '1996-05-14',
                  controller: dobController,
                  focusNode: dobFocusNode,
                  readOnly: true,
                  tabular: true,
                  horizontalPadding: 10,
                  onTap: onPickDob,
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
              color: palette.primary,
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
                onTap: onSubmit,
                borderRadius: BorderRadius.circular(AppRadii.md),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.person_add_outlined,
                        size: 16,
                        color: palette.onPrimary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Ýolagçyny ýatda sakla',
                        style: AppTextStyles.labelLg(color: palette.onPrimary),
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

class _PassengerTextField extends StatefulWidget {
  const _PassengerTextField({
    required this.label,
    required this.hintText,
    required this.controller,
    required this.focusNode,
    this.readOnly = false,
    this.tabular = false,
    this.isMono = false,
    this.horizontalPadding = 12,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.onTap,
  });

  final String label;
  final String hintText;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool readOnly;
  final bool tabular;
  final bool isMono;
  final double horizontalPadding;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final VoidCallback? onTap;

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
        : AppTextStyles.bodyMd(
            color: palette.onSurface,
            tabular: widget.tabular,
          );
    final hintStyle = widget.isMono
        ? AppTextStyles.monoMd(color: palette.onSurfaceVariant)
        : AppTextStyles.bodyMd(
            color: palette.onSurfaceVariant,
            tabular: widget.tabular,
          );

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
            readOnly: widget.readOnly,
            onTap: widget.onTap,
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
              contentPadding: EdgeInsets.symmetric(
                horizontal: widget.horizontalPadding,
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
    required this.isSaved,
    required this.onSaveTicket,
    required this.onViewTicket,
  });

  final int selectedCount;
  final int requiredCount;
  final String selectedNamesText;
  final String totalPriceText;
  final bool isSaved;
  final VoidCallback onSaveTicket;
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
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: onSaveTicket,
                  behavior: HitTestBehavior.opaque,
                  child: GlassContainer(
                    borderRadius: BorderRadius.circular(AppRadii.md),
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.bookmark_border,
                          size: 16,
                          color: palette.onSurface,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            isSaved ? 'Ýatda saklandy' : 'Ýatda sakla',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.labelLg(
                              color: palette.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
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
                                'Bileti gör',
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
        ],
      ),
    );
  }
}
