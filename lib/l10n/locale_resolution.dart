import 'package:flutter/widgets.dart';

const traditionalChinese =
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant');

Locale? savedAppLocale(String code, Iterable<Locale> supported) {
  for (final locale in supported) {
    if (locale.toString() == code) return locale;
  }
  return null;
}

Locale resolveAppLocale(
    Iterable<Locale>? preferred, Iterable<Locale> supported) {
  for (final locale in preferred ?? const <Locale>[]) {
    if (locale.languageCode == 'zh') {
      final useTraditional = locale.scriptCode == 'Hant' ||
          (locale.scriptCode == null &&
              const {'TW', 'HK', 'MO'}.contains(locale.countryCode));
      if (useTraditional && supported.contains(traditionalChinese)) {
        return traditionalChinese;
      }
    }
    final base = Locale(locale.languageCode);
    if (supported.contains(base)) return base;
  }
  return supported.contains(const Locale('en'))
      ? const Locale('en')
      : supported.first;
}
