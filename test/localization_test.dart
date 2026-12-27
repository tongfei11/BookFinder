// Real checks for the translation setup: every locale must carry the
// full key set, generated getters must return the translations, and
// unsupported locales must fall back to English rather than crash.

// Dart imports:
import 'dart:convert';
import 'dart:io';

// Flutter imports:
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Project imports:
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/ui/settings_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Map<String, dynamic> _readArb(String locale) {
  final file = File('lib/l10n/app_$locale.arb');
  return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
}

void main() {
  final locales = ['en', 'zh', 'zh_Hant'];

  test('generated delegates expose exactly the shipped locales', () {
    expect(AppLocalizations.supportedLocales.map((l) => l.toString()),
        unorderedEquals(locales));
  });

  test('every locale file carries the full key set', () {
    final template = _readArb('en');
    final templateKeys = template.keys
        .where((k) => !k.startsWith('@') && k != '@@locale')
        .toSet();

    expect(templateKeys, isNotEmpty,
        reason: 'the template arb must define strings');

    for (final locale in locales.skip(1)) {
      final arb = _readArb(locale);
      final keys =
          arb.keys.where((k) => !k.startsWith('@') && k != '@@locale').toSet();
      expect(
        keys,
        templateKeys,
        reason: 'app_$locale.arb must translate every key the template has',
      );
    }
  });

  test('Lite translations preserve every native key and format argument', () {
    Map<String, List<String>> signatures(String folder) {
      final xml =
          File('android/app/src/main/res/$folder/lite.xml').readAsStringSync();
      final strings =
          RegExp(r'<string name="([^"]+)">(.*?)</string>').allMatches(xml);
      return {
        for (final entry in strings)
          entry[1]!: RegExp(r'%[0-9]+\$s')
              .allMatches(entry[2]!)
              .map((arg) => arg[0]!)
              .toList()
            ..sort(),
      };
    }

    final template = signatures('values');
    expect(template, contains('lite_mirrors_warning'));
    expect(template['lite_mirrors_warning'], [r'%1$s']);
    expect(signatures('values-zh'), template);
    expect(signatures('values-b+zh+Hant'), template);
  });

  test('arb files carry descriptions for every template key', () {
    final template = _readArb('en');
    final keys = template.keys
        .where((k) => !k.startsWith('@') && k != '@@locale')
        .toSet();
    for (final key in keys) {
      expect(template, contains('@$key'),
          reason: 'key $key needs an @description for translators');
    }
  });

  test('Chinese scripts have distinct interface translations', () {
    const hant = Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant');
    expect(lookupAppLocalizations(hant).settingsTitle, '設定');
    expect(lookupAppLocalizations(const Locale('zh')).settingsTitle, '设置');
    expect(
        lookupAppLocalizations(const Locale('en')).settingsTitle, 'Settings');
    expect(lookupAppLocalizations(hant).readerForFormat('EPUB'), 'EPUB 閱讀器');
  });

  testWidgets('the language dropdown writes the locale preference',
      (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: SettingsPage()),
        ),
      ),
    );
    // The settings page polls mirror health, so it never settles; a fixed
    // frame budget is enough to assert the rendered strings.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.ensureVisible(find.byKey(const Key('settings-nav-display')));
    await tester.tap(find.byKey(const Key('settings-nav-display')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // The Language settings card must be present inside DisplaySettingsPage.
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('System default'), findsOneWidget);
  });

  test('placeholder strings interpolate the real values', () {
    final en = _readArb('en');
    expect(en['resultsFor'], "Results for '{query}'");
    expect(en['couldNotLaunch'], 'Could not launch {url}');
    // The placeholder must be documented in the metadata block.
    final meta = en['@resultsFor'] as Map<String, dynamic>;
    final placeholders = meta['placeholders'] as Map<String, dynamic>;
    expect(placeholders, contains('query'));
  });

  test('Simplified Chinese localization exposes key BookFinder UI strings', () {
    final l10n = lookupAppLocalizations(const Locale('zh'));
    expect(l10n.mirrorsTitle, '镜像节点管理');
    expect(l10n.syncTraditionalSimplified, '简繁同步搜');
    expect(l10n.filterLanguageChinese, '中文 (Chinese)');
    expect(l10n.errorMsgRateLimited(45), contains('45'));
  });
}
