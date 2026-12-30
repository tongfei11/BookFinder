import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:openlib/services/database.dart';

class ReaderApp {
  const ReaderApp({required this.id, required this.label});
  final String id;
  final String label;
}

/// Persists per-format choices and migrates legacy external-reader switches.
class ReaderPreferences {
  ReaderPreferences({MyLibraryDb? database})
      : _database = database ?? MyLibraryDb.instance;
  final MyLibraryDb _database;

  Future<String> read(String format, {bool legacyExternal = false}) async {
    final normalized = format.toLowerCase();
    try {
      final saved = await _database.getPreference('${normalized}ReaderApp');
      if (saved is String && saved.isNotEmpty) {
        return saved == 'internal' ? 'ask' : saved;
      }
    } catch (_) {
      // Legacy preferences fall through to the external chooser default.
    }
    return 'ask';
  }

  Future<void> save(String format, String reader) =>
      _database.savePreference('${format.toLowerCase()}ReaderApp', reader);
}

class ReaderApps {
  const ReaderApps();
  static const _channel = MethodChannel('openlib/readers');

  static bool get showsExternalChooser =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  static String mimeType(String format) {
    switch (format.trim().toLowerCase()) {
      case 'epub':
        return 'application/epub+zip';
      case 'pdf':
        return 'application/pdf';
      case 'mobi':
      case 'azw':
      case 'azw3':
        return 'application/x-mobipocket-ebook';
      case 'fb2':
        return 'application/x-fictionbook+xml';
      case 'djvu':
        return 'image/vnd.djvu';
      case 'txt':
        return 'text/plain';
      case 'cbz':
        return 'application/vnd.comicbook+zip';
      case 'cbr':
        return 'application/vnd.comicbook-rar';
      default:
        return '*/*';
    }
  }

  Future<List<ReaderApp>> installedReaders(String format) async {
    try {
      final values = await _channel
          .invokeListMethod<dynamic>('readers', {'mimeType': mimeType(format)});
      return (values ?? [])
          .map((value) => ReaderApp(
                id: value['id'] as String,
                label: value['label'] as String,
              ))
          .toList();
    } on MissingPluginException {
      return [];
    }
  }

  /// Opens [path] in an external reader.
  ///
  /// On macOS, a specific [reader] app name/bundle identifier is honored via
  /// `open -a`; otherwise (`ask`/`internal`/empty) macOS opens the file with
  /// the system default app for its extension (e.g. Apple Books for EPUB,
  /// Preview for PDF), falling back to revealing the file in Finder when no
  /// handler is registered (e.g. `.mobi`/`.azw3`).
  Future<void> openBook(
      {required String path,
      required String format,
      required String reader}) async {
    if (!kIsWeb &&
        Platform.isMacOS &&
        !Platform.environment.containsKey('FLUTTER_TEST')) {
      final normalizedReader = reader.trim();
      final hasExplicitReader = normalizedReader.isNotEmpty &&
          normalizedReader != 'ask' &&
          normalizedReader != 'internal';
      final args = hasExplicitReader ? ['-a', normalizedReader, path] : [path];
      final result = await Process.run('open', args);
      if (result.exitCode == 0) return;
      if (!hasExplicitReader) {
        // Fallback: if no app is associated (e.g. .mobi/.azw3), reveal in Finder.
        final reveal = await Process.run('open', ['-R', path]);
        if (reveal.exitCode == 0) return;
      }
      throw PlatformException(
        code: 'open_failed',
        message: result.stderr.toString(),
      );
    }
    if (!kIsWeb &&
        Platform.isWindows &&
        !Platform.environment.containsKey('FLUTTER_TEST')) {
      final result = await Process.run('cmd', ['/c', 'start', '', path]);
      if (result.exitCode == 0) return;
      final reveal = await Process.run('explorer', ['/select,$path']);
      if (reveal.exitCode == 0) return;
      throw PlatformException(
        code: 'open_failed',
        message: result.stderr.toString(),
      );
    }
    try {
      await _channel.invokeMethod<void>('open', {
        'path': path,
        'mimeType': mimeType(format),
        'reader': reader,
      });
    } on MissingPluginException {
      throw PlatformException(
          code: 'reader_unavailable', message: 'No reader channel available');
    }
  }
}
