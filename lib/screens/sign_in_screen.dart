import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/failure.dart';
import '../core/result.dart';
import '../core/stations.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/app_lottie.dart';
import '../widgets/feedback_helpers.dart';
import '../widgets/liquid_glass.dart';

/// Mobile sign-in screen wired to `/api/auth/send-phone` and `/api/auth/verify-otp`
/// while preserving the Liquid Glass light & dark UI.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  static const int _resendCooldownSeconds = 45;

  bool _isOtpStep = false;
  bool _isSubmitting = false;
  String? _inlineError;
  String _activePhone8 = '';
  int _resendSecondsRemaining = 0;
  Timer? _resendTimer;

  late final TextEditingController _phoneController;
  late final FocusNode _phoneFocusNode;
  bool _isPhoneFocused = false;

  late final List<TextEditingController> _otpControllers;
  late final List<FocusNode> _otpFocusNodes;
  late final List<bool> _otpFocusedStates;

  @override
  void initState() {
    super.initState();
    _phoneController = TextEditingController();
    _phoneFocusNode = FocusNode()
      ..addListener(() {
        if (mounted && _isPhoneFocused != _phoneFocusNode.hasFocus) {
          setState(() => _isPhoneFocused = _phoneFocusNode.hasFocus);
        }
      });

    _otpControllers = List.generate(6, (_) => TextEditingController());
    _otpFocusedStates = List.filled(6, false);
    _otpFocusNodes = List.generate(6, (index) {
      final node = FocusNode();
      node.addListener(() {
        if (mounted && _otpFocusedStates[index] != node.hasFocus) {
          setState(() => _otpFocusedStates[index] = node.hasFocus);
        }
      });
      return node;
    });
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _phoneController.dispose();
    _phoneFocusNode.dispose();
    for (final controller in _otpControllers) {
      controller.dispose();
    }
    for (final node in _otpFocusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  String get _formattedPhone => formatTurkmenPhoneDisplay(_activePhone8);

  void _startResendTimer() {
    _resendTimer?.cancel();
    setState(() => _resendSecondsRemaining = _resendCooldownSeconds);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSecondsRemaining <= 1) {
        timer.cancel();
        setState(() => _resendSecondsRemaining = 0);
      } else {
        setState(() => _resendSecondsRemaining--);
      }
    });
  }

  void _submitPhone() {
    if (_isSubmitting) return;
    unawaited(
      _performSendPhone().catchError((Object e, StackTrace st) {
        debugPrint('SendPhone error: $e\n$st');
        if (mounted) {
          setState(() {
            _isSubmitting = false;
            _inlineError = 'SMS iberilende garaşylmadyk näsazlyk ýüze çykdy.';
          });
        }
      }),
    );
  }

  Future<void> _performSendPhone({bool isResend = false}) async {
    final phone8 = normalizeTurkmenPhone(_phoneController.text);
    if (phone8 == null) {
      setState(() {
        _inlineError =
            'Başynda 993 bolmazdan 8 belgili telefon nomeriňizi giriziň.';
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isSubmitting = true;
      _inlineError = null;
      _activePhone8 = phone8;
    });

    final result =
        await ref.read(sessionNotifierProvider.notifier).sendPhone(phone8);
    if (!mounted) return;

    switch (result) {
      case Ok(:final value):
        if (!value.ok) {
          setState(() {
            _isSubmitting = false;
            _inlineError = value.responseSnippet.isNotEmpty
                ? value.responseSnippet
                : 'SMS iberilip bilinmedi.';
          });
          return;
        }
        setState(() {
          _isSubmitting = false;
          _isOtpStep = true;
          _inlineError = null;
          if (!isResend) {
            for (final c in _otpControllers) {
              c.clear();
            }
          }
        });
        _startResendTimer();
        showAppAlert(
          context,
          'Tassyklama kody $_formattedPhone belgisine iberildi.',
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _otpFocusNodes.first.requestFocus();
          }
        });
      case Err(:final failure):
        final message = describeApiFailure(failure);
        setState(() {
          _isSubmitting = false;
          _inlineError = message;
        });
        showAppAlert(context, message, isError: true);
    }
  }

  void _resendSms() {
    if (_isSubmitting || _resendSecondsRemaining > 0) return;
    unawaited(
      _performSendPhone(isResend: true).catchError((Object e, StackTrace st) {
        debugPrint('ResendPhone error: $e\n$st');
        if (mounted) {
          setState(() => _isSubmitting = false);
        }
      }),
    );
  }

  void _goToPhoneStep() {
    if (_isSubmitting) return;
    _resendTimer?.cancel();
    setState(() {
      _isOtpStep = false;
      _inlineError = null;
      _resendSecondsRemaining = 0;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _phoneFocusNode.requestFocus();
      }
    });
  }

  void _verifyOtp() {
    if (_isSubmitting) return;
    unawaited(
      _performVerifyOtp().catchError((Object e, StackTrace st) {
        debugPrint('VerifyOtp error: $e\n$st');
        if (mounted) {
          setState(() {
            _isSubmitting = false;
            _inlineError = 'Kod barlananda garaşylmadyk näsazlyk ýüze çykdy.';
          });
        }
      }),
    );
  }

  Future<void> _performVerifyOtp() async {
    final otp = _otpControllers.map((c) => c.text.trim()).join();
    if (otp.length != 6 || !RegExp(r'^\d{6}$').hasMatch(otp)) {
      setState(() {
        _inlineError = '6 belgili tassyklama koduny doly giriziň.';
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isSubmitting = true;
      _inlineError = null;
    });

    final result = await ref.read(sessionNotifierProvider.notifier).verifyOtp(
          phone8: _activePhone8,
          otp: otp,
        );
    if (!mounted) return;

    switch (result) {
      case Ok(:final value):
        if (value.ok) {
          setState(() => _isSubmitting = false);
          clearAppAlerts();
        } else {
          final msg = value.message.isNotEmpty
              ? value.message
              : 'Kod tassyklanyp bilinmedi';
          setState(() {
            _isSubmitting = false;
            _inlineError = msg;
          });
          showAppAlert(context, msg, isError: true);
        }
      case Err(:final failure):
        final msg = describeApiFailure(failure);
        setState(() {
          _isSubmitting = false;
          _inlineError = msg;
        });
        showAppAlert(context, msg, isError: true);
    }
  }

  void _handleOtpChanged(int index, String value) {
    if (value.length > 1) {
      final digits = value.replaceAll(RegExp(r'\D'), '');
      for (var i = 0; i < 6; i++) {
        _otpControllers[i].text = i < digits.length ? digits[i] : '';
      }
      if (digits.length >= 6) {
        _otpFocusNodes.last.requestFocus();
      }
      return;
    }
    if (value.isNotEmpty && index < 5) {
      _otpFocusNodes[index + 1].requestFocus();
    }
    if (_inlineError != null) {
      setState(() => _inlineError = null);
    }

    final otp = _otpControllers.map((c) => c.text.trim()).join();
    if (otp.length == 6 &&
        RegExp(r'^\d{6}$').hasMatch(otp) &&
        !_isSubmitting) {
      _verifyOtp();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final sessionNotice =
        ref.watch(sessionNotifierProvider.select((s) => s.noticeMessage));
    final displayError = _inlineError ?? sessionNotice;

    return Scaffold(
      backgroundColor: palette.surface,
      body: Stack(
        children: [
          const Positioned.fill(child: LiquidCanvasBackground()),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 24,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - 48)
                          .clamp(0, double.infinity),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _MobileBrandHeader(),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: _AuthCard(
                            isOtpStep: _isOtpStep,
                            isLoading: _isSubmitting,
                            errorMessage: displayError,
                            resendSecondsRemaining: _resendSecondsRemaining,
                            phoneController: _phoneController,
                            phoneFocusNode: _phoneFocusNode,
                            isPhoneFocused: _isPhoneFocused,
                            formattedPhone: _formattedPhone,
                            otpControllers: _otpControllers,
                            otpFocusNodes: _otpFocusNodes,
                            otpFocusedStates: _otpFocusedStates,
                            onContinue: _submitPhone,
                            onEditPhone: _goToPhoneStep,
                            onResend: _resendSms,
                            onOtpChanged: _handleOtpChanged,
                            onVerify: _verifyOtp,
                          ),
                        ),
                        const _MobileFooter(),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _MobileBrandHeader extends StatelessWidget {
  const _MobileBrandHeader();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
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
                    color: palette.cardShadowColor,
                    blurRadius: 14,
                    spreadRadius: -2,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: const ClipOval(
                child: AppLottie(
                  assetPath: AppAnimations.logoMorph,
                  size: 32,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Demirýol',
              style: AppTextStyles.headlineTitleLg(
                color: palette.onSurface,
                tabular: false,
              ),
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ThemeTogglePillButton(),
            const SizedBox(width: 8),
            GlassContainer(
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
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Text(
                '+993',
                style: AppTextStyles.labelSm(color: palette.onSurface),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _AuthCard extends StatelessWidget {
  const _AuthCard({
    required this.isOtpStep,
    required this.isLoading,
    required this.errorMessage,
    required this.resendSecondsRemaining,
    required this.phoneController,
    required this.phoneFocusNode,
    required this.isPhoneFocused,
    required this.formattedPhone,
    required this.otpControllers,
    required this.otpFocusNodes,
    required this.otpFocusedStates,
    required this.onContinue,
    required this.onEditPhone,
    required this.onResend,
    required this.onOtpChanged,
    required this.onVerify,
  });

  final bool isOtpStep;
  final bool isLoading;
  final String? errorMessage;
  final int resendSecondsRemaining;
  final TextEditingController phoneController;
  final FocusNode phoneFocusNode;
  final bool isPhoneFocused;
  final String formattedPhone;
  final List<TextEditingController> otpControllers;
  final List<FocusNode> otpFocusNodes;
  final List<bool> otpFocusedStates;
  final VoidCallback onContinue;
  final VoidCallback onEditPhone;
  final VoidCallback onResend;
  final void Function(int index, String value) onOtpChanged;
  final VoidCallback onVerify;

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
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _StepIndicator(isOtpStep: isOtpStep),
          if (errorMessage != null && errorMessage!.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: palette.error.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadii.md),
                border: Border.all(
                  color: palette.error.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline, size: 16, color: palette.error),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      errorMessage!,
                      style: AppTextStyles.bodySm(color: palette.error),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          if (!isOtpStep)
            _PhoneStepSection(
              controller: phoneController,
              focusNode: phoneFocusNode,
              isFocused: isPhoneFocused,
              isLoading: isLoading,
              onSubmit: onContinue,
            )
          else
            _OtpStepSection(
              formattedPhone: formattedPhone,
              isLoading: isLoading,
              resendSecondsRemaining: resendSecondsRemaining,
              controllers: otpControllers,
              focusNodes: otpFocusNodes,
              focusedStates: otpFocusedStates,
              onEditPhone: onEditPhone,
              onResend: onResend,
              onOtpChanged: onOtpChanged,
              onVerify: onVerify,
            ),
        ],
      ),
    );
  }
}

class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.isOtpStep});

  final bool isOtpStep;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    final pill1Bg = isOtpStep ? palette.secondaryContainer : palette.primary;
    final pill1Fg =
        isOtpStep ? palette.onSecondaryContainer : palette.onPrimary;

    final pill2Bg = isOtpStep ? palette.primary : palette.surfaceContainer;
    final pill2Fg = isOtpStep ? palette.onPrimary : palette.onSurfaceVariant;

    final label2Color =
        isOtpStep ? palette.onSurface : palette.onSurfaceVariant;

    return Row(
      children: [
        _StepPill(number: '1', backgroundColor: pill1Bg, textColor: pill1Fg),
        const SizedBox(width: 8),
        Text(
          'Telefon',
          style: AppTextStyles.labelSm(color: palette.onSurface),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: SizedBox(
            height: 1,
            child: ColoredBox(color: palette.outlineVariant),
          ),
        ),
        const SizedBox(width: 8),
        _StepPill(number: '2', backgroundColor: pill2Bg, textColor: pill2Fg),
        const SizedBox(width: 8),
        Text(
          '6 belgili kod',
          style: AppTextStyles.labelSm(color: label2Color),
        ),
      ],
    );
  }
}

class _StepPill extends StatelessWidget {
  const _StepPill({
    required this.number,
    required this.backgroundColor,
    required this.textColor,
  });

  final String number;
  final Color backgroundColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: backgroundColor,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        number,
        style: AppTextStyles.labelSm(color: textColor, tabular: true),
      ),
    );
  }
}

