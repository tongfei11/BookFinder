/// Canonical language names shared by filters and result metadata.
const bookLanguageNames = <String, String>{
  'zh': 'Chinese',
  'en': 'English',
  'es': 'Spanish',
  'fr': 'French',
  'de': 'German',
  'it': 'Italian',
  'pt': 'Portuguese',
  'ru': 'Russian',
  'ja': 'Japanese',
  'ko': 'Korean',
  'ar': 'Arabic',
  'hi': 'Hindi',
  'ml': 'Malayalam',
  'nl': 'Dutch',
  'pl': 'Polish',
  'tr': 'Turkish',
  'sv': 'Swedish',
  'id': 'Indonesian',
  'vi': 'Vietnamese',
  'cs': 'Czech',
  'el': 'Greek',
  'ro': 'Romanian',
  'hu': 'Hungarian',
  'uk': 'Ukrainian',
  'he': 'Hebrew',
  'th': 'Thai',
  'fa': 'Persian',
  'bn': 'Bengali',
  'fi': 'Finnish',
  'no': 'Norwegian',
  'da': 'Danish',
};

/// Metadata begins with a language name/code, or contains a bracketed code.
String? bookLanguageName(String? info) {
  if (info == null || info.trim().isEmpty) return null;
  final bracket =
      RegExp(r'\[([a-z]{2})\]', caseSensitive: false).firstMatch(info);
  if (bracket != null) {
    final name = bookLanguageNames[bracket.group(1)!.toLowerCase()];
    if (name != null) return name;
  }
  final first = info.split(',').first.trim().toLowerCase();
  if (first == '中文' || first == '简体中文' || first == '繁体中文' || first == '繁體中文') {
    return 'Chinese';
  }
  if (bookLanguageNames.containsKey(first)) return bookLanguageNames[first];
  for (final name in bookLanguageNames.values) {
    if (name.toLowerCase() == first) return name;
  }
  return null;
}
