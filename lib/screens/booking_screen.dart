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

/// Final booking confirmation screen wired to `POST /api/checkout/book`
/// and external bank payment via [UrlLauncherGateway].
class BookingScreen extends ConsumerStatefulWidget {
  const BookingScreen({
    super.key,
    required this.draft,
    this.selectedPassengers = const [],
    this.extras,
  });

  final CheckoutBookingDraft draft;
  final List<PassengerProfile> selectedPassengers;
  final CheckoutExtras? extras;

  @override
  ConsumerState<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends ConsumerState<BookingScreen> {
  late final CheckoutExtras _extras;
  late String _beddingType;
  late bool _hasMediaWifi;
  late bool _hasHygienicSupplies;

  late final TextEditingController _phoneController;
  late final TextEditingController _emailController;

  BookTicketResponse? _bookingResult;
  bool _isSubmitting = false;
  String? _inlineError;

  @override
  void initState() {
    super.initState();
    _extras = widget.extras ?? CheckoutExtras.fromJson(const {});
    _beddingType = widget.draft.beddingType;
    _hasMediaWifi = widget.draft.hasMediaWifi;
    _hasHygienicSupplies = widget.draft.hasHygienicSupplies;

    final sessionPhone = ref.read(sessionNotifierProvider).phoneDigits ?? '';
    final initialPhone = widget.draft.defaultPhone.isNotEmpty
        ? widget.draft.defaultPhone
        : sessionPhone;
    _phoneController = TextEditingController(text: initialPhone);
    _emailController = TextEditingController(text: widget.draft.defaultEmail);
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  int get _extrasTotal => _extras.extrasTotal(
        beddingType: _beddingType,
        hasMediaWifi: _hasMediaWifi,
        hasHygienicSupplies: _hasHygienicSupplies,
      );

  void _submitBooking() {
    if (_isSubmitting) return;
    unawaited(
      _performSubmit().catchError((Object e, StackTrace st) {
        debugPrint('BookTicket error: $e\n$st');
        if (mounted) {
          setState(() {
            _isSubmitting = false;
            _inlineError = 'Bron edilende garaşylmadyk näsazlyk ýüze çykdy.';
          });
        }
      }),
    );
  }

  Future<void> _performSubmit() async {
    final phone8 = normalizeTurkmenPhone(_phoneController.text);
    if (phone8 == null) {
      setState(() {
        _inlineError =
            'Telefon belgisi başynda 993 bolmazdan 8 san bolmaly (mysal: 65254766).';
      });
      return;
    }
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() {
        _inlineError = 'Dogry e-poçta salgysyny giriziň.';
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isSubmitting = true;
      _inlineError = null;
    });

    final totalPriceTmt = widget.draft.basePriceTmt > 0
        ? (widget.draft.basePriceTmt + _extrasTotal) *
            widget.draft.seats.length
        : 0.0;
    final request = BookTicketRequest(
      checkoutHref: widget.draft.checkoutHref,
      tripId: widget.draft.tripId,
      journeyId: widget.draft.journeyId,
      seatId: widget.draft.seatId,
      trainWagonId: widget.draft.trainWagonId,
      wagonTypeId: widget.draft.wagonTypeId,
      seats: [
        for (var i = 0; i < widget.draft.seats.length; i++)
          BookingSeat(
            seatId: widget.draft.seats[i].seatId,
            trainWagonId: widget.draft.seats[i].trainWagonId,
            wagonTypeId: widget.draft.seats[i].wagonTypeId,
            wagonNumber: widget.draft.seats[i].wagonNumber,
            seatLabel: widget.draft.seats[i].seatLabel,
            passengerName: i < widget.selectedPassengers.length
                ? widget.selectedPassengers[i].fullName
                : '',
          ),
      ],
      phoneDigits: phone8,
      email: email,
      beddingType: _beddingType,
      hasMediaWifi: _hasMediaWifi,
      hasHygienicSupplies: _hasHygienicSupplies,
      ticketPrice: totalPriceTmt,
    );

    final result = await ref
        .read(bookingControllerProvider.notifier)
        .submitBooking(request);
    if (!mounted) return;

    switch (result) {
      case Ok(:final value):
        setState(() {
          _isSubmitting = false;
          _bookingResult = value;
          _inlineError = null;
        });
        showAppAlert(
          context,
          'Bron döredildi: ${value.bookingNumber}',
        );
        // Site (Python prototipi) gibi: rezervasyon bitince otomatik olarak
        // gercek odeme (banka) sayfasina yonlendir.
        if (value.preferredPaymentUrl.isNotEmpty) {
          unawaited(_performOpenPayment(value.preferredPaymentUrl));
        }
      case Err(:final failure):
        final message = describeApiFailure(failure);
        setState(() {
          _isSubmitting = false;
          _inlineError = message;
        });
        showAppAlert(context, message, isError: true);
    }
  }

  void _openPaymentUrl() {
    final result = _bookingResult;
    if (result == null) return;
    final url = result.preferredPaymentUrl;
    if (url.isEmpty) {
      showAppAlert(
        context,
        'Töleg salgysy tapylmady.',
        isError: true,
      );
      return;
    }
    unawaited(_performOpenPayment(url));
  }

  Future<void> _performOpenPayment(String url) async {
    final gateway = ref.read(urlLauncherGatewayProvider);
    final outcome = await gateway.openExternalUrl(url);
    if (!mounted) return;

    if (outcome case Err(:final failure)) {
      final msg = switch (failure) {
        InvalidUrlFailure(:final url) => 'Nädogry töleg salgysy: $url',
        LaunchRejectedFailure() => 'Brauzer töleg sahypasyny açyp bilmedi.',
      };
      showAppAlert(context, msg, isError: true);
    }
  }

  void _goToTickets() {
    clearAppAlerts();
    ref.invalidate(ticketsNotifierProvider);
    ref.read(homeTabIndexProvider.notifier).selectTab(2);
    Navigator.of(context).popUntil((route) => route.isFirst);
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
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                _BookingHeader(
                  trainCode: widget.draft.trainCode,
                  subtitle: widget.draft.seats.length == 1
                      ? 'Wagon ${widget.draft.seats.first.wagonNumber.padLeft(2, '0')} · '
                          '${widget.draft.wagonTypeTitle} · '
                          'Orun ${widget.draft.seats.first.seatLabel.padLeft(2, '0')}'
                      : '${widget.draft.wagonTypeTitle} · ${widget.draft.seatsSummary}',
                  onBack: () => Navigator.of(context).pop(),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      8,
                      16,
                      32 + bottomInset,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_bookingResult != null) ...[
                          _BookingSuccessCard(
                            response: _bookingResult!,
                            onPayNow: _openPaymentUrl,
                            onViewTickets: _goToTickets,
                          ),
                          const SizedBox(height: 16),
                        ],
                        _SummaryGlassCard(
                          draft: widget.draft,
                          passengers: widget.selectedPassengers,
                          extrasTotal: _extrasTotal,
                        ),
                        const SizedBox(height: 16),
                        if (_bookingResult == null) ...[
                          _ExtrasCard(
                            extras: _extras,
                            beddingType: _beddingType,
                            hasMediaWifi: _hasMediaWifi,
                            hasHygienicSupplies: _hasHygienicSupplies,
                            onBeddingChanged: (val) =>
                                setState(() => _beddingType = val),
                            onMediaWifiChanged: (val) =>
                                setState(() => _hasMediaWifi = val),
                            onHygienicChanged: (val) =>
                                setState(() => _hasHygienicSupplies = val),
                          ),
                          const SizedBox(height: 16),
                          _ContactInfoCard(
                            phoneController: _phoneController,
                            emailController: _emailController,
                            errorMessage: _inlineError,
                          ),
                          const SizedBox(height: 16),
                          _BookSubmitButton(
                            isLoading: _isSubmitting,
                            basePrice: widget.draft.basePriceTmt,
                            extrasTotal: _extrasTotal,
                            onPressed: _submitBooking,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BookingHeader extends StatelessWidget {
  const _BookingHeader({
    required this.trainCode,
    required this.subtitle,
    required this.onBack,
  });

  final String trainCode;
  final String subtitle;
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
            color: palette.cardShadowColor,
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            GestureDetector(
              onTap: onBack,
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
                padding: const EdgeInsets.all(10),
                child: Icon(
                  Icons.arrow_back,
                  size: 16,
                  color: palette.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (trainCode.isNotEmpty) ...[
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
                      ],
                      Expanded(
                        child: Text(
                          'Bron we töleg',
                          style: AppTextStyles.headlineTitleMd(
                            color: palette.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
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
          ],
        ),
      ),
    );
  }
}

class _SummaryGlassCard extends StatelessWidget {
  const _SummaryGlassCard({
    required this.draft,
    required this.passengers,
    required this.extrasTotal,
  });

  final CheckoutBookingDraft draft;
  final List<PassengerProfile> passengers;
  final int extrasTotal;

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
          color: palette.cardShadowColor,
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
      ],
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Saýlanan orun',
            style: AppTextStyles.headlineTitleMd(color: palette.onSurface),
          ),
          const SizedBox(height: 10),
          _SummaryRow(
            label: 'Otly / Wagon',
            value:
                '${draft.trainCode} · ${draft.wagonTypeTitle}',
          ),
          const SizedBox(height: 6),
          _SummaryRow(
            label: 'Orun',
            value: draft.seats.map((s) => s.displayLabel).join(', '),
          ),
          if (passengers.isNotEmpty) ...[
            const SizedBox(height: 6),
            _SummaryRow(
              label: 'Ýolagçy',
              value: passengers.map((p) => p.fullName).join(', '),
            ),
          ],
          if (draft.basePriceTmt > 0) ...[
            const SizedBox(height: 6),
            _SummaryRow(
              label: 'Bilet bahasy',
              value: '${formatTmtAmount(draft.basePriceTmt)} TMT',
            ),
          ],
          const SizedBox(height: 6),
          _SummaryRow(
            label: 'Goşmaça hyzmatlar',
            value: '+$extrasTotal TMT',
          ),
          if (draft.basePriceTmt > 0) ...[
            const SizedBox(height: 6),
            _SummaryRow(
              label: 'Jemi töleg',
              value: '${formatTmtAmount(draft.basePriceTmt + extrasTotal)} TMT',
            ),
          ],
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: AppTextStyles.bodySm(color: palette.onSurfaceVariant),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: AppTextStyles.bodyMd(
              color: palette.onSurface,
              tabular: true,
            ),
          ),
        ),
      ],
    );
  }
}

