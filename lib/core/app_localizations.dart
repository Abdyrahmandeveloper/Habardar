import 'package:flutter/material.dart';

/// Languages the app ships with. Turkmen is the default and the source
/// language; every other locale falls back to it for keys not translated yet.
enum AppLanguage {
  tk('TM', 'Türkmençe', Locale('tk', 'TM')),
  ru('RU', 'Русский', Locale('ru', 'RU')),
  en('EN', 'English', Locale('en', 'US'));

  const AppLanguage(this.shortCode, this.nativeName, this.locale);

  final String shortCode;
  final String nativeName;
  final Locale locale;

  static AppLanguage fromShortCode(String? code) {
    if (code == null) return AppLanguage.tk;
    final normalized = code.trim().toUpperCase();
    for (final language in AppLanguage.values) {
      if (language.shortCode == normalized) return language;
    }
    return AppLanguage.tk;
  }
}

/// Hand-maintained translations for the strings this app shows. Keeping them
/// in one map makes missing-key parity testable (see `test/localization_test.dart`).
abstract final class _Strings {
  static const Map<String, Map<AppLanguage, String>> values = {
    'app_title': {
      AppLanguage.tk: 'Habardar',
      AppLanguage.ru: 'Хабардар',
      AppLanguage.en: 'Habardar',
    },
    'nav_home': {
      AppLanguage.tk: 'Baş sahypa',
      AppLanguage.ru: 'Главная',
      AppLanguage.en: 'Home',
    },
    'nav_trains': {
      AppLanguage.tk: 'Otlylar',
      AppLanguage.ru: 'Поезда',
      AppLanguage.en: 'Trains',
    },
    'nav_tickets': {
      AppLanguage.tk: 'Biletler',
      AppLanguage.ru: 'Билеты',
      AppLanguage.en: 'Tickets',
    },
    'nav_profile': {
      AppLanguage.tk: 'Profil',
      AppLanguage.ru: 'Профиль',
      AppLanguage.en: 'Profile',
    },
    'home_greeting': {
      AppLanguage.tk: 'Nirä gitmek isleýäň? Bilet çykan badyna habar bereli!',
      AppLanguage.ru: 'Куда едем? Сообщим сразу, как появятся билеты!',
      AppLanguage.en: 'Where to? We will alert you the moment tickets appear!',
    },
    'home_alert_title': {
      AppLanguage.tk: 'Bilet Alarmy Gur',
      AppLanguage.ru: 'Настроить оповещение',
      AppLanguage.en: 'Set a ticket alert',
    },
    'home_from': {
      AppLanguage.tk: 'Nireden',
      AppLanguage.ru: 'Откуда',
      AppLanguage.en: 'From',
    },
    'home_to': {
      AppLanguage.tk: 'Nirä',
      AppLanguage.ru: 'Куда',
      AppLanguage.en: 'To',
    },
    'home_start_alert': {
      AppLanguage.tk: 'Bilet çykanda habar ber',
      AppLanguage.ru: 'Сообщить о билетах',
      AppLanguage.en: 'Alert me when available',
    },
    'home_active_trackers': {
      AppLanguage.tk: 'Işjeň gözegçilikler',
      AppLanguage.ru: 'Активные отслеживания',
      AppLanguage.en: 'Active trackers',
    },
    'home_no_trackers': {
      AppLanguage.tk:
          'Heniz işjeň gözegçilik ýok. Ýokardan ugur saýlap "Bilet çykanda habar ber" düwmesine basyň.',
      AppLanguage.ru:
          'Пока нет активных отслеживаний. Выберите маршрут и нажмите «Сообщить о билетах».',
      AppLanguage.en:
          'No active trackers yet. Pick a route above and tap "Alert me when available".',
    },
    'home_ticket_found': {
      AppLanguage.tk: 'Bilet tapyldy!',
      AppLanguage.ru: 'Билеты найдены!',
      AppLanguage.en: 'Tickets found!',
    },
    'home_running': {
      AppLanguage.tk: 'Gözegçilikde...',
      AppLanguage.ru: 'Отслеживание...',
      AppLanguage.en: 'Watching...',
    },
    'home_completed': {
      AppLanguage.tk: 'Tamamlandy',
      AppLanguage.ru: 'Завершено',
      AppLanguage.en: 'Finished',
    },
    'alarm_notification_title': {
      AppLanguage.tk: 'Bilet tapyldy!',
      AppLanguage.ru: 'Билеты найдены!',
      AppLanguage.en: 'Tickets found!',
    },
    'alarm_notification_body': {
      AppLanguage.tk: 'Bilet çykdy — tiz boluň!',
      AppLanguage.ru: 'Билеты появились — поторопитесь!',
      AppLanguage.en: 'Tickets are available — hurry!',
    },
    'alarm_permission_denied': {
      AppLanguage.tk:
          'Bildiriş rugsady berilmedi. Sazlamalardan bildirişlere rugsat beriň.',
      AppLanguage.ru:
          'Разрешение на уведомления не выдано. Разрешите уведомления в настройках.',
      AppLanguage.en:
          'Notification permission was denied. Allow notifications in system settings.',
    },
    'settings_title': {
      AppLanguage.tk: 'Sazlamalar',
      AppLanguage.ru: 'Настройки',
      AppLanguage.en: 'Settings',
    },
    'settings_alerts': {
      AppLanguage.tk: 'Bilet duýduryşlary',
      AppLanguage.ru: 'Оповещения о билетах',
      AppLanguage.en: 'Ticket alerts',
    },
    'settings_alerts_subtitle': {
      AppLanguage.tk: 'Ses, titremek we bildiriş',
      AppLanguage.ru: 'Звук, вибрация и уведомления',
      AppLanguage.en: 'Sound, vibration and notifications',
    },
    'settings_language': {
      AppLanguage.tk: 'Dil',
      AppLanguage.ru: 'Язык',
      AppLanguage.en: 'Language',
    },
    'settings_theme': {
      AppLanguage.tk: 'Tema',
      AppLanguage.ru: 'Тема',
      AppLanguage.en: 'Theme',
    },
    'settings_theme_system': {
      AppLanguage.tk: 'Ulgam',
      AppLanguage.ru: 'Системная',
      AppLanguage.en: 'System',
    },
    'settings_theme_light': {
      AppLanguage.tk: 'Ýagty',
      AppLanguage.ru: 'Светлая',
      AppLanguage.en: 'Light',
    },
    'settings_theme_dark': {
      AppLanguage.tk: 'Garaňky',
      AppLanguage.ru: 'Тёмная',
      AppLanguage.en: 'Dark',
    },
    'settings_help': {
      AppLanguage.tk: 'Kömek we goldaw',
      AppLanguage.ru: 'Помощь и поддержка',
      AppLanguage.en: 'Help and support',
    },
    'settings_sign_out': {
      AppLanguage.tk: 'Ulgamdan çyk',
      AppLanguage.ru: 'Выйти',
      AppLanguage.en: 'Sign out',
    },
    'settings_background_hint': {
      AppLanguage.tk:
          'Gözegçilik işleýän mahaly bildiriş panelinde hemişelik habar görkezilýär.',
      AppLanguage.ru:
          'Пока идёт отслеживание, в панели уведомлений показывается постоянное уведомление.',
      AppLanguage.en:
          'While a tracker runs, a persistent notification keeps monitoring alive.',
    },
    'tickets_title': {
      AppLanguage.tk: 'Biletlerim',
      AppLanguage.ru: 'Мои билеты',
      AppLanguage.en: 'My tickets',
    },
    'tickets_subtitle': {
      AppLanguage.tk: 'Satyn alnan we bronlanan petekler',
      AppLanguage.ru: 'Купленные и забронированные билеты',
      AppLanguage.en: 'Purchased and reserved tickets',
    },
    'tickets_empty_title': {
      AppLanguage.tk: 'Heniz bilet ýok',
      AppLanguage.ru: 'Билетов пока нет',
      AppLanguage.en: 'No tickets yet',
    },
    'tickets_empty_body': {
      AppLanguage.tk:
          'Satyn alnan ýa-da töleg edilen biletler şu ýerde görkeziler.',
      AppLanguage.ru: 'Купленные и оплаченные билеты появятся здесь.',
      AppLanguage.en: 'Purchased and paid tickets will appear here.',
    },
    'tickets_total': {
      AppLanguage.tk: 'Jemi {count} bilet',
      AppLanguage.ru: 'Всего билетов: {count}',
      AppLanguage.en: '{count} ticket(s) total',
    },
    'ticket_status_pending': {
      AppLanguage.tk: 'Töleg garaşylýar',
      AppLanguage.ru: 'Ожидает оплаты',
      AppLanguage.en: 'Awaiting payment',
    },
    'ticket_status_paid': {
      AppLanguage.tk: 'Tölendi',
      AppLanguage.ru: 'Оплачен',
      AppLanguage.en: 'Paid',
    },
    'ticket_status_confirmed': {
      AppLanguage.tk: 'Tassyklanan',
      AppLanguage.ru: 'Подтверждён',
      AppLanguage.en: 'Confirmed',
    },
    'ticket_status_cancelled': {
      AppLanguage.tk: 'Ýatyryldy',
      AppLanguage.ru: 'Отменён',
      AppLanguage.en: 'Cancelled',
    },
    'ticket_qr_title': {
      AppLanguage.tk: 'Bilet kody',
      AppLanguage.ru: 'Код билета',
      AppLanguage.en: 'Ticket code',
    },
    'ticket_qr_pending_hint': {
      AppLanguage.tk:
          'Bu bron tölegiňiz tassyklanmadyk. Kod diňe töleg tassyklanandan soň ulanylar.',
      AppLanguage.ru:
          'Оплата этой брони не подтверждена. Код действует только после подтверждения оплаты.',
      AppLanguage.en:
          'Payment for this reservation is not confirmed. The code works only after payment is confirmed.',
    },
    'ticket_qr_hint': {
      AppLanguage.tk: 'Stansiýada bu kody görkeziň.',
      AppLanguage.ru: 'Покажите этот код на вокзале.',
      AppLanguage.en: 'Show this code at the station.',
    },
    'common_cancel': {
      AppLanguage.tk: 'Ýatyr',
      AppLanguage.ru: 'Отмена',
      AppLanguage.en: 'Cancel',
    },
    'common_delete': {
      AppLanguage.tk: 'Poz',
      AppLanguage.ru: 'Удалить',
      AppLanguage.en: 'Delete',
    },
    'common_close': {
      AppLanguage.tk: 'Ýap',
      AppLanguage.ru: 'Закрыть',
      AppLanguage.en: 'Close',
    },
    'common_retry': {
      AppLanguage.tk: 'Gaýtadan synanyş',
      AppLanguage.ru: 'Повторить',
      AppLanguage.en: 'Retry',
    },
    'passenger_delete_title': {
      AppLanguage.tk: 'Ýolagçyny pozmalymy?',
      AppLanguage.ru: 'Удалить пассажира?',
      AppLanguage.en: 'Delete passenger?',
    },
    'passenger_delete_body': {
      AppLanguage.tk:
          'Bu ýolagçy diňe şu enjamdan pozular; railway.gov.tm hasabyňyzdaky maglumatlar galýar.',
      AppLanguage.ru:
          'Пассажир будет удалён только с этого устройства; данные в аккаунте railway.gov.tm останутся.',
      AppLanguage.en:
          'This passenger is removed from this device only; the data in your railway.gov.tm account stays.',
    },
    'legal_privacy': {
      AppLanguage.tk: 'Gizlinlik syýasaty',
      AppLanguage.ru: 'Политика конфиденциальности',
      AppLanguage.en: 'Privacy policy',
    },
    'legal_terms': {
      AppLanguage.tk: 'Ulanyş şertleri',
      AppLanguage.ru: 'Условия использования',
      AppLanguage.en: 'Terms of use',
    },
    'legal_deletion': {
      AppLanguage.tk: 'Hasaby we maglumatlary pozmak',
      AppLanguage.ru: 'Удаление аккаунта и данных',
      AppLanguage.en: 'Delete account and data',
    },
  };
}

