import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:openlib/bookfinder/account/lite_password_login.dart';
import 'package:openlib/bookfinder/account/zlib_account_service.dart';

void main() {
  const a = 'https://a.example';
  const b = 'https://b.example';
  const c = 'https://c.example';
  const d = 'https://d.example';
  test('first failure notifies while probes are still pending', () async {
    final probes = Completer<List<String>>();
    final waiting = Completer<void>();
    final login = runLitePasswordLogin(
      enabled: () async => [a],
      probe: () => probes.future,
      authenticate: (_) async => throw const ZlibraryAuthException('failed'),
      onWaiting: () => waiting.complete(),
    );
    await waiting.future;
    probes.complete([a, b]);
    expect((await login)['retryOrigins'], [b]);
  });

  final calls = <String>[];
  setUp(calls.clear);

  test(
      'starts probes immediately but successful first login never waits for them',
      () async {
    final probe = Completer<List<String>>();
    var started = false;
    final reply = await runLitePasswordLogin(
        enabled: () async => [a],
        probe: () {
          started = true;
          return probe.future;
        },
        authenticate: (url) async {
          expect(started, isTrue);
          calls.add(url);
          return {'loggedIn': true};
        });
    expect(reply['loggedIn'], true);
    probe.complete([b, c]);
    expect(calls, [a]);
  });

  test(
      'failure returns a deduplicated HTTPS snapshot without retrying until confirmed',
      () async {
    Future<LoginReply> login(String url) async {
      calls.add(url);
      if (url != c) throw const ZlibraryAuthException('failed');
      return {'loggedIn': true};
    }

    final reply = await runLitePasswordLogin(
        enabled: () async => [a],
        probe: () async => [a, b, 'http://plain.example', '$b/', c, d],
        authenticate: login);
    expect(calls, [a]);
    expect(reply['retryOrigins'], [b, c, d]);
    final success = await runLitePasswordLogin(
        enabled: () => fail('do not refresh'),
        probe: () => fail('do not probe twice'),
        confirmed: reply['retryOrigins'] as List<String>,
        authenticate: login);
    expect(success['loggedIn'], true);
    expect(calls, [a, b, c]);
  });

  test('all confirmed mirrors are tried once in order without the previous cap',
      () async {
    final urls = List.generate(8, (i) => 'https://mirror$i.example');
    await expectLater(
        runLitePasswordLogin(
            enabled: () async => [],
            probe: () async => [],
            confirmed: urls,
            authenticate: (url) async {
              calls.add(url);
              throw const ZlibraryAuthException('failed');
            }),
        throwsException);
    expect(calls, urls);
  });
}
