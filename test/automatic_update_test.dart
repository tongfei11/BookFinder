import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:openlib/bookfinder/update/automatic_update.dart';
import 'package:openlib/bookfinder/update/app_update_service.dart';
import 'package:openlib/services/database.dart';

class _Db extends MyLibraryDb {
  _Db() : super.internalForTest();
  final data = <String, dynamic>{};
  @override
  Future<dynamic> getPreference(String name) async =>
      data[name] ?? (throw 'Preference $name not found');
  @override
  Future<void> savePreference(String name, dynamic value) async {
    data[name] = value is bool ? (value ? 1 : 0) : value;
  }
}

void main() {
  final day = const Duration(days: 1);
  late _Db db;
  late DateTime time;
  late AutomaticUpdate updates;
  late int calls;
  late String tag;
  AutomaticUpdate create() => AutomaticUpdate(db,
      now: () => time,
      fetch: () async {
        calls++;
        if (tag.isEmpty) throw TimeoutException('offline');
        return AppUpdateResult(
            hasUpdate: true,
            currentVersion: '0.3.0',
            latestVersion: tag,
            releaseUrl: '');
      });
  setUp(() {
    db = _Db();
    calls = 0;
    time = DateTime.utc(2026);
    tag = 'v0.3.1';
    updates = create();
  });
  test('offline failures are silent and throttled across restarts', () async {
    tag = '';
    expect(await updates.check(), isNull);
    time = time.add(day - const Duration(seconds: 1));
    expect(await create().check(), isNull);
    expect(calls, 1);
    time = time.add(const Duration(seconds: 1));
    tag = 'v0.3.1';
    expect(await updates.check(), isNotNull);
  });
  test('disabled preference persists and manual checks bypass it', () async {
    expect(await updates.enabled(), isTrue);
    await updates.setEnabled(false);
    expect(await create().check(), isNull);
    expect(calls, 0);
    expect((await updates.manual()).latestVersion, tag);
  });
  test('skip only suppresses that release and respects manual checks',
      () async {
    await updates.skip(tag);
    expect(await create().check(), isNull);
    expect((await updates.manual()).latestVersion, tag);
    tag = 'v0.3.2';
    time = time.add(day);
    expect((await updates.check())?.latestVersion, tag);
  });
  test('concurrent checks and disabling while in flight', () async {
    final started = Completer<void>();
    final done = Completer<void>();
    final service = AutomaticUpdate(db, fetch: () async {
      started.complete();
      await done.future;
      return updates.manual();
    });
    final pending = service.check();
    await started.future;
    expect(await service.check(), isNull);
    await service.setEnabled(false);
    done.complete();
    expect(await pending, isNull);
    expect(calls, 1);
  });
}
