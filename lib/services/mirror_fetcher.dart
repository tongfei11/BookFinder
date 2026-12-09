import 'dart:async';
import 'dart:convert';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:openlib/services/platform_utils.dart';

/// A missing link during Anna's queue is a pending result, not a failure.
class MirrorPageState {
  const MirrorPageState(this.links, this.seconds, this.challenge);
  final List<String> links;
  final int? seconds;
  final bool challenge;

  factory MirrorPageState.decode(dynamic value) {
    final data = value is String ? jsonDecode(value) : value;
    if (data is! Map) return const MirrorPageState([], null, false);
    final links =
        (data['links'] as List? ?? []).whereType<String>().where((link) {
      final uri = Uri.tryParse(link);
      return uri != null &&
          uri.host.isNotEmpty &&
          (uri.scheme == 'https' || uri.scheme == 'http');
    }).toList();
    final text = data['text'] as String? ?? '';
    final match = RegExp(r'(\d+)\s*(?:seconds?|秒)', caseSensitive: false)
        .firstMatch(text);
    return MirrorPageState(
        links,
        match == null ? null : int.tryParse(match.group(1)!),
        data['challenge'] == true);
  }
}

/// Keeps the queue page alive while the user browses the app. It never opens UI.
class MirrorFetcherService {
  static final MirrorFetcherService _instance =
      MirrorFetcherService._internal();
  factory MirrorFetcherService() => _instance;
  MirrorFetcherService._internal();

  Future<List<String>> fetchMirrors(
    String url, {
    Future<dynamic>? cancelled,
    InAppWebViewKeepAlive? session,
    void Function(int seconds)? onWaiting,
  }) async {
    if (PlatformUtils.isLinux) return [];
    final result = Completer<List<String>>();
    HeadlessInAppWebView? view;
    InAppWebViewController? controller;
    Future<MirrorPageState> inspect() async {
      if (controller == null) return const MirrorPageState([], null, false);
      final value = await controller!.evaluateJavascript(source: r'''
          (() => {
            const slow = location.pathname.includes('/slow_download/');
            const anchors = slow
              ? document.querySelectorAll('p.mb-4.text-xl.font-bold a[href]')
              : document.querySelectorAll('ul > li > a[href]');
            return JSON.stringify({
              links: Array.from(anchors, a => a.href),
              text: document.body?.innerText || '',
              challenge: !!document.querySelector('iframe[src*="challenges.cloudflare.com"], .cf-turnstile, .g-recaptcha')
            });
          })();
        ''');
      return MirrorPageState.decode(value);
    }

    try {
      view = HeadlessInAppWebView(
        keepAlive: session,
        initialUrlRequest:
            session == null ? URLRequest(url: WebUri(url)) : null,
        onWebViewCreated: (value) => controller = value,
        onLoadStop: (value, _) async {
          controller = value;
        },
        onReceivedError: (_, request, error) {
          if (request.isForMainFrame == true && !result.isCompleted) {
            result.complete([]);
          }
        },
      );
      if (cancelled != null) {
        cancelled.then((_) {
          if (!result.isCompleted) result.complete([]);
        });
      }
      if (result.isCompleted) return [];
      await view.run();
      return await waitForMirrorLinks(
        read: inspect,
        cancelled: result.future,
        onWaiting: onWaiting,
      );
    } catch (_) {
      return [];
    } finally {
      if (!result.isCompleted) result.complete([]);
      await view?.dispose();
      if (session != null) {
        await InAppWebViewController.disposeKeepAlive(session);
      }
    }
  }
}

/// Polls the live page, keeping empty queue results pending until ready.
Future<List<String>> waitForMirrorLinks({
  required Future<MirrorPageState> Function() read,
  Future<dynamic>? cancelled,
  void Function(int)? onWaiting,
  Duration interval = const Duration(seconds: 3),
  Duration timeout = const Duration(seconds: 120),
}) async {
  final result = Completer<List<String>>();
  var reading = false;
  int? lastSeconds;
  void finish(List<String> links) {
    if (!result.isCompleted) result.complete(links);
  }

  Future<void> poll() async {
    if (reading || result.isCompleted) return;
    reading = true;
    try {
      final state = await read();
      if (result.isCompleted) return;
      if (state.links.isNotEmpty) {
        finish(state.links);
      } else if (state.challenge) {
        finish([]);
      } else if (state.seconds != null && state.seconds != lastSeconds) {
        lastSeconds = state.seconds;
        onWaiting?.call(state.seconds!);
      }
    } catch (_) {
      // Navigation can temporarily invalidate JavaScript; retry next tick.
    } finally {
      reading = false;
    }
  }

  cancelled?.then((_) => finish([]));
  final timer = Timer.periodic(interval, (_) => unawaited(poll()));
  final deadline = Timer(timeout, () => finish([]));
  try {
    unawaited(poll());
    return await result.future;
  } finally {
    timer.cancel();
    deadline.cancel();
  }
}