class _PhoneStepSection extends StatelessWidget {
  const _PhoneStepSection({
    required this.controller,
    required this.focusNode,
    required this.isFocused,
    required this.isLoading,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isFocused;
  final bool isLoading;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Demirýola giriş',
              style: AppTextStyles.headlineLgMobile(color: palette.onSurface),
            ),
            const SizedBox(height: 4),
            Text(
              '6 belgili tassyklama koduny almak üçin +993 belgiňizi giriziň.',
              style: AppTextStyles.bodyMd(color: palette.onSurfaceVariant),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Telefon belgisi',
              style: AppTextStyles.labelMd(color: palette.onSurfaceVariant),
            ),
            const SizedBox(height: 6),
            AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                color: isFocused
                    ? palette.surfaceContainerLowest
                    : palette.surfaceContainerLowest.withValues(
                        alpha: palette.isDark ? 0.65 : 0.72,
                      ),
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
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadii.md - 1),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: palette.surfaceContainerLow
                              .withValues(alpha: 0.85),
                          border: Border(
                            right: BorderSide(color: palette.outlineVariant),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.call_outlined,
                              size: 16,
                              color: palette.secondary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '+993',
                              style: AppTextStyles.monoMd(
                                color: palette.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: TextField(
                          controller: controller,
                          focusNode: focusNode,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.telephoneNumber],
                          maxLength: 14,
                          onSubmitted: (_) => onSubmit(),
                          style: AppTextStyles.titleMd(
                            color: palette.onSurface,
                            tabular: true,
                          ),
                          cursorColor: palette.primary,
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: '65 25 47 66',
                            hintStyle: AppTextStyles.titleMd(
                              color: palette.onSurfaceVariant,
                              tabular: true,
                            ),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _PrimaryEmeraldButton(
          label: 'Dowam et',
          trailingIcon: Icons.arrow_forward,
          isLoading: isLoading,
          onPressed: onSubmit,
        ),
      ],
    );
  }
}

