// GitHub Releases update checker shared by both Flutter AboutPage and native
// Android LiteActivity.

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:openlib/services/logger.dart';

@immutable
class AppUpdateResult {
  const AppUpdateResult({
    required this.hasUpdate,
    required this.currentVersion,
    required this.latestVersion,
    required this.releaseUrl,
    this.releaseNotes = '',
    this.downloadUrl,
  });

  final bool hasUpdate;
  final String currentVersion;
  final String latestVersion;
  final String releaseUrl;
  final String releaseNotes;
  final String? downloadUrl;
}

class AppUpdateService {
  AppUpdateService._();

  static const String latestReleaseApiUrl =
      'https://api.github.com/repos/tongfei11/BookFinder/releases/latest';
  static const String releasesPageUrl =
      'https://github.com/tongfei11/BookFinder/releases';

  /// Compares two semantic version strings (e.g. `0.2.0` vs `v0.2.1` or
  /// `0.2.0+72` vs `0.2.0+73`). Returns > 0 when [latest] is newer than
  /// [current].
  static int compareVersions(
    String currentVersion,
    int currentBuild,
    String latestTag,
  ) {
    final cleanLatest =
        latestTag.trim().replaceFirst(RegExp(r'^[^0-9]*'), '');
    final latestParts = cleanLatest.split('+');
    final latestSemver = _parseSemver(latestParts.first);
    final currentSemver = _parseSemver(currentVersion.split('+').first);

    for (var i = 0; i < 3; i++) {
      final diff = latestSemver[i].compareTo(currentSemver[i]);
      if (diff != 0) return diff;
    }

    if (latestParts.length > 1) {
      final latestBuild = int.tryParse(latestParts[1]) ?? 0;
      final normalizedCurrent =
          currentBuild >= 1000 ? currentBuild % 1000 : currentBuild;
      final normalizedLatest =
          latestBuild >= 1000 ? latestBuild % 1000 : latestBuild;
      return normalizedLatest.compareTo(normalizedCurrent);
    }
    return 0;
  }

  static List<int> _parseSemver(String raw) {
    final segments = raw.split('-').first.split('.');
    return [
      for (var i = 0; i < 3; i++)
        i < segments.length ? (int.tryParse(segments[i]) ?? 0) : 0,
    ];
  }

  /// Strips common GitHub Release Markdown syntax (`#`, `**`, `` ` ``,
  /// `[label](url)`, `- `) into clean readable plain text for update dialogs.
  static String formatReleaseNotes(String raw) {
    final normalized = raw.replaceAll('\r\n', '\n').trim();
    if (normalized.isEmpty) return '';
    final lines = <String>[];
    for (var line in normalized.split('\n')) {
      var s = line.trimRight();
      // Headings: `## Title` -> `Title`
      s = s.replaceFirst(RegExp(r'^\s{0,3}#{1,6}\s+'), '');
      // Bullet list items: `- item` / `* item` -> `• item`
      s = s.replaceFirst(RegExp(r'^\s*[-*+]\s+'), '• ');
      // Links: `[label](url)` -> `label`
      s = s.replaceAllMapped(
        RegExp(r'\[([^\]]+)\]\([^)]+\)'),
        (m) => m.group(1) ?? '',
      );
      // Bold / italic / inline code markers
      s = s
          .replaceAll('**', '')
          .replaceAll('__', '')
          .replaceAll('`', '');
      lines.add(s);
    }
    return lines.join('\n').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
  }

  static Future<AppUpdateResult> checkForUpdate({Dio? dio}) async {
    final pkg = await PackageInfo.fromPlatform();
    final currentVer = pkg.version;
    final rawBuild = int.tryParse(pkg.buildNumber) ?? 0;
    final displayBuild = rawBuild >= 1000 ? rawBuild % 1000 : rawBuild;
    final currentLabel =
        displayBuild > 0 ? '$currentVer+$displayBuild' : currentVer;

    final client = dio ??
        createDioWithLogging(
          options: BaseOptions(
            connectTimeout: const Duration(seconds: 8),
            receiveTimeout: const Duration(seconds: 10),
            headers: const {
              'Accept': 'application/vnd.github+json',
              'User-Agent': 'BookFinder-UpdateChecker',
            },
          ),
        );

    final resp = await client.get<dynamic>(
      latestReleaseApiUrl,
      options: Options(validateStatus: (_) => true),
    );
    if (resp.statusCode != 200 || resp.data == null) {
      throw Exception('HTTP ${resp.statusCode ?? 0}');
    }
    final decoded = resp.data is String ? jsonDecode(resp.data) : resp.data;
    if (decoded is! Map) {
      throw Exception('Invalid release response');
    }

    final tagName = decoded['tag_name']?.toString().trim() ?? '';
    if (tagName.isEmpty) {
      throw Exception('Missing release tag');
    }
    final htmlUrl =
        decoded['html_url']?.toString().trim() ?? releasesPageUrl;
    final body = formatReleaseNotes(decoded['body']?.toString() ?? '');

    String? apkUrl;
    final assets = decoded['assets'];
    if (assets is List) {
      for (final asset in assets) {
        if (asset is! Map) continue;
        final name = asset['name']?.toString().toLowerCase() ?? '';
        final url = asset['browser_download_url']?.toString() ?? '';
        if (name.endsWith('.apk') && url.isNotEmpty) {
          apkUrl ??= url;
        }
      }
    }

    final hasUpdate = compareVersions(currentVer, rawBuild, tagName) > 0;
    return AppUpdateResult(
      hasUpdate: hasUpdate,
      currentVersion: currentLabel,
      latestVersion: tagName,
      releaseUrl: htmlUrl,
      releaseNotes: body,
      downloadUrl: apkUrl,
    );
  }
}
