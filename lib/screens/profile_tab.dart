import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_localizations.dart';
import '../core/failure.dart';
import '../core/result.dart';
import '../core/stations.dart';
import '../models/api_models.dart';
import '../providers/app_providers.dart';
import '../providers/service_providers.dart';
import '../providers/settings_provider.dart';
import '../services/demiryol_api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/feedback_helpers.dart';
import '../widgets/liquid_glass.dart';
import 'legal_screen.dart';
import 'passenger_screen.dart';

/// Profile tab faithfully matching `profil.html` with full light & dark mode support.
class ProfileTab extends ConsumerStatefulWidget {
  const ProfileTab({super.key});

  @override
  ConsumerState<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends ConsumerState<ProfileTab> {
  void _signOut() {
    // Update session state → MaterialApp.home reactively switches to SignInScreen.
    ref.read(sessionNotifierProvider.notifier).signOut();
  }

  Future<void> _confirmDeletePassenger(PassengerProfile passenger) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.t('passenger_delete_title')),
        content: Text(l10n.t('passenger_delete_body')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.t('common_cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.t('common_delete')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final result = await ref
        .read(passengersNotifierProvider.notifier)
        .deletePassenger(passenger);
    if (!mounted) return;
    if (result case Err(:final failure)) {
      showAppAlert(context, describeApiFailure(failure), isError: true);
    }
  }

  void _openLegal({required String title, required String assetPath}) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => LegalScreen(title: title, assetPath: assetPath),
        ),
      ),
    );
  }

  Future<void> _confirmDeleteLocalData() async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.t('legal_deletion')),
        content: Text(l10n.t('passenger_delete_body')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.t('common_cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.t('common_delete')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final api = ref.read(demiryolApiServiceProvider);
    if (api is LocalDataWipeCapable) {
      await (api as LocalDataWipeCapable).wipeLocalData();
    } else {
      await api.signOut();
    }
    await ref.read(sharedPreferencesProvider)?.clear();
    if (!mounted) return;
    ref.read(sessionNotifierProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final topInset = MediaQuery.viewPaddingOf(context).top;
    final topBarHeight = topInset + 56.0;

    final session = ref.watch(sessionNotifierProvider);
    final passengersAsync = ref.watch(passengersNotifierProvider);
    final ticketsAsync = ref.watch(ticketsNotifierProvider);
    final monitor = ref.watch(monitorNotifierProvider);
    final settings = ref.watch(settingsProvider);
    final l10n = context.l10n;

    final passengers =
        passengersAsync.valueOrNull ?? const <PassengerProfile>[];
    final ticketsTotal = ticketsAsync.valueOrNull?.total ?? 0;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, topBarHeight + 8, 16, 112 + bottomInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ProfileHeroCard(
            phoneDisplay: session.phoneDigits != null &&
                    session.phoneDigits!.isNotEmpty
                ? formatTurkmenPhoneDisplay(session.phoneDigits!)
                : '+993 —',
            primaryName: passengers.isNotEmpty
                ? passengers.first.fullName
                : 'Demirýol hasaby',
            tripsCount: ticketsTotal,
            alertsCount: monitor.running ? 1 : 0,
            passengersCount: passengers.length,
          ),
          const SizedBox(height: 16),
          _SavedPassengersCardSection(
            passengersAsync: passengersAsync,
            onDeleteTap: (passenger) => unawaited(
              _confirmDeletePassenger(passenger),
            ),
            onAddTap: () {
              unawaited(
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const PassengerScreen(),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          _PreferencesSection(
            alertsEnabled: settings.alertsEnabled,
            language: settings.language,
            themeMode: settings.themeMode,
            phonePrefix: session.phoneDigits != null &&
                    session.phoneDigits!.length >= 2
                ? '+993 ${session.phoneDigits!.substring(0, 2)}'
                : '+993',
            onToggleAlerts: () {
              final notifier = ref.read(settingsProvider.notifier);
              final next = !settings.alertsEnabled;
              unawaited(notifier.setAlertsEnabled(next));
              if (next) {
                unawaited(
                  ref.read(alertServiceProvider).ensurePermissions(),
                );
              }
            },
            onSelectLanguage: (language) =>
                unawaited(ref.read(settingsProvider.notifier).setLanguage(language)),
            onSelectTheme: (mode) =>
                unawaited(ref.read(settingsProvider.notifier).setThemeMode(mode)),
          ),
          const SizedBox(height: 16),
          _AccountActionsCard(
            onOpenPrivacy: () => _openLegal(
              title: l10n.t('legal_privacy'),
              assetPath: 'assets/legal/privacy_policy.md',
            ),
            onOpenTerms: () => _openLegal(
              title: l10n.t('legal_terms'),
              assetPath: 'assets/legal/terms_of_use.md',
            ),
            onDeleteData: _confirmDeleteLocalData,
            onSignOut: _signOut,
          ),
        ],
      ),
    );
  }
}

class _ProfileHeroCard extends StatelessWidget {
  const _ProfileHeroCard({
    required this.phoneDisplay,
    required this.primaryName,
    required this.tripsCount,
    required this.alertsCount,
    required this.passengersCount,
  });

  final String phoneDisplay;
  final String primaryName;
  final int tripsCount;
  final int alertsCount;
  final int passengersCount;

  String get _initials {
    final parts = primaryName.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    if (primaryName.isNotEmpty) {
      return primaryName.substring(0, primaryName.length >= 2 ? 2 : 1).toUpperCase();
    }
    return 'DY';
  }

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
              _AvatarEmblem(initials: _initials),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      primaryName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.headlineLgMobile(
                        color: palette.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      phoneDisplay,
                      style: AppTextStyles.monoMd(
                        color: palette.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: () {
                  unawaited(
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const PassengerScreen(),
                      ),
                    ),
                  );
                },
                behavior: HitTestBehavior.opaque,
                child: Semantics(
                  button: true,
                  label: 'Profili üýtget',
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
                    value: '$tripsCount',
                    label: 'Saparlar',
                    valueColor: palette.onSurface,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _QuickStatBox(
                    value: '$alertsCount',
                    label: 'Alarmlar',
                    valueColor: palette.secondary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _QuickStatBox(
                    value: '$passengersCount',
                    label: 'Ýolagçylar',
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
  const _AvatarEmblem({required this.initials});

  final String initials;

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
              initials,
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
  const _SavedPassengersCardSection({
    required this.passengersAsync,
    required this.onAddTap,
    required this.onDeleteTap,
  });

  final AsyncValue<List<PassengerProfile>> passengersAsync;
  final VoidCallback onAddTap;
  final ValueChanged<PassengerProfile> onDeleteTap;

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
              'Ýatda saklanan ýolagçylar',
              style: AppTextStyles.headlineTitleMd(color: palette.onSurface),
            ),
            GestureDetector(
              onTap: onAddTap,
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
                      'Goş',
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
          child: passengersAsync.when(
            loading: () => Center(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: CircularProgressIndicator(color: palette.primary),
              ),
            ),
            error: (err, _) => Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                err.toString(),
                style: AppTextStyles.bodySm(color: palette.error),
              ),
            ),
            data: (passengers) {
              if (passengers.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    'Heniz ýatda saklanan ýolagçy ýok.',
                    style: AppTextStyles.bodySm(color: palette.onSurfaceVariant),
                  ),
                );
              }
              return Column(
                children: [
                  for (var i = 0; i < passengers.length; i++) ...[
                    _SavedPassengerRow(
                      name: passengers[i].fullName,
                      meta:
                          '${passengers[i].identityPrefix} ${passengers[i].identityNumber} · ${passengers[i].docTypeDisplay}'
                              .trim(),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (i == 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: palette.secondaryContainer,
                                borderRadius:
                                    BorderRadius.circular(AppRadii.full),
                              ),
                              child: Text(
                                'Esasy',
                                style: AppTextStyles.labelSm(
                                  color: palette.onSecondaryContainer,
                                ),
                              ),
                            ),
                          const SizedBox(width: 4),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: context.l10n.t('common_delete'),
                            onPressed: () => onDeleteTap(passengers[i]),
                            icon: Icon(
                              Icons.delete_outline,
                              size: 18,
                              color: palette.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (i < passengers.length - 1) const SizedBox(height: 10),
                  ],
                ],
              );
            },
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
    required this.language,
    required this.themeMode,
    required this.phonePrefix,
    required this.onToggleAlerts,
    required this.onSelectLanguage,
    required this.onSelectTheme,
  });

  final bool alertsEnabled;
  final AppLanguage language;
  final ThemeMode themeMode;
  final String phonePrefix;
  final VoidCallback onToggleAlerts;
  final ValueChanged<AppLanguage> onSelectLanguage;
  final ValueChanged<ThemeMode> onSelectTheme;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final l10n = context.l10n;
    final themeLabel = switch (themeMode) {
      ThemeMode.light => l10n.t('settings_theme_light'),
      ThemeMode.dark => l10n.t('settings_theme_dark'),
      ThemeMode.system => l10n.t('settings_theme_system'),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.t('settings_title'),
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
              _PreferenceRow(
                icon: Icons.notifications_active_outlined,
                iconBackground: palette.secondaryContainer,
                iconColor: palette.onSecondaryContainer,
                title: l10n.t('settings_alerts'),
                subtitle:
                    '$phonePrefix · ${l10n.t('settings_alerts_subtitle')}',
                trailing: _EmeraldSwitch(
                  value: alertsEnabled,
                  onTap: onToggleAlerts,
                ),
              ),
              _PreferenceDivider(palette: palette),
              _PreferenceRow(
                icon: Icons.palette_outlined,
                title: l10n.t('settings_theme'),
                subtitle: themeLabel,
                trailing: _SegmentedChips<ThemeMode>(
                  values: const [
                    ThemeMode.system,
                    ThemeMode.light,
                    ThemeMode.dark,
                  ],
                  selected: themeMode,
                  labelOf: (mode) => switch (mode) {
                    ThemeMode.light => l10n.t('settings_theme_light'),
                    ThemeMode.dark => l10n.t('settings_theme_dark'),
                    ThemeMode.system => l10n.t('settings_theme_system'),
                  },
                  onSelected: onSelectTheme,
                ),
              ),
              _PreferenceDivider(palette: palette),
              _PreferenceRow(
                icon: Icons.language,
                title: l10n.t('settings_language'),
                trailing: _SegmentedChips<AppLanguage>(
                  values: AppLanguage.values,
                  selected: language,
                  labelOf: (value) => value.shortCode,
                  onSelected: onSelectLanguage,
                ),
              ),
              _PreferenceDivider(palette: palette),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 8,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 14,
                      color: palette.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.t('settings_background_hint'),
                        style: AppTextStyles.bodySm(
                          color: palette.onSurfaceVariant,
                        ),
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

class _PreferenceRow extends StatelessWidget {
  const _PreferenceRow({
    required this.icon,
    required this.title,
    this.iconBackground,
    this.iconColor,
    this.subtitle,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final Color? iconBackground;
  final Color? iconColor;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: iconBackground ?? palette.surfaceContainerLow,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              icon,
              size: 16,
              color: iconColor ?? palette.primary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.bodyMd(color: palette.onSurface),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: AppTextStyles.bodySm(
                      color: palette.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 12),
            trailing!,
          ],
        ],
      ),
    );
  }
}

