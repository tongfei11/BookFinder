// Dart imports:
import 'dart:convert';

// Package imports:
import 'package:dio/dio.dart';

// Project imports:
import 'package:openlib/core/slum.dart';
import 'package:openlib/services/logger.dart';

/// Additional source of mirror candidates beyond open-slum.org.
abstract class MirrorCatalogueSource {
  String get id;

  Future<Map<MirrorService, List<SlumSite>>> fetch({Dio? dio});
}

/// Parses mirrors listed in Awesome-Zlibrary's Markdown table.
///
/// Mirrors from rows whose `国内网络是否能访问` column contains `✅`
/// (and does not contain `🚫`) are kept, capped at [maxMirrors], with
/// `http://` upgraded to `https://` cleanly.
List<SlumSite> parseAwesomeZlibraryMarkdown(
  String markdown, {
  int maxMirrors = 32,
}) {
  final results = <SlumSite>[];
  final seenHosts = <String>{};

  int? cnColumnIndex;
  int? urlColumnIndex;
  bool seenSeparator = false;

  void resetTable() {
    cnColumnIndex = null;
    urlColumnIndex = null;
    seenSeparator = false;
  }

  for (final rawLine in const LineSplitter().convert(markdown)) {
    final line = rawLine.trim();
    if (!line.startsWith('|')) {
      resetTable();
      continue;
    }

    final cells = _splitMarkdownRow(line);
    if (cells.isEmpty) {
      resetTable();
      continue;
    }

    if (_isSeparatorRow(cells)) {
      if (cnColumnIndex != null) {
        seenSeparator = true;
      }
      continue;
    }

    if (cnColumnIndex == null) {
      for (var i = 0; i < cells.length; i++) {
        if (cells[i].contains('国内网络是否能访问')) {
          cnColumnIndex = i;
        }
        if (urlColumnIndex == null &&
            (cells[i].contains('地址') ||
                cells[i].contains('网址') ||
                cells[i].contains('链接') ||
                cells[i].contains('域名') ||
                cells[i].toLowerCase().contains('url'))) {
          urlColumnIndex = i;
        }
      }
      urlColumnIndex ??= 0;
      seenSeparator = false;
      continue;
    }

    final cnIdx = cnColumnIndex;
    if (!seenSeparator || cnIdx == null || cnIdx >= cells.length) {
      continue;
    }

    final accessCell = cells[cnIdx];
    if (!accessCell.contains('✅') || accessCell.contains('🚫')) {
      continue;
    }

    final urlIdx = urlColumnIndex ?? 0;
    final primaryCell = urlIdx < cells.length ? cells[urlIdx] : cells.first;
    final extracted =
        _extractMirrorUrl(primaryCell) ?? _extractMirrorUrlFromCells(cells);
    if (extracted == null) continue;

    final normalized = normalizeSlumUrl(extracted);
    if (normalized.isEmpty) continue;

    final uri = Uri.tryParse(normalized);
    if (uri == null || uri.host.isEmpty) continue;
    final host = uri.host.toLowerCase();
    if (!seenHosts.add(host)) continue;

    results.add(SlumSite(
      service: MirrorService.zlibrary,
      url: normalized,
      host: host,
      status: SlumStatus.unknown,
      protection: Protection.unknown,
    ));

    if (results.length >= maxMirrors) {
      break;
    }
  }

  return results;
}

List<String> _splitMarkdownRow(String line) {
  var trimmed = line.trim();
  if (trimmed.startsWith('|')) trimmed = trimmed.substring(1);
  if (trimmed.endsWith('|')) trimmed = trimmed.substring(0, trimmed.length - 1);
  if (trimmed.isEmpty) return const [];
  return trimmed.split('|').map((c) => c.trim()).toList();
}

bool _isSeparatorRow(List<String> cells) {
  return cells.every((c) => RegExp(r'^:?-{2,}:?$').hasMatch(c.trim()));
}

final RegExp _markdownLinkRegex =
    RegExp(r'\[[^\]]*\]\((https?://[^\s\)]+)\)');
final RegExp _httpUrlRegex = RegExp(r'https?://[^\s\)\|<>"`]+');
final RegExp _bareHostRegex =
    RegExp(r'^(?:[a-zA-Z0-9-]+\.)+[a-zA-Z]{2,}(?:/[^\s]*)?$');

String? _extractMirrorUrl(String cell) {
  final mdMatch = _markdownLinkRegex.firstMatch(cell);
  if (mdMatch != null) {
    return _upgradeHttpToHttps(mdMatch.group(1)!);
  }
  final urlMatch = _httpUrlRegex.firstMatch(cell);
  if (urlMatch != null) {
    return _upgradeHttpToHttps(urlMatch.group(0)!);
  }
  final stripped = cell.replaceAll('`', '').trim();
  if (_bareHostRegex.hasMatch(stripped)) {
    return 'https://$stripped';
  }
  return null;
}

