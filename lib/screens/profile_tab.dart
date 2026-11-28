import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/liquid_glass.dart';
import 'sign_in_screen.dart';

/// Profile tab faithfully matching `profil.html` with full light & dark mode support.
class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  bool _alertsEnabled = true;
  String _selectedLanguage = 'TM';

  void _signOut() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const SignInScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final topInset = MediaQuery.viewPaddingOf(context).top;
    final topBarHeight = topInset + 56.0;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, topBarHeight + 8, 16, 112 + bottomInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _ProfileHeroCard(),
          const SizedBox(height: 16),
          const _SavedPassengersCardSection(),
          const SizedBox(height: 16),
          _PreferencesSection(
            alertsEnabled: _alertsEnabled,
            selectedLanguage: _selectedLanguage,
            onToggleAlerts: () =>
                setState(() => _alertsEnabled = !_alertsEnabled),
            onSelectLanguage: (lang) =>
                setState(() => _selectedLanguage = lang),
          ),
          const SizedBox(height: 16),
          _AccountActionsCard(onSignOut: _signOut),
        ],
      ),
    );
  }
}

class _ProfileHeroCard extends StatelessWidget {
  const _ProfileHeroCard();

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
            children: [
              const _AvatarEmblem(),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Merdan Ataýew',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.headlineLgMobile(
                        color: palette.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '+993 65 41 28 90',
                      style: AppTextStyles.monoMd(
                        color: palette.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: () {},
                behavior: HitTestBehavior.opaque,
                child: Semantics(
                  button: true,
                  label: 'Edit profile',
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
                      Icons.edit_outlined,
                      size: 16,
                      color: palette.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: palette.surfaceContainer),
              ),
            ),
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              children: [
                Expanded(
                  child: _QuickStatBox(
                    value: '12',
                    label: 'Trips',
                    valueColor: palette.onSurface,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _QuickStatBox(
                    value: '2',
                    label: 'Alerts',
                    valueColor: palette.secondary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _QuickStatBox(
                    value: '3',
                    label: 'Passengers',
                    valueColor: palette.onSurface,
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

class _AvatarEmblem extends StatelessWidget {
  const _AvatarEmblem();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return SizedBox(
      width: 64,
      height: 64,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: palette.glassPanelBorder),
              gradient: RadialGradient(
                center: const Alignment(-0.3, -0.4),
                radius: 0.9,
                stops: const [0.0, 0.6, 1.0],
                colors: palette.isDark
                    ? const [
                        Color.fromRGBO(30, 41, 59, 0.92),
                        Color.fromRGBO(6, 78, 59, 0.55),
                        Color.fromRGBO(56, 189, 248, 0.22),
                      ]
                    : const [
                        Color.fromRGBO(255, 255, 255, 0.92),
                        Color.fromRGBO(209, 250, 229, 0.55),
                        Color.fromRGBO(56, 189, 248, 0.30),
                      ],
              ),
              boxShadow: [
                BoxShadow(
                  color: palette.isDark
                      ? const Color.fromRGBO(0, 0, 0, 0.35)
                      : const Color.fromRGBO(15, 23, 42, 0.12),
                  blurRadius: 24,
                  spreadRadius: -6,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Text(
              'MA',
              style: AppTextStyles.headlineMd(color: palette.primary),
            ),
          ),
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: 20,
              height: 20,
              decoration: const BoxDecoration(
                color: AppColors.emerald,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Color.fromRGBO(0, 0, 0, 0.06),
                    blurRadius: 2,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.check,
                size: 12,
                color: AppColors.onEmerald,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickStatBox extends StatelessWidget {
  const _QuickStatBox({
    required this.value,
    required this.label,
    required this.valueColor,
  });

  final String value;
  final String label;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: palette.surfaceContainerLow.withValues(alpha: 0.80),
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: AppTextStyles.headlineTitleLg(color: valueColor),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.labelSm(color: palette.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _SavedPassengersCardSection extends StatelessWidget {
  const _SavedPassengersCardSection();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Saved Passengers',
              style: AppTextStyles.headlineTitleMd(color: palette.onSurface),
            ),
            GestureDetector(
              onTap: () {},
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: palette.secondaryContainer,
                  borderRadius: BorderRadius.circular(AppRadii.full),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.person_add_outlined,
                      size: 14,
                      color: palette.onSecondaryContainer,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Add',
                      style: AppTextStyles.labelSm(
                        color: palette.onSecondaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        GlassContainer(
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
            children: [
              _SavedPassengerRow(
                name: 'Merdan Ataýew',
                meta: 'I-AŞ 492810 · Primary',
                trailing: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: palette.secondaryContainer,
                    borderRadius: BorderRadius.circular(AppRadii.full),
                  ),
                  child: Text(
                    'Default',
                    style: AppTextStyles.labelSm(
                      color: palette.onSecondaryContainer,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _SavedPassengerRow(
                name: 'Aýna Ataýewa',
                meta: 'I-AŞ 518392 · Adult',
                trailing: Icon(
                  Icons.chevron_right,
                  size: 16,
                  color: palette.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SavedPassengerRow extends StatelessWidget {
  const _SavedPassengerRow({
    required this.name,
    required this.meta,
    required this.trailing,
  });

  final String name;
  final String meta;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: palette.surfaceContainerLowest.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: palette.outlineVariant),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: palette.surfaceContainerLow,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.badge_outlined,
              size: 16,
              color: palette.primary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyMd(color: palette.onSurface),
                ),
                Text(
                  meta,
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
          trailing,
        ],
      ),
    );
  }
}

class _PreferencesSection extends StatelessWidget {
  const _PreferencesSection({
    required this.alertsEnabled,
    required this.selectedLanguage,
    required this.onToggleAlerts,
    required this.onSelectLanguage,
  });

  final bool alertsEnabled;
  final String selectedLanguage;
  final VoidCallback onToggleAlerts;
  final ValueChanged<String> onSelectLanguage;

  static const _languages = ['TM', 'RU', 'EN'];

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Preferences',
          style: AppTextStyles.headlineTitleMd(color: palette.onSurface),
        ),
        const SizedBox(height: 10),
        GlassContainer(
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
            children: [
              // Seat Alerts Toggle
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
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
                        Icons.notifications_active_outlined,
                        size: 16,
                        color: palette.onSecondaryContainer,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ticket Availability Alerts',
                            style: AppTextStyles.bodyMd(
                              color: palette.onSurface,
                            ),
                          ),
                          Text(
                            'SMS & push to +993 65',
                            style: AppTextStyles.bodySm(
                              color: palette.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    _EmeraldSwitch(
                      value: alertsEnabled,
                      onTap: onToggleAlerts,
                    ),
                  ],
                ),
              ),
              Container(height: 1, color: palette.surfaceContainer),
              // Payment Card
              InkWell(
                onTap: () {},
                borderRadius: BorderRadius.circular(AppRadii.md),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: palette.surfaceContainerLow,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.credit_card_outlined,
                          size: 16,
                          color: palette.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Payment Card',
                              style: AppTextStyles.bodyMd(
                                color: palette.onSurface,
                              ),
                            ),
                            Text(
                              'Altyn Asyr · •••• 4821',
                              style: AppTextStyles.monoSm(
                                color: palette.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        size: 16,
                        color: palette.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
              Container(height: 1, color: palette.surfaceContainer),
              // Language Selector
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: palette.surfaceContainerLow,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.language,
                        size: 16,
                        color: palette.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Language',
                        style: AppTextStyles.bodyMd(color: palette.onSurface),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: palette.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(AppRadii.full),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(_languages.length, (index) {
                          final lang = _languages[index];
                          final isSelected = lang == selectedLanguage;
                          return Padding(
                            padding: EdgeInsets.only(
                              right: index < _languages.length - 1 ? 4 : 0,
                            ),
                            child: GestureDetector(
                              onTap: () => onSelectLanguage(lang),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? palette.primary
                                      : Colors.transparent,
                                  borderRadius:
                                      BorderRadius.circular(AppRadii.full),
                                ),
                                child: Text(
                                  lang,
                                  style: AppTextStyles.labelSm(
                                    color: isSelected
                                        ? palette.onPrimary
                                        : palette.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EmeraldSwitch extends StatelessWidget {
  const _EmeraldSwitch({
    required this.value,
    required this.onTap,
  });

  final bool value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Semantics(
        toggled: value,
        label: 'Toggle ticket availability alerts',
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          width: 44,
          height: 24,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: value ? AppColors.emerald : palette.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(AppRadii.full),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOut,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: palette.surfaceContainerLowest,
                shape: BoxShape.circle,
                boxShadow: const [
                  BoxShadow(
                    color: Color.fromRGBO(0, 0, 0, 0.08),
                    blurRadius: 2,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AccountActionsCard extends StatelessWidget {
  const _AccountActionsCard({required this.onSignOut});

  final VoidCallback onSignOut;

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
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          InkWell(
            onTap: () {},
            borderRadius: BorderRadius.circular(AppRadii.md),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(
                children: [
                  Icon(
                    Icons.help_outline,
                    size: 16,
                    color: palette.onSurfaceVariant,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Help & Station Support',
                      style: AppTextStyles.bodyMd(color: palette.onSurface),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    size: 16,
                    color: palette.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Container(height: 1, color: palette.surfaceContainer),
          const SizedBox(height: 8),
          InkWell(
            onTap: onSignOut,
            borderRadius: BorderRadius.circular(AppRadii.md),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(
                children: [
                  Icon(
                    Icons.logout,
                    size: 16,
                    color: palette.error,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Sign Out',
                      style: AppTextStyles.labelLg(color: palette.error),
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward,
                    size: 16,
                    color: palette.error,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