class _PreferenceDivider extends StatelessWidget {
  const _PreferenceDivider({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) =>
      Container(height: 1, color: palette.surfaceContainer);
}

class _SegmentedChips<T> extends StatelessWidget {
  const _SegmentedChips({
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) labelOf;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: palette.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadii.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(values.length, (index) {
          final value = values[index];
          final isSelected = value == selected;
          return Padding(
            padding: EdgeInsets.only(
              right: index < values.length - 1 ? 4 : 0,
            ),
            child: GestureDetector(
              onTap: () => onSelected(value),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isSelected ? palette.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadii.full),
                ),
                child: Text(
                  labelOf(value),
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
        label: 'Bilet duýduryşlaryny aç/ýap',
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
  const _AccountActionsCard({
    required this.onOpenPrivacy,
    required this.onOpenTerms,
    required this.onDeleteData,
    required this.onSignOut,
  });

  final VoidCallback onOpenPrivacy;
  final VoidCallback onOpenTerms;
  final VoidCallback onDeleteData;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final l10n = context.l10n;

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
          _AccountActionRow(
            icon: Icons.privacy_tip_outlined,
            label: l10n.t('legal_privacy'),
            color: palette.onSurface,
            iconColor: palette.onSurfaceVariant,
            onTap: onOpenPrivacy,
          ),
          const SizedBox(height: 8),
          Container(height: 1, color: palette.surfaceContainer),
          const SizedBox(height: 8),
          _AccountActionRow(
            icon: Icons.description_outlined,
            label: l10n.t('legal_terms'),
            color: palette.onSurface,
            iconColor: palette.onSurfaceVariant,
            onTap: onOpenTerms,
          ),
          const SizedBox(height: 8),
          Container(height: 1, color: palette.surfaceContainer),
          const SizedBox(height: 8),
          _AccountActionRow(
            icon: Icons.delete_outline,
            label: l10n.t('legal_deletion'),
            color: palette.error,
            iconColor: palette.error,
            onTap: onDeleteData,
          ),
          const SizedBox(height: 8),
          Container(height: 1, color: palette.surfaceContainer),
          const SizedBox(height: 8),
          _AccountActionRow(
            icon: Icons.logout,
            label: l10n.t('settings_sign_out'),
            color: palette.error,
            iconColor: palette.error,
            onTap: onSignOut,
          ),
        ],
      ),
    );
  }
}

class _AccountActionRow extends StatelessWidget {
  const _AccountActionRow({
    required this.icon,
    required this.label,
    required this.color,
    required this.iconColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          children: [
            Icon(icon, size: 16, color: iconColor),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: AppTextStyles.bodyMd(color: color),
              ),
            ),
            Icon(Icons.chevron_right, size: 16, color: iconColor),
          ],
        ),
      ),
    );
  }
}