String? _extractMirrorUrlFromCells(List<String> cells) {
  for (final cell in cells) {
    final found = _extractMirrorUrl(cell);
    if (found != null) return found;
  }
  return null;
}

String _upgradeHttpToHttps(String raw) {
  if (raw.startsWith('http://')) {
    return 'https://${raw.substring('http://'.length)}';
  }
  return raw;
}

/// Fetches verified Z-Library mirror candidates from dongyubin/Awesome-Zlibrary,
/// with jsDelivr CDN fallbacks and verified cold-start seeds for China networks.
class AwesomeZlibrarySource implements MirrorCatalogueSource {
  AwesomeZlibrarySource({
    List<String>? endpointUrls,
    this.maxMirrors = 32,
    bool? enableFallbackSeeds,
  })  : endpointUrls = endpointUrls ?? defaultEndpointUrls,
        enableFallbackSeeds = enableFallbackSeeds ?? (endpointUrls == null);

  static const List<String> defaultEndpointUrls = [
    'https://raw.githubusercontent.com/dongyubin/Awesome-Zlibrary/main/README.md',
    'https://cdn.jsdelivr.net/gh/dongyubin/Awesome-Zlibrary@main/README.md',
    'https://fastly.jsdelivr.net/gh/dongyubin/Awesome-Zlibrary@main/README.md',
    'https://api.github.com/repos/dongyubin/Awesome-Zlibrary/readme',
  ];

  static const List<String> fallbackSeedUrls = [
    'https://z-lib.gd',
    'https://z-lib.gl',
    'https://z-library.ec',
    'https://z-library.website',
    'https://z-library.qa',
    'https://zh.zlib.li',
    'https://z-library.gy',
    'https://z-lib.by',
    'https://intl.su',
  ];

  final List<String> endpointUrls;
  final int maxMirrors;
  final bool enableFallbackSeeds;

  @override
  String get id => 'awesome-zlibrary';

  @override
  Future<Map<MirrorService, List<SlumSite>>> fetch({Dio? dio}) async {
    final client = dio ??
        createDioWithLogging(
          options: BaseOptions(
            connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 12),
          ),
        );

    for (final url in endpointUrls) {
      try {
        final response = await client.get<dynamic>(
          url,
          options: Options(
            responseType: ResponseType.plain,
            validateStatus: (_) => true,
            headers: {
              'Accept': url.contains('api.github.com')
                  ? 'application/vnd.github+json'
                  : 'text/plain, text/markdown',
            },
          ),
        );

        if (response.statusCode != 200 || response.data == null) {
          continue;
        }

        final markdown = _decodeResponseMarkdown(response.data.toString(), url);
        if (markdown == null || markdown.isEmpty) continue;

        final parsed = parseAwesomeZlibraryMarkdown(
          markdown,
          maxMirrors: maxMirrors,
        );
        if (parsed.isNotEmpty) {
          AppLogger().info(
            'awesome-zlibrary: ${parsed.length} zlibrary mirrors',
            tag: 'SlumCatalogue',
          );
          return {MirrorService.zlibrary: parsed};
        }
      } catch (e) {
        AppLogger().warning(
          'awesome-zlibrary endpoint unreachable',
          tag: 'SlumCatalogue',
          error: e,
          metadata: {'url': url},
        );
      }
    }

    if (enableFallbackSeeds) {
      final seeds = [
        for (final seed in fallbackSeedUrls)
          SlumSite(
            service: MirrorService.zlibrary,
            url: normalizeSlumUrl(seed),
            host: Uri.parse(seed).host.toLowerCase(),
            status: SlumStatus.unknown,
            protection: Protection.unknown,
          ),
      ];
      AppLogger().info(
        'awesome-zlibrary: using ${seeds.length} verified fallback seeds',
        tag: 'SlumCatalogue',
      );
      return {MirrorService.zlibrary: seeds};
    }

    return const {};
  }

  String? _decodeResponseMarkdown(String body, String url) {
    final trimmed = body.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('{')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map<String, dynamic>) {
          final content = decoded['content'];
          final encoding = decoded['encoding'];
          if (content is String && encoding == 'base64') {
            final cleanBase64 = content.replaceAll(RegExp(r'\s+'), '');
            return utf8.decode(base64Decode(cleanBase64));
          }
          if (content is String) {
            return content;
          }
        }
      } catch (_) {
        // Not JSON; fall back to treating it as plain markdown only if not GitHub API.
        if (url.contains('api.github.com')) return null;
      }
    }
    return body;
  }
}
