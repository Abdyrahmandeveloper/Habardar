import 'package:demiryol_apps/core/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppLocalizations', () {
    test('every key has a translation for every language', () {
      expect(AppLocalizations.hasCompleteTranslations, isTrue);
    });

    test('falls back to Turkmen for a locale without its own translation', () {
      const l10n = AppLocalizations(AppLanguage.tk);
      expect(l10n.t('tickets_title'), 'Biletlerim');
    });

    test('resolves language from its short code', () {
      expect(AppLanguage.fromShortCode('RU'), AppLanguage.ru);
      expect(AppLanguage.fromShortCode('en'), AppLanguage.en);
      expect(AppLanguage.fromShortCode(null), AppLanguage.tk);
      expect(AppLanguage.fromShortCode('xx'), AppLanguage.tk);
    });

    test('translates the same key differently per language', () {
      const tm = AppLocalizations(AppLanguage.tk);
      const ru = AppLocalizations(AppLanguage.ru);
      const en = AppLocalizations(AppLanguage.en);

      expect(tm.t('settings_title'), isNot(ru.t('settings_title')));
      expect(en.t('settings_title'), 'Settings');
      expect(en.t('nav_tickets'), 'Tickets');
    });

    test('interpolates parameters', () {
      const en = AppLocalizations(AppLanguage.en);
      expect(en.t('tickets_total', params: {'count': 3}), '3 ticket(s) total');
    });

    test('returns the key for an unknown translation', () {
      const en = AppLocalizations(AppLanguage.en);
      expect(en.t('does.not.exist'), 'does.not.exist');
    });

    test('exposes the supported locale list', () {
      expect(
        AppLocalizations.supportedLocales.map((l) => l.languageCode).toSet(),
        {'tk', 'ru', 'en'},
      );
    });
  });
}
