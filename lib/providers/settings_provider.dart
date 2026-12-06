import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_localizations.dart';
import 'service_providers.dart';

/// Persisted user preferences. Survives app restarts because every mutation
/// writes through to [SharedPreferences].
@immutable
final class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.language = AppLanguage.tk,
    this.alertsEnabled = true,
  });

  final ThemeMode themeMode;
  final AppLanguage language;
  final bool alertsEnabled;

  AppSettings copyWith({
    ThemeMode? themeMode,
    AppLanguage? language,
    bool? alertsEnabled,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      language: language ?? this.language,
      alertsEnabled: alertsEnabled ?? this.alertsEnabled,
    );
  }
}

abstract final class SettingsKeys {
  static const themeMode = 'settings.theme_mode';
  static const language = 'settings.language';
  static const alertsEnabled = 'settings.alerts_enabled';
}

final settingsProvider =
    NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);

class SettingsNotifier extends Notifier<AppSettings> {
  SharedPreferences? get _prefs => ref.read(sharedPreferencesProvider);

  @override
  AppSettings build() {
    final prefs = ref.read(sharedPreferencesProvider);
    return AppSettings(
      themeMode: _parseThemeMode(prefs?.getString(SettingsKeys.themeMode)),
      language: AppLanguage.fromShortCode(
        prefs?.getString(SettingsKeys.language),
      ),
      alertsEnabled: prefs?.getBool(SettingsKeys.alertsEnabled) ?? true,
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await _prefs?.setString(SettingsKeys.themeMode, mode.name);
  }

  /// Cycles system → light → dark → system.
  Future<void> cycleThemeMode() async {
    final next = switch (state.themeMode) {
      ThemeMode.system => ThemeMode.light,
      ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.system,
    };
    await setThemeMode(next);
  }

  Future<void> setLanguage(AppLanguage language) async {
    state = state.copyWith(language: language);
    await _prefs?.setString(SettingsKeys.language, language.shortCode);
  }

  Future<void> setAlertsEnabled(bool enabled) async {
    state = state.copyWith(alertsEnabled: enabled);
    await _prefs?.setBool(SettingsKeys.alertsEnabled, enabled);
  }

  static ThemeMode _parseThemeMode(String? raw) {
    return switch (raw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }
}