class _ExtrasCard extends StatelessWidget {
  const _ExtrasCard({
    required this.extras,
    required this.beddingType,
    required this.hasMediaWifi,
    required this.hasHygienicSupplies,
    required this.onBeddingChanged,
    required this.onMediaWifiChanged,
    required this.onHygienicChanged,
  });

  final CheckoutExtras extras;
  final String beddingType;
  final bool hasMediaWifi;
  final bool hasHygienicSupplies;
  final ValueChanged<String> onBeddingChanged;
  final ValueChanged<bool> onMediaWifiChanged;
  final ValueChanged<bool> onHygienicChanged;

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
          color: palette.cardShadowColor,
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
      ],
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Goşmaça hyzmatlar',
            style: AppTextStyles.headlineTitleMd(color: palette.onSurface),
          ),
          const SizedBox(height: 10),
          for (final opt in extras.beddingOptions)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GestureDetector(
                onTap: () => onBeddingChanged(opt.value),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: opt.value == beddingType
                        ? palette.secondaryContainer
                        : palette.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(AppRadii.md),
                    border: Border.all(
                      color: opt.value == beddingType
                          ? AppColors.emerald
                          : palette.outlineVariant,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        opt.title,
                        style: AppTextStyles.bodyMd(
                          color: opt.value == beddingType
                              ? palette.onSecondaryContainer
                              : palette.onSurface,
                        ),
                      ),
                      Text(
                        '+${opt.amount} TMT',
                        style: AppTextStyles.monoSm(
                          color: opt.value == beddingType
                              ? palette.onSecondaryContainer
                              : palette.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Material(
            color: Colors.transparent,
            child: SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Media & Wi-Fi',
              style: AppTextStyles.bodyMd(color: palette.onSurface),
            ),
            subtitle: Text(
              '+${extras.mediaWifiAmountYes} TMT',
              style: AppTextStyles.monoSm(color: palette.onSurfaceVariant),
            ),
            value: hasMediaWifi,
            activeTrackColor: AppColors.emerald,
            onChanged: onMediaWifiChanged,
            ),
          ),
          Material(
            color: Colors.transparent,
            child: SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Arassaçylyk toplumy',
              style: AppTextStyles.bodyMd(color: palette.onSurface),
            ),
            subtitle: Text(
              '+${extras.hygienicAmountYes} TMT',
              style: AppTextStyles.monoSm(color: palette.onSurfaceVariant),
            ),
            value: hasHygienicSupplies,
            activeTrackColor: AppColors.emerald,
            onChanged: onHygienicChanged,
            ),
          ),
        ],
      ),
    );
  }
}