class AppLocalizations {
  const AppLocalizations(this.language);

  final AppLanguage language;

  static AppLocalizations of(BuildContext context) =>
      AppLocalizationsScope.maybeOf(context) ??
      const AppLocalizations(AppLanguage.tk);

  /// Every locale the app itself offers.
  static const List<Locale> supportedLocales = [
    Locale('tk', 'TM'),
    Locale('ru', 'RU'),
    Locale('en', 'US'),
  ];

  /// Locales Flutter's own Material/Cupertino strings exist for. Turkmen has
  /// no Flutter translation, so the Material widgets fall back to English
  /// while [AppLocalizationsScope] still renders Turkmen app copy.
  static const List<Locale> materialSupportedLocales = [
    Locale('ru', 'RU'),
    Locale('en', 'US'),
  ];

  static Locale materialLocaleFor(AppLanguage language) => switch (language) {
    AppLanguage.ru => const Locale('ru', 'RU'),
    AppLanguage.tk || AppLanguage.en => const Locale('en', 'US'),
  };

  /// Translated string for [key]. Unknown keys return the key itself so a
  /// missing translation is visible during development instead of blanking.
  String t(String key, {Map<String, Object>? params}) {
    final entry = _Strings.values[key];
    var text = entry?[language] ?? entry?[AppLanguage.tk] ?? key;
    if (params != null) {
      for (final param in params.entries) {
        text = text.replaceAll('{${param.key}}', '${param.value}');
      }
    }
    return text;
  }

  /// True when every key has a translation for every supported language.
  static bool get hasCompleteTranslations {
    for (final entry in _Strings.values.entries) {
      for (final language in AppLanguage.values) {
        if ((entry.value[language] ?? '').isEmpty) return false;
      }
    }
    return true;
  }

  @visibleForTesting
  static Set<String> get translationKeys => _Strings.values.keys.toSet();
}

/// Provides the selected app language to every widget, independently of
/// Flutter's Material localization delegates.
class AppLocalizationsScope extends InheritedWidget {
  const AppLocalizationsScope({
    super.key,
    required this.localizations,
    required super.child,
  });

  final AppLocalizations localizations;

  static AppLocalizations? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<AppLocalizationsScope>()
      ?.localizations;

  @override
  bool updateShouldNotify(AppLocalizationsScope oldWidget) =>
      oldWidget.localizations.language != localizations.language;
}

extension AppLocalizationsBuildContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
