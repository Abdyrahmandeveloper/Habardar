import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../widgets/liquid_glass.dart';
import 'home_screen.dart';

/// Mobile sign-in screen faithfully matching the Stitch `code.html` interface
/// with full light & dark mode support.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  static const String _defaultPhone = '65 84 21 90';

  bool _isOtpStep = false;
  late final TextEditingController _phoneController;
  late final FocusNode _phoneFocusNode;
  bool _isPhoneFocused = false;

  late final List<TextEditingController> _otpControllers;
  late final List<FocusNode> _otpFocusNodes;
  late final List<bool> _otpFocusedStates;

  @override
  void initState() {
    super.initState();
    _phoneController = TextEditingController(text: _defaultPhone);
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

  String get _formattedPhone {
    final trimmed = _phoneController.text.trim();
    return '+993 ${trimmed.isEmpty ? _defaultPhone : trimmed}';
  }

  void _goToOtpStep() {
    setState(() => _isOtpStep = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _otpFocusNodes.first.requestFocus();
      }
    });
  }

  void _goToPhoneStep() {
    setState(() => _isOtpStep = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _phoneFocusNode.requestFocus();
      }
    });
  }

  void _completeSignIn() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => const HomeScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight:
                      (constraints.maxHeight - 48).clamp(0, double.infinity),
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
                        phoneController: _phoneController,
                        phoneFocusNode: _phoneFocusNode,
                        isPhoneFocused: _isPhoneFocused,
                        formattedPhone: _formattedPhone,
                        otpControllers: _otpControllers,
                        otpFocusNodes: _otpFocusNodes,
                        otpFocusedStates: _otpFocusedStates,
                        onContinue: _goToOtpStep,
                        onEditPhone: _goToPhoneStep,
                        onVerify: _completeSignIn,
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
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: palette.primary,
                borderRadius: BorderRadius.circular(AppRadii.md),
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.directions_railway_outlined,
                size: 16,
                color: palette.onPrimary,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Demirýol',
              style: AppTextStyles.headlineTitleMd(color: palette.onSurface),
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ThemeTogglePillButton(),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: palette.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppRadii.full),
              ),
              child: Text(
                '+993',
                style: AppTextStyles.labelSm(color: palette.onSurfaceVariant),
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
    required this.phoneController,
    required this.phoneFocusNode,
    required this.isPhoneFocused,
    required this.formattedPhone,
    required this.otpControllers,
    required this.otpFocusNodes,
    required this.otpFocusedStates,
    required this.onContinue,
    required this.onEditPhone,
    required this.onVerify,
  });

  final bool isOtpStep;
  final TextEditingController phoneController;
  final FocusNode phoneFocusNode;
  final bool isPhoneFocused;
  final String formattedPhone;
  final List<TextEditingController> otpControllers;
  final List<FocusNode> otpFocusNodes;
  final List<bool> otpFocusedStates;
  final VoidCallback onContinue;
  final VoidCallback onEditPhone;
  final VoidCallback onVerify;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: palette.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: palette.cardShadowColor,
            blurRadius: 20,
            spreadRadius: -2,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _StepIndicator(isOtpStep: isOtpStep),
          const SizedBox(height: 20),
          if (!isOtpStep)
            _PhoneStepSection(
              controller: phoneController,
              focusNode: phoneFocusNode,
              isFocused: isPhoneFocused,
              onSubmit: onContinue,
            )
          else
            _OtpStepSection(
              formattedPhone: formattedPhone,
              controllers: otpControllers,
              focusNodes: otpFocusNodes,
              focusedStates: otpFocusedStates,
              onEditPhone: onEditPhone,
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
          'Phone',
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
          '6-Digit Code',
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
    required this.onSubmit,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isFocused;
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
              'Sign in to Demirýol',
              style: AppTextStyles.headlineLgMobile(color: palette.onSurface),
            ),
            const SizedBox(height: 4),
            Text(
              'Enter your +993 mobile number to get your 6-digit passcode.',
              style: AppTextStyles.bodyMd(color: palette.onSurfaceVariant),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Mobile Number',
              style: AppTextStyles.labelMd(color: palette.onSurfaceVariant),
            ),
            const SizedBox(height: 6),
            AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                color: isFocused
                    ? palette.surfaceContainerLowest
                    : palette.surfaceContainerLow,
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
                          color: palette.surfaceContainer,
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
                          maxLength: 11,
                          onSubmitted: (_) => onSubmit(),
                          style: AppTextStyles.titleMd(
                            color: palette.onSurface,
                            tabular: true,
                          ),
                          cursorColor: palette.primary,
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: '65 00 00 00',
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
          label: 'Continue',
          trailingIcon: Icons.arrow_forward,
          onPressed: onSubmit,
        ),
      ],
    );
  }
}

class _OtpStepSection extends StatelessWidget {
  const _OtpStepSection({
    required this.formattedPhone,
    required this.controllers,
    required this.focusNodes,
    required this.focusedStates,
    required this.onEditPhone,
    required this.onVerify,
  });

  final String formattedPhone;
  final List<TextEditingController> controllers;
  final List<FocusNode> focusNodes;
  final List<bool> focusedStates;
  final VoidCallback onEditPhone;
  final VoidCallback onVerify;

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
              'Enter 6-digit code',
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
                        text: 'Sent to ',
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
                    'Change',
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
                  onChanged: (value) {
                    if (value.isNotEmpty && index < 5) {
                      focusNodes[index + 1].requestFocus();
                    }
                  },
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
              'Resend in 00:45',
              style: AppTextStyles.bodySm(
                color: palette.onSurfaceVariant,
                tabular: true,
              ),
            ),
            GestureDetector(
              onTap: () {},
              child: Text(
                'Resend SMS',
                style: AppTextStyles.labelSm(
                  color: palette.primary,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _PrimaryEmeraldButton(
          label: 'Verify & Sign In',
          leadingIcon: Icons.verified_user_outlined,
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
              : palette.surfaceContainerLow,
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
          textAlign: TextAlign.center,
          maxLength: 1,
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
    this.leadingIcon,
    this.trailingIcon,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? leadingIcon;
  final IconData? trailingIcon;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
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
          onTap: onPressed,
          borderRadius: BorderRadius.circular(AppRadii.md),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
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
      'Demirýol Official Rail Ticketing',
      textAlign: TextAlign.center,
      style: AppTextStyles.bodySm(color: palette.onSurfaceVariant),
    );
  }
}
