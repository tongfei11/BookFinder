import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/l10n/locale_resolution.dart';

void main() {
  final supported = AppLocalizations.supportedLocales;

  test(
      'unsupported languages follow the next preference or fall back to English',
      () {
    for (final code in ['de', 'es', 'fr', 'ru', 'el']) {
      expect(resolveAppLocale([Locale(code)], supported), const Locale('en'));
      expect(savedAppLocale(code, supported), isNull);
    }
    expect(
        resolveAppLocale(const [Locale('de'), Locale('zh', 'HK')], supported),
        traditionalChinese);
    expect(resolveAppLocale(null, supported), const Locale('en'));
    expect(resolveAppLocale([], supported), const Locale('en'));
  });

  test('Chinese script overrides region, otherwise TW HK MO select Hant', () {
    for (final region in ['TW', 'HK', 'MO']) {
      expect(resolveAppLocale([Locale('zh', region)], supported),
          traditionalChinese);
    }
    for (final locale in const [
      Locale('zh'),
      Locale('zh', 'CN'),
      Locale('zh', 'SG'),
      Locale.fromSubtags(
          languageCode: 'zh', scriptCode: 'Hans', countryCode: 'TW')
    ]) {
      expect(resolveAppLocale([locale], supported), const Locale('zh'));
    }
    expect(
        resolveAppLocale(const [
          Locale.fromSubtags(
              languageCode: 'zh', scriptCode: 'Hant', countryCode: 'CN')
        ], supported),
        traditionalChinese);
  });

  test('saved overrides round-trip without losing Chinese script', () {
    for (final loc in supported) {
      expect(savedAppLocale(loc.toString(), supported), loc);
    }
    expect(savedAppLocale('', supported), isNull);
  });
}