class _ContactInfoCard extends StatelessWidget {
  const _ContactInfoCard({
    required this.phoneController,
    required this.emailController,
    required this.errorMessage,
  });

  final TextEditingController phoneController;
  final TextEditingController emailController;
  final String? errorMessage;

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
          color: palette.cardShadowColor,
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
      ],
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Habarlaşmak üçin',
            style: AppTextStyles.headlineTitleMd(color: palette.onSurface),
          ),
          if (errorMessage != null && errorMessage!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: palette.error.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadii.md),
                border: Border.all(
                  color: palette.error.withValues(alpha: 0.45),
                ),
              ),
              child: Text(
                errorMessage!,
                style: AppTextStyles.bodySm(color: palette.error),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            'Telefon (+993)',
            style: AppTextStyles.labelSm(color: palette.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: palette.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(AppRadii.md),
              border: Border.all(color: palette.outlineVariant),
            ),
            child: TextField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              style: AppTextStyles.monoMd(color: palette.onSurface),
              decoration: const InputDecoration(
                hintText: 'XXXXXXXX',
                border: InputBorder.none,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'E-poçta',
            style: AppTextStyles.labelSm(color: palette.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: palette.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(AppRadii.md),
              border: Border.all(color: palette.outlineVariant),
            ),
            child: TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              style: AppTextStyles.bodyMd(color: palette.onSurface),
              decoration: const InputDecoration(
                hintText: 'user@gmail.com',
                border: InputBorder.none,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BookSubmitButton extends StatelessWidget {
  const _BookSubmitButton({
    required this.isLoading,
    required this.basePrice,
    required this.extrasTotal,
    required this.onPressed,
  });

  final bool isLoading;
  final double basePrice;
  final int extrasTotal;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isLoading
            ? AppColors.emerald.withValues(alpha: 0.72)
            : AppColors.emerald,
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadii.md),
        child: InkWell(
          onTap: isLoading ? null : onPressed,
          borderRadius: BorderRadius.circular(AppRadii.md),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (isLoading)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.onEmerald,
                    ),
                  )
                else ...[
                  const Icon(
                    Icons.lock_outline,
                    size: 18,
                    color: AppColors.onEmerald,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    basePrice > 0
                        ? 'Bilet al (${formatTmtAmount(basePrice + extrasTotal)} TMT)'
                        : 'Bilet al (goşmaça +$extrasTotal TMT)',
                    style: AppTextStyles.labelLg(),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BookingSuccessCard extends StatelessWidget {
  const _BookingSuccessCard({
    required this.response,
    required this.onPayNow,
    required this.onViewTickets,
  });

  final BookTicketResponse response;
  final VoidCallback onPayNow;
  final VoidCallback onViewTickets;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return AppLottieShowcaseCard(
      assetPath: AppAnimations.ticketValidated,
      animationHeight: 170,
      repeat: false,
      borderColor: AppColors.emerald,
      borderWidth: 2,
      fallbackIcon: Icons.check_circle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.check_circle_rounded,
                color: palette.secondary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Bron döredildi!',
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
                  color: palette.primary,
                  borderRadius: BorderRadius.circular(AppRadii.sm),
                ),
                child: Text(
                  response.bookingNumber,
                  style: AppTextStyles.monoMd(color: palette.onPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Bank tölegini tamamlamak üçin aşakdaky düwmä basyň. Tölegden soň bilet "Biletlerim" bölüminde peýda bolar.',
            style: AppTextStyles.bodySm(color: palette.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.emerald,
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadii.md),
              child: InkWell(
                onTap: onPayNow,
                borderRadius: BorderRadius.circular(AppRadii.md),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.open_in_new,
                        size: 18,
                        color: AppColors.onEmerald,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Töleg et (Bank sahypasy)',
                        style: AppTextStyles.labelLg(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onViewTickets,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.lightPrimary,
              side: const BorderSide(color: AppColors.lightOutlineVariant),
            ),
            icon: const Icon(Icons.confirmation_number_outlined, size: 18),
            label: const Text('Biletlerime git'),
          ),
        ],
      ),
    );
  }
}
