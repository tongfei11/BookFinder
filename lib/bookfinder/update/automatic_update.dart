import 'package:dio/dio.dart';
import 'package:openlib/services/database.dart';
import 'app_update_service.dart';

class AutomaticUpdate {
  AutomaticUpdate(this.db, {this.fetch = _fetch, this.now = DateTime.now});
  static final instance = AutomaticUpdate(MyLibraryDb.instance);
  final MyLibraryDb db;
  final Future<AppUpdateResult> Function() fetch;
  final DateTime Function() now;
  static const _enabled = 'update.auto.enabled';
  static const _last = 'update.auto.lastAttempt';
  static const _skip = 'update.auto.skipped';
  bool _busy = false;
  int _generation = 0;

  static Future<AppUpdateResult> _fetch() async {
    final client =
        Dio(BaseOptions(headers: {'User-Agent': 'BookFinder-UpdateChecker'}));
    try {
      return await AppUpdateService.checkForUpdate(dio: client)
          .timeout(const Duration(seconds: 10));
    } finally {
      client.close(force: true);
    }
  }

  Future<dynamic> _read(String key) async {
    try {
      return await db.getPreference(key);
    } on String catch (e) {
      if (e != 'Preference $key not found') rethrow;
      return null;
    }
  }

  Future<bool> enabled() async => await _read(_enabled) != 0;
  Future<void> setEnabled(bool value) async {
    _generation++;
    await db.savePreference(_enabled, value);
  }

  Future<void> skip(String tag) =>
      db.savePreference(_skip, tag.split('+').first);

  Future<AppUpdateResult>? _request;

  Future<AppUpdateResult> _requestUpdate() =>
      _request ??= fetch().whenComplete(() => _request = null);

  Future<AppUpdateResult> manual() {
    _generation++;
    return _requestUpdate();
  }

  Future<AppUpdateResult?> check() async {
    if (_busy || _request != null) return null;
    _busy = true;
    final generation = _generation;
    try {
      if (!await enabled()) return null;
      final time = now().millisecondsSinceEpoch;
      final last = await _read(_last);
      if (last is int &&
          time >= last &&
          time - last < const Duration(days: 1).inMilliseconds) {
        return null;
      }
      if (generation != _generation) return null;
      // Throttle failed attempts as well, especially on unreachable networks.
      await db.savePreference(_last, time);
      final result = await _requestUpdate();
      if (!result.hasUpdate ||
          await _read(_skip) == result.latestVersion.split('+').first ||
          !await enabled() ||
          generation != _generation) {
        return null;
      }
      return result;
    } catch (_) {
      return null;
    } finally {
      _busy = false;
    }
  }
}