class _OtpStepSection extends StatelessWidget {
  const _OtpStepSection({
    required this.formattedPhone,
    required this.isLoading,
    required this.resendSecondsRemaining,
    required this.controllers,
    required this.focusNodes,
    required this.focusedStates,
    required this.onEditPhone,
    required this.onResend,
    required this.onOtpChanged,
    required this.onVerify,
  });

  final String formattedPhone;
  final bool isLoading;
  final int resendSecondsRemaining;
  final List<TextEditingController> controllers;
  final List<FocusNode> focusNodes;
  final List<bool> focusedStates;
  final VoidCallback onEditPhone;
  final VoidCallback onResend;
  final void Function(int index, String value) onOtpChanged;
  final VoidCallback onVerify;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final secondsText = resendSecondsRemaining.toString().padLeft(2, '0');
    final canResend = resendSecondsRemaining == 0 && !isLoading;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '6 belgili kody giriziň',
              style: AppTextStyles.headlineLgMobile(color: palette.onSurface),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'Iberilen belgi: ',
                        style: AppTextStyles.bodyMd(
                          color: palette.onSurfaceVariant,
                        ),
                      ),
                      TextSpan(
                        text: formattedPhone,
                        style: AppTextStyles.monoMd(color: palette.onSurface),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: onEditPhone,
                  child: Text(
                    'Üýtget',
                    style: AppTextStyles.labelMd(
                      color: palette.secondary,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: List.generate(6, (index) {
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: index < 5 ? 6 : 0),
                child: _OtpDigitBox(
                  controller: controllers[index],
                  focusNode: focusNodes[index],
                  isFocused: focusedStates[index],
                  onChanged: (value) => onOtpChanged(index, value),
                  onBackspaceWhenEmpty: () {
                    if (index > 0) {
                      focusNodes[index - 1].requestFocus();
                    }
                  },
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              resendSecondsRemaining > 0
                  ? 'Täzeden ibermek: 00:$secondsText'
                  : 'Täzeden ibermäge taýýar',
              style: AppTextStyles.bodySm(
                color: palette.onSurfaceVariant,
                tabular: true,
              ),
            ),
            GestureDetector(
              onTap: canResend ? onResend : null,
              child: Text(
                'SMS-i täzeden iber',
                style: AppTextStyles.labelSm(
                  color: canResend ? palette.primary : palette.onSurfaceVariant,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _PrimaryEmeraldButton(
          label: 'Tassykla we gir',
          leadingIcon: Icons.verified_user_outlined,
          isLoading: isLoading,
          onPressed: onVerify,
        ),
      ],
    );
  }
}

class _OtpDigitBox extends StatelessWidget {
  const _OtpDigitBox({
    required this.controller,
    required this.focusNode,
    required this.isFocused,
    required this.onChanged,
    required this.onBackspaceWhenEmpty,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isFocused;
  final ValueChanged<String> onChanged;
  final VoidCallback onBackspaceWhenEmpty;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Focus(
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.backspace &&
            controller.text.isEmpty) {
          onBackspaceWhenEmpty();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: isFocused
              ? palette.surfaceContainerLowest
              : palette.surfaceContainerLowest.withValues(
                  alpha: palette.isDark ? 0.65 : 0.72,
                ),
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
        alignment: Alignment.center,
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          textAlign: TextAlign.center,
          maxLength: 6,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: onChanged,
          style: AppTextStyles.headlineTitleLg(color: palette.onSurface),
          cursorColor: palette.primary,
          decoration: const InputDecoration(
            counterText: '',
            border: InputBorder.none,
            isDense: true,
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ),
    );
  }
}

class _PrimaryEmeraldButton extends StatelessWidget {
  const _PrimaryEmeraldButton({
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.leadingIcon,
    this.trailingIcon,
  });

  final String label;
  final VoidCallback onPressed;
  final bool isLoading;
  final IconData? leadingIcon;
  final IconData? trailingIcon;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isLoading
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
          onTap: isLoading ? null : onPressed,
          borderRadius: BorderRadius.circular(AppRadii.md),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (isLoading)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.onEmerald,
                    ),
                  )
                else ...[
                  if (leadingIcon != null) ...[
                    Icon(leadingIcon, size: 16, color: AppColors.onEmerald),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    label,
                    style: AppTextStyles.labelLg(),
                  ),
                  if (trailingIcon != null) ...[
                    const SizedBox(width: 8),
                    Icon(trailingIcon, size: 16, color: AppColors.onEmerald),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MobileFooter extends StatelessWidget {
  const _MobileFooter();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Text(
      'Demirýol Resmi Bilet Ulgamy',
      textAlign: TextAlign.center,
      style: AppTextStyles.bodySm(color: palette.onSurfaceVariant),
    );
  }
}
