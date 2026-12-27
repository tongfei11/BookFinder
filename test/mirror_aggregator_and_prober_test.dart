// Dart imports:
import 'dart:convert';
import 'dart:io';

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// Project imports:
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/services/preference_store.dart';
import 'package:openlib/services/slum_catalogue.dart';
import 'package:openlib/state/state.dart';

String _slumCardHtml(String host, {String status = 'up'}) => '''
<div class="card" id="service.$host">
  <a class="card-title" href="https://$host">https://$host</a>
  <span class="status-badge $status">$status</span>
</div>
''';

void main() {
  group('Awesome-Zlibrary markdown parser & source', () {
    test('filters ✅ without 🚫, upgrades http->https, ignores other tables, caps at 32',
        () {
      final rows = StringBuffer();
      for (var i = 1; i <= 35; i++) {
        rows.writeln(
            '| http://m$i.zlib.example | 镜像 $i | ✅ 可用 |');
      }

      final markdown = '''
## 客户端下载
| 平台 | 下载链接 | 说明 |
| --- | --- | --- |
| Windows | https://ignored.example/app | ✅ |

## 最新镜像地址
| 网址 | 备注 | 国内网络是否能访问 |
| --- | --- | --- |
| [https://good.zlib.example](https://good.zlib.example) | 主站 | ✅ 直连 |
| https://blocked.zlib.example | 被墙 | ✅ 曾经可用 🚫 |
| https://dead.zlib.example | 失效 | ❌ |
${rows.toString()}
''';

      final sites = parseAwesomeZlibraryMarkdown(markdown);
      expect(sites.length, 32);
      expect(sites.first.host, 'good.zlib.example');
      expect(sites.first.url, 'https://good.zlib.example');
      expect(sites[1].url, 'https://m1.zlib.example');
      expect(sites.any((s) => s.host == 'blocked.zlib.example'), isFalse);
      expect(sites.any((s) => s.host == 'dead.zlib.example'), isFalse);
      expect(sites.any((s) => s.host == 'ignored.example'), isFalse);
    });

    test('AwesomeZlibrarySource falls back from raw README to GitHub API base64',
        () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      const md = '''
| 地址 | 国内网络是否能访问 |
| --- | --- |
| https://fallback-api.z-lib.example | ✅ |
''';

      server.listen((req) async {
        if (req.uri.path == '/raw') {
          req.response.statusCode = 404;
          await req.response.close();
        } else if (req.uri.path == '/api') {
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({
              'encoding': 'base64',
              'content': base64Encode(utf8.encode(md)),
            }));
          await req.response.close();
        } else {
          req.response.statusCode = 404;
          await req.response.close();
        }
      });

      final source = AwesomeZlibrarySource(endpointUrls: [
        'http://127.0.0.1:${server.port}/raw',
        'http://127.0.0.1:${server.port}/api',
      ]);

      final result = await source.fetch();
      final zlibs = result[MirrorService.zlibrary] ?? const [];
      expect(zlibs.map((e) => e.host), ['fallback-api.z-lib.example']);
    });
  });

  group('SlumCatalogue failover & multi-source merge', () {
    test('falls back to secondary SLUM base URL and merges Awesome-Zlibrary',
        () async {
      final deadServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final deadPort = deadServer.port;
      await deadServer.close(force: true);

      final backupServer =
          await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(backupServer.close);

      backupServer.listen((req) async {
        if (req.uri.path == '/zlibrary.html') {
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.html
            ..write(_slumCardHtml('slum-primary.zlib.example'));
        } else if (req.uri.path == '/awesome.md') {
          req.response
            ..statusCode = 200
            ..write('''
| 网址 | 国内网络是否能访问 |
| --- | --- |
| https://slum-primary.zlib.example | ✅ |
| https://awesome-only.zlib.example | ✅ |
''');
        } else {
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.html
            ..write(_slumCardHtml('ok.example'));
        }
        await req.response.close();
      });

      final catalogue = SlumCatalogue(
        baseUrl: 'http://127.0.0.1:$deadPort',
        fallbackBaseUrls: ['http://127.0.0.1:${backupServer.port}'],
        extraSources: [
          AwesomeZlibrarySource(
            endpointUrls: ['http://127.0.0.1:${backupServer.port}/awesome.md'],
          ),
        ],
      );

      final zlibs = await catalogue.sites(MirrorService.zlibrary);
      expect(
        zlibs.map((s) => s.host).toList(),
        ['slum-primary.zlib.example', 'awesome-only.zlib.example'],
      );
      // Primary SLUM metadata (status: up) must not be overwritten by unknown.
      expect(zlibs.first.status, SlumStatus.up);
      expect(zlibs.last.status, SlumStatus.unknown);
    });
  });

  group('MirrorProber', () {
    test('follows Z-Library redirects on /eapi/info/domains and detects 517',
        () async {
      final targetServer =
          await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final redirectServer =
          await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final blockedServer =
          await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(targetServer.close);
      addTearDown(redirectServer.close);
      addTearDown(blockedServer.close);

      targetServer.listen((req) async {
        if (req.uri.path == '/eapi/info/domains') {
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({
              'success': 1,
              'domains': ['127.0.0.1:${targetServer.port}', 'mirror2.example'],
            }));
        } else {
          req.response.statusCode = 404;
        }
        await req.response.close();
      });

      redirectServer.listen((req) async {
        req.response.statusCode = 302;
        req.response.headers.set(
          'location',
          'http://127.0.0.1:${targetServer.port}/eapi/info/domains',
        );
        await req.response.close();
      });

      blockedServer.listen((req) async {
        req.response
          ..statusCode = 517
          ..write('Blocked by DiamWall');
        await req.response.close();
      });

      final prober = MirrorProber(maxConcurrency: 2);
      final ok = await prober
          .probeZlibrary('http://127.0.0.1:${redirectServer.port}');
      expect(ok.reachable, isTrue);
      expect(ok.status, ProbeStatus.reachable);
      expect(ok.finalOrigin, 'http://127.0.0.1:${targetServer.port}');
      expect(ok.discoveredDomains, contains('mirror2.example'));

      final blocked = await prober
          .probeZlibrary('http://127.0.0.1:${blockedServer.port}');
      expect(blocked.reachable, isFalse);
      expect(blocked.status, ProbeStatus.diamWall);
      expect(blocked.isFirewallBlocked, isTrue);
      expect(blocked.isUnreachableLocally, isFalse);
    });

    test('bounds concurrent probes to maxConcurrency', () async {
      final servers = await Future.wait([
        for (var i = 0; i < 6; i++)
          HttpServer.bind(InternetAddress.loopbackIPv4, 0),
      ]);
      for (final s in servers) {
        addTearDown(s.close);
      }

      var inFlight = 0;
      var maxObserved = 0;
      for (final s in servers) {
        s.listen((req) async {
          inFlight++;
          if (inFlight > maxObserved) maxObserved = inFlight;
          await Future<void>.delayed(const Duration(milliseconds: 30));
          inFlight--;
          req.response.statusCode = 200;
          await req.response.close();
        });
      }

      final prober = MirrorProber(maxConcurrency: 2);
      final sites = [
        for (var i = 0; i < 6; i++)
          SlumSite(
            service: MirrorService.libgen,
            url: 'http://127.0.0.1:${servers[i].port}',
            host: '127.0.0.1',
            status: SlumStatus.up,
            protection: Protection.none,
          ),
      ];

      final results = await prober.probeBatch(MirrorService.libgen, sites);
      expect(results.length, 6);
      expect(maxObserved, lessThanOrEqualTo(2));
    });
  });

  group('MirrorCircuitBreaker', () {
    test('trips after 2 failures for 10m and resets on success, but never trips custom',
        () {
      var now = DateTime.utc(2026, 1, 1, 12, 0, 0);
      final breaker = MirrorCircuitBreaker(clock: () => now);

      breaker.setCustomHosts(MirrorService.zlibrary, {'pinned.zlib.example'});

      // First failure keeps closed.
      breaker.recordFailure(MirrorService.zlibrary, 'bad.zlib.example',
          reason: 'timeout');
      expect(breaker.isOpen(MirrorService.zlibrary, 'bad.zlib.example'), isFalse);

      // Second failure opens for 10 minutes.
      breaker.recordFailure(MirrorService.zlibrary, 'bad.zlib.example',
          reason: '517');
      expect(breaker.isOpen(MirrorService.zlibrary, 'bad.zlib.example'), isTrue);

      now = now.add(const Duration(minutes: 9, seconds: 59));
      expect(breaker.isOpen(MirrorService.zlibrary, 'bad.zlib.example'), isTrue);

      now = now.add(const Duration(seconds: 2));
      expect(breaker.isOpen(MirrorService.zlibrary, 'bad.zlib.example'), isFalse);

      // Custom mirror never trips.
      for (var i = 0; i < 5; i++) {
        breaker.recordFailure(MirrorService.zlibrary, 'pinned.zlib.example',
            reason: '517');
      }
      expect(breaker.isOpen(MirrorService.zlibrary, 'pinned.zlib.example'),
          isFalse);
    });

    test('parses HTTP 429 Retry-After seconds and tracks provider cooldown', () {
      var now = DateTime.utc(2026, 1, 1, 12, 0, 0);
      final breaker = MirrorCircuitBreaker(clock: () => now);

      expect(
        MirrorCircuitBreaker.parseRetryAfter('45', now: () => now),
        const Duration(seconds: 45),
      );
      expect(
        MirrorCircuitBreaker.parseRetryAfter(
          'Thu, 01 Jan 2026 12:02:00 GMT',
          now: () => now,
        ),
        const Duration(seconds: 120),
      );

      breaker.recordRateLimit(MirrorService.libgen,
          retryAfterHeader: '30');
      expect(breaker.isProviderRateLimited(MirrorService.libgen), isTrue);
      expect(breaker.providerCooldownRemaining(MirrorService.libgen),
          const Duration(seconds: 30));

      now = now.add(const Duration(seconds: 31));
      expect(
          breaker.isProviderRateLimited(MirrorService.libgen), isFalse);
    });
  });

  group('InstanceManager custom mirrors + probing + circuit integration', () {
    test('pins custom mirrors first, excludes blocked/tripped, uses finalOrigin',
        () async {
      final goodZlib = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final redirZlib = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final blockedZlib =
          await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final customDead = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final slumServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(goodZlib.close);
      addTearDown(redirZlib.close);
      addTearDown(blockedZlib.close);
      addTearDown(customDead.close);
      addTearDown(slumServer.close);

      goodZlib.listen((req) async {
        if (req.uri.path == '/eapi/info/domains') {
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'success': 1, 'domains': ['good.local']}));
        } else {
          req.response.statusCode = 404;
        }
        await req.response.close();
      });

      redirZlib.listen((req) async {
        req.response.statusCode = 302;
        req.response.headers.set(
          'location',
          'http://127.0.0.1:${goodZlib.port}/eapi/info/domains',
        );
        await req.response.close();
      });

      blockedZlib.listen((req) async {
        req.response.statusCode = 517;
        await req.response.close();
      });

      customDead.listen((req) async {
        req.response.statusCode = 517;
        await req.response.close();
      });

      slumServer.listen((req) async {
        if (req.uri.path == '/zlibrary.html') {
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.html
            ..write('''
<div class="card" id="z.r">
  <a class="card-title" href="http://127.0.0.1:${redirZlib.port}">http://127.0.0.1:${redirZlib.port}</a>
  <span class="status-badge up">up</span>
</div>
<div class="card" id="z.b">
  <a class="card-title" href="http://127.0.0.1:${blockedZlib.port}">http://127.0.0.1:${blockedZlib.port}</a>
  <span class="status-badge up">up</span>
</div>
''');
        } else {
          req.response.statusCode = 200;
          req.response.write('');
        }
        await req.response.close();
      });

      final manager = InstanceManager.forTest(
        catalogue: SlumCatalogue(baseUrl: 'http://127.0.0.1:${slumServer.port}'),
        store: MemoryPreferenceStore(),
      );

      final added = await manager.addCustomMirror(
        MirrorService.zlibrary,
        'http://127.0.0.1:${customDead.port}/extra',
      );
      expect(added, isNotNull);
      expect(added!.url, 'http://127.0.0.1:${customDead.port}');

      await manager.probeService(MirrorService.zlibrary);
      final urls = await manager.enabledUrls(MirrorService.zlibrary);

      // The fixture has no LibGen mirrors. A completed empty probe is not
      // the same as never testing that service.
      expect(manager.hasCompletedProbe(MirrorService.libgen), isFalse);
      expect(await manager.probeService(MirrorService.libgen), isEmpty);
      expect(manager.hasCompletedProbe(MirrorService.libgen), isTrue);

      // Custom mirror stays pinned first despite 517; blocked catalogue mirror
      // is excluded; redirecting catalogue mirror resolves to finalOrigin.
      expect(urls, [
        'http://127.0.0.1:${customDead.port}',
        'http://127.0.0.1:${goodZlib.port}',
      ]);
      expect(normalizeCustomMirrorUrl('example.com/abc'), 'https://example.com');
    });

    test(
        'persists lastWorkingHosts priority across instances and emits progressive statusRevision',
        () async {
      final probeLog = <String>[];
      final m1Unreachable =
          await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final m2Fast = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final m3Slow = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final slumServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(m1Unreachable.close);
      addTearDown(m2Fast.close);
      addTearDown(m3Slow.close);
      addTearDown(slumServer.close);

      m1Unreachable.listen((req) async {
        probeLog.add('m1');
        req.response.statusCode = 500;
        await req.response.close();
      });
      m2Fast.listen((req) async {
        probeLog.add('m2');
        if (req.uri.path == '/eapi/info/domains') {
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'success': 1, 'domains': ['fast.local']}));
        } else {
          req.response.statusCode = 404;
        }
        await req.response.close();
      });
      m3Slow.listen((req) async {
        probeLog.add('m3');
        await Future<void>.delayed(const Duration(milliseconds: 40));
        if (req.uri.path == '/eapi/info/domains') {
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'success': 1, 'domains': ['slow.local']}));
        } else {
          req.response.statusCode = 404;
        }
        await req.response.close();
      });

      slumServer.listen((req) async {
        if (req.uri.path == '/zlibrary.html') {
          // Put m1 (unprotected up) ahead of m2/m3 (protected) so default
          // SLUM sortAuto probes m1 first unless lastWorkingHosts overrides it.
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.html
            ..write('''
<div class="card" id="z.m1">
  <a class="card-title" href="http://127.0.0.1:${m1Unreachable.port}">http://127.0.0.1:${m1Unreachable.port}</a>
  <span class="status-badge up">up</span>
</div>
<div class="card" id="z.m3">
  <a class="card-title" href="http://127.0.0.1:${m3Slow.port}">http://127.0.0.1:${m3Slow.port}</a>
  <span class="status-badge protected">protected</span>
</div>
<div class="card" id="z.m2">
  <a class="card-title" href="http://127.0.0.1:${m2Fast.port}">http://127.0.0.1:${m2Fast.port}</a>
  <span class="status-badge protected">protected</span>
</div>
''');
        } else {
          req.response.statusCode = 200;
          req.response.write('');
        }
        await req.response.close();
      });

      final sharedStore = MemoryPreferenceStore();
      final first = InstanceManager.forTest(
        catalogue: SlumCatalogue(baseUrl: 'http://127.0.0.1:${slumServer.port}'),
        store: sharedStore,
        prober: MirrorProber(maxConcurrency: 1),
      );

      final revisions = <int>[];
      first.statusRevision.addListener(() {
        revisions.add(first.statusRevision.value);
      });

      await first.probeService(MirrorService.zlibrary);
      expect(probeLog, ['m1', 'm3', 'm2']);
      // Start + finish = 2 batched notifications (prevents per-mirror UI flicker).
      expect(revisions.length, 2);
      expect(
        await first.lastWorkingHosts(MirrorService.zlibrary),
        [
          '127.0.0.1:${m2Fast.port}',
          '127.0.0.1:${m3Slow.port}',
        ],
      );

      probeLog.clear();
      final second = InstanceManager.forTest(
        catalogue: SlumCatalogue(baseUrl: 'http://127.0.0.1:${slumServer.port}'),
        store: sharedStore,
        prober: MirrorProber(maxConcurrency: 1),
      );
      await second.probeService(MirrorService.zlibrary);
      expect(probeLog, ['m2', 'm3', 'm1']);
    });

    test(
        'serviceInstancesProvider re-evaluates when mirrorStatusRevisionProvider increments',
        () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final slumServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      addTearDown(slumServer.close);

      server.listen((req) async {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'success': 1, 'domains': ['ok.local']}));
        await req.response.close();
      });

      slumServer.listen((req) async {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.html
          ..write(req.uri.path == '/zlibrary.html'
              ? '''
<div class="card" id="z.ok">
  <a class="card-title" href="http://127.0.0.1:${server.port}">http://127.0.0.1:${server.port}</a>
  <span class="status-badge protected">protected</span>
</div>
'''
              : '');
        await req.response.close();
      });

      final manager = InstanceManager.forTest(
        catalogue: SlumCatalogue(baseUrl: 'http://127.0.0.1:${slumServer.port}'),
        store: MemoryPreferenceStore(),
      );
      final container = ProviderContainer(
        overrides: [instanceManagerProvider.overrideWithValue(manager)],
      );
      addTearDown(container.dispose);

      final initial = await container
          .read(serviceInstancesProvider(MirrorService.zlibrary).future);
      expect(initial.single.probeResult, isNull);

      await manager.probeService(MirrorService.zlibrary);
      container.read(mirrorStatusRevisionProvider.notifier).state++;

      final updated = await container
          .read(serviceInstancesProvider(MirrorService.zlibrary).future);
      expect(updated.single.probeResult?.reachable, isTrue);
    });
  });
}
