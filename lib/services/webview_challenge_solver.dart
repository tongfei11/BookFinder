// Cross-platform DDoS-challenge solver.
//
// Anna's Archive is protected by DDoS-Guard. Its clearance cookies are HttpOnly
// AND bound to the browser context, so extracting them and replaying through Dio
// never works (that was the alpha's approach and it loops 403 forever). Instead
// we let a real browser engine pass the challenge and capture the fully rendered
// page HTML:
//
//   - Android/iOS: HeadlessInAppWebView runs invisible and automatic. If a real
//     human CAPTCHA appears, callers fall back to the visible solver page.
//   - Linux/Windows/macOS: desktop_webview_window opens a visible window (the
//     challenge usually auto-passes within seconds).
//
// Captured HTML is stored in ChallengeHtmlCache keyed by the request URL, so a
// retry ("Try Again") or another mirror attempt can parse it directly.

// Dart imports:
import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

// Package imports:
import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

// Project imports:
import 'package:openlib/services/challenge_html_cache.dart';
import 'package:openlib/services/logger.dart';
import 'package:openlib/services/platform_utils.dart';

class WebviewChallengeSolver {
  WebviewChallengeSolver._();

  static final AppLogger _logger = AppLogger();
  static Future<void> _solveQueue = Future<void>.value();

  /// Android/iOS and macOS use flutter_inappwebview (and tests may override
  /// [_isMobile]).
  static bool get isSupported => _isMobile;

  /// Escape hatch for tests and headless environments: when false, no real
  /// webview is opened (headless or desktop window) and the solve returns
  /// null — but a registered [visibleSolverFallback] is still consulted,
  /// so tests can exercise the fallback without any webview.
  static bool guiEnabled = true;

  /// When false (user turned "verify in background" off in settings), the
  /// headless attempt is skipped on mobile and the visible window runs
  /// straight away - some devices never finish an invisible webview.
  static bool headlessEnabled = true;

  /// UI hook: when a headless mobile solve fails, this is called so the app
  /// shell to push the visible solver page over the current screen. It
  /// returns the captured HTML (which we then cache) or null when the user
  /// backs out without solving. A callback keeps this service free of UI
  /// imports. Registered by the app shell at startup.
  static Future<String?> Function(String url)? visibleSolverFallback;

  /// Test seam for the mobile/desktop branch: when set, overrides the real
  /// platform check. Production never sets it.
  @visibleForTesting
  static bool? overrideIsMobile;

  static bool get _isMobile =>
      overrideIsMobile ??
      (PlatformUtils.isMobile ||
          ((PlatformUtils.isMacOS || PlatformUtils.isWindows) &&
              !Platform.environment.containsKey('FLUTTER_TEST')));

  /// Callers discard captured pages shorter than this. The solver must not
  /// report success for a redirect stub they would throw away - that used
  /// to log "Challenge solved" and then "no usable HTML" (issue #118).
  static const int minUsableHtmlLength = 1000;

  static bool isUsableHtml(String? html) =>
      html != null && html.length >= minUsableHtmlLength;

  /// Returns true when the given page looks like an unfinished DDoS protection
  /// challenge (DDoS-Guard or Cloudflare) instead of real content.
  static bool isChallengePage({
    required String title,
    required String bodySnippet,
  }) {
    final t = title.toLowerCase();
    final b = bodySnippet.toLowerCase();
    const titleMarkers = [
      'ddos-guard',
      'just a moment',
      'attention required',
      'checking your browser',
      'access denied | diamwall',
      'verify you are human',
    ];
    const bodyMarkers = [
      'ddos-guard/js-challenge',
      'check.ddos-guard.net',
      'ddg-l10n-title',
      'cf-turnstile',
      'challenge-platform',
      'cf-browser-verification',
      'unusual traffic from your computer network',
      '/verify_captcha',
      'verify you are human',
    ];
    return titleMarkers.any(t.contains) || bodyMarkers.any(b.contains);
  }

  /// True when the page is the browser's own error page (DNS failure,
  /// refused connection, offline) rather than a challenge or real content.
  /// WebView2 and WebKit use different wording; match the stable markers.
  static bool looksLikeLoadError(String title, String bodySnippet) {
    final text = '${title.toLowerCase()} ${bodySnippet.toLowerCase()}';
    const markers = [
      'err_name_not_resolved',
      'err_connection',
      'err_internet_disconnected',
      'err_address_unreachable',
      'dns_probe_finished',
      "this site can't be reached",
      "can't reach this page",
      'server not found',
    ];
    return markers.any(text.contains);
  }

  /// Solves the challenge for [url] and returns the fully rendered page HTML,
  /// or null if the challenge could not be cleared within [timeout].
  ///
  /// Desktop opens a visible window (default 3 min — the user may need to
  /// click a checkbox); mobile runs a headless webview (default 60 s,
  /// fully automatic). The result is also stored in ChallengeHtmlCache.
  ///
  /// On mobile, a headless failure falls back to [visibleSolverFallback]
  /// when it is registered (headless misses human CAPTCHAs and races like
  /// the loadStop/readyState one); the desktop window is already visible,
  /// so no fallback is needed there.
  static Future<String?> fetchHtmlAfterChallenge(
    String url, {
    Duration? timeout,
    bool allowVisibleFallback = true,
  }) async {
    if (!isSupported) return null;

    final previous = _solveQueue;
    final turnDone = Completer<void>();
    _solveQueue = turnDone.future;

    try {
      await previous;
      return await _fetchHtmlAfterChallengeInternal(
        url,
        timeout: timeout,
        allowVisibleFallback: allowVisibleFallback,
      );
    } finally {
      if (!turnDone.isCompleted) turnDone.complete();
    }
  }

  static Future<String?> _fetchHtmlAfterChallengeInternal(
    String url, {
    Duration? timeout,
    bool allowVisibleFallback = true,
  }) async {
    final cached = ChallengeHtmlCache.get(url);
    if (isUsableHtml(cached)) {
      return cached;
    }

    final effectiveTimeout = timeout ??
        (_isMobile ? const Duration(seconds: 12) : const Duration(seconds: 60));

    final tryHeadless = guiEnabled && headlessEnabled && _isMobile;
    var html =
        tryHeadless ? await _solveHeadless(url, effectiveTimeout) : null;

    if (html == null &&
        allowVisibleFallback &&
        _isMobile &&
        visibleSolverFallback != null) {
      _logger.info('Headless solve failed, using visible fallback',
          tag: 'ChallengeSolver', metadata: {'url': url});
      html = await visibleSolverFallback!(url);
    }

    // A short page (a redirect stub, a block notice) is not a solved
    // challenge. Never cache it: the callers would discard it anyway and
    // the cache would then hide the real attempt.
    if (!isUsableHtml(html)) {
      if (html != null) {
        _logger.warning(
            'Challenge solver returned a page below the usable threshold',
            tag: 'ChallengeSolver',
            metadata: {'length': html.length, 'url': url});
      }
      return null;
    }
    ChallengeHtmlCache.store(url, html!);
    return html;
  }

  // ------------------------------------------------------------------
  // MOBILE: HeadlessInAppWebView (invisible, automatic)
  // ------------------------------------------------------------------

  /// Decides whether an onLoadStop may complete the solve. Only a real page
  /// with captured HTML counts — a loadStop on a page that is still loading
  /// (null/empty HTML) must NOT complete, or the poll loop below would be
  /// dead and the solve would return null even though the challenge had
  /// already been cleared. See the Android log regression this guards.
  @visibleForTesting
  static bool shouldCompleteFromLoadStop(String title, String? capturedHtml) =>
      isUsableHtml(capturedHtml) &&
      !isChallengePage(title: title, bodySnippet: '');

  static Future<String?> _solveHeadless(String url, Duration timeout) async {
    HeadlessInAppWebView? headless;
    try {
      final completer = Completer<String?>();
      final controllerHolder = Completer<InAppWebViewController>();

      headless = HeadlessInAppWebView(
        initialUrlRequest: URLRequest(url: WebUri(url)),
        initialSettings: InAppWebViewSettings(
          javaScriptEnabled: true,
          supportZoom: false,
          incognito: false,
          clearCache: false,
        ),
        onLoadStop: (controller, loadedUrl) async {
          try {
            final title = (await controller.getTitle()) ?? '';
            final bodySnippet = (await _js(controller,
                    "document.body ? document.body.innerHTML.slice(0, 3000) : ''")) ??
                '';
            _logger.debug('Headless load stopped',
                tag: 'ChallengeSolver',
                metadata: {'title': title, 'url': loadedUrl.toString()});
            if (looksLikeLoadError(title, bodySnippet)) {
              if (!completer.isCompleted) completer.complete(null);
              return;
            }
            if (isChallengePage(title: title, bodySnippet: bodySnippet)) {
              if (hasInteractiveChallengeMarkers(bodySnippet)) {
                _logger.info(
                    'Interactive challenge detected in headless webview; stopping headless attempt',
                    tag: 'ChallengeSolver',
                    metadata: {'url': url});
                if (!completer.isCompleted) completer.complete(null);
              }
              return; // challenge page; wait for next load
            }
            // Not ready yet (readyState != complete)? Just wait — the poll
            // loop picks the page up. Never complete with null here: that
            // used to kill the solve right after the challenge was cleared.
            final html = await _captureHtml(controller);
            if (shouldCompleteFromLoadStop(title, html) &&
                !completer.isCompleted) {
              completer.complete(html);
            }
          } catch (e) {
            _logger.debug('Headless onLoadStop check failed',
                tag: 'ChallengeSolver', metadata: {'error': e.toString()});
          }
        },
        onWebViewCreated: (controller) {
          if (!controllerHolder.isCompleted) {
            controllerHolder.complete(controller);
          }
        },
      );

      unawaited(headless.run());
      final deadline = DateTime.now().add(timeout);
      InAppWebViewController? controller;
      while (DateTime.now().isBefore(deadline)) {
        if (completer.isCompleted) break;
        // Headless webviews can stop loading without an onLoadStop for the
        // final page; also poll the controller directly.
        try {
          controller ??= await _waitForController(controllerHolder);
          if (controller != null) {
            final title = (await controller.getTitle()) ?? '';
            final bodySnippet = (await _js(controller,
                    "document.body ? document.body.innerHTML.slice(0, 3000) : ''")) ??
                '';
            if (looksLikeLoadError(title, bodySnippet)) {
              if (!completer.isCompleted) completer.complete(null);
              break;
            }
            if (isChallengePage(title: title, bodySnippet: bodySnippet)) {
              if (hasInteractiveChallengeMarkers(bodySnippet)) {
                _logger.info(
                    'Interactive challenge detected in headless webview; stopping headless attempt',
                    tag: 'ChallengeSolver',
                    metadata: {'url': url});
                if (!completer.isCompleted) completer.complete(null);
                break;
              }
            } else if (title.isNotEmpty) {
              final html = await _captureHtml(controller);
              if (isUsableHtml(html) && !completer.isCompleted) {
                completer.complete(html);
              }
            }
          }
        } catch (_) {}
        await Future.delayed(const Duration(milliseconds: 1000));
      }

      // The only place the completer may complete with null: the deadline.
      if (!completer.isCompleted) completer.complete(null);
      return await completer.future;
    } catch (e, st) {
      _logger.error('Headless challenge solver failed',
          tag: 'ChallengeSolver', error: e, stackTrace: st);
      return null;
    } finally {
      try {
        await headless?.dispose();
      } catch (_) {}
    }
  }

  static const String _chromeMobileUserAgent =
      'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/126.0.6478.122 Mobile Safari/537.36';

  /// Fetches raw text (e.g. JSON API response) through the platform WebView
  /// engine (Chromium on Android, which supports ECH / HTTP3 and system proxy
  /// settings when dart:io direct sockets hit SNI resets).
  ///
  /// First tries direct navigation to [url]; if that fails (e.g. WAF/Cloudflare
  /// rejecting top-level JSON navigation or requiring same-origin fetch), falls
  /// back to loading the site origin and running `window.fetch(url)` inside the
  /// page context just like a regular browser.
  static Future<String?> fetchTextHeadless(
    String url, {
    Duration timeout = const Duration(seconds: 12),
  }) async {
    if (!isSupported || !guiEnabled) return null;
    final direct = await _fetchTextDirectHeadless(url, timeout: timeout);
    if (direct != null && direct.isNotEmpty) return direct;
    final uri = Uri.tryParse(url);
    if (uri != null && uri.path.isNotEmpty && uri.path != '/') {
      return _fetchTextViaOriginHeadless(url, timeout: timeout);
    }
    return null;
  }

  static Future<String?> _fetchTextDirectHeadless(
    String url, {
    required Duration timeout,
  }) async {
    HeadlessInAppWebView? headless;
    try {
      final completer = Completer<String?>();
      final controllerHolder = Completer<InAppWebViewController>();
      headless = HeadlessInAppWebView(
        initialUrlRequest: URLRequest(
          url: WebUri(url),
          headers: const {'Accept': 'application/json, text/plain, */*'},
        ),
        initialSettings: InAppWebViewSettings(
          javaScriptEnabled: true,
          userAgent: _chromeMobileUserAgent,
          supportZoom: false,
          incognito: false,
          clearCache: false,
        ),
        onWebViewCreated: (controller) {
          if (!controllerHolder.isCompleted) {
            controllerHolder.complete(controller);
          }
        },
        onLoadStop: (controller, _) async {
          try {
            final title = (await controller.getTitle()) ?? '';
            final text = (await _js(
                  controller,
                  "document.body ? (document.body.textContent || document.body.innerText || '') : ''",
                )) ??
                '';
            if (looksLikeLoadError(title, text)) {
              if (!completer.isCompleted) completer.complete(null);
              return;
            }
            if (isChallengePage(title: title, bodySnippet: text)) {
              return;
            }
            if (text.trim().isNotEmpty && !completer.isCompleted) {
              completer.complete(text.trim());
            }
          } catch (_) {}
        },
        onReceivedError: (_, request, __) {
          if (request.isForMainFrame == true && !completer.isCompleted) {
            completer.complete(null);
          }
        },
      );
      unawaited(headless.run());
      final deadline = DateTime.now().add(timeout);
      InAppWebViewController? controller;
      while (DateTime.now().isBefore(deadline) && !completer.isCompleted) {
        await Future.delayed(const Duration(milliseconds: 500));
        if (completer.isCompleted) break;
        try {
          controller ??= controllerHolder.isCompleted
              ? await controllerHolder.future
              : null;
          if (controller != null) {
            final title = (await controller.getTitle()) ?? '';
            final text = (await _js(
                  controller,
                  "document.body ? (document.body.textContent || document.body.innerText || '') : ''",
                )) ??
                '';
            if (looksLikeLoadError(title, text)) {
              if (!completer.isCompleted) completer.complete(null);
              break;
            }
            if (!isChallengePage(title: title, bodySnippet: text) &&
                text.trim().isNotEmpty &&
                !completer.isCompleted) {
              completer.complete(text.trim());
              break;
            }
          }
        } catch (_) {}
      }
      if (!completer.isCompleted) completer.complete(null);
      return await completer.future;
    } catch (e) {
      _logger.debug('Headless direct text fetch failed',
          tag: 'ChallengeSolver', metadata: {'url': url, 'error': '$e'});
      return null;
    } finally {
      try {
        await headless?.dispose();
      } catch (_) {}
    }
  }

  static Future<String?> _fetchTextViaOriginHeadless(
    String targetUrl, {
    required Duration timeout,
  }) async {
    final uri = Uri.tryParse(targetUrl);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return null;
    final originUrl = '${uri.scheme}://${uri.authority}/';
    HeadlessInAppWebView? headless;
    try {
      final completer = Completer<String?>();
      var fetchStarted = false;
      headless = HeadlessInAppWebView(
        initialUrlRequest: URLRequest(url: WebUri(originUrl)),
        initialSettings: InAppWebViewSettings(
          javaScriptEnabled: true,
          userAgent: _chromeMobileUserAgent,
          supportZoom: false,
          incognito: false,
          clearCache: false,
        ),
        onLoadStop: (controller, _) async {
          if (fetchStarted || completer.isCompleted) return;
          try {
            final title = (await controller.getTitle()) ?? '';
            final bodySnippet = (await _js(controller,
                    "document.body ? document.body.innerHTML.slice(0, 1500) : ''")) ??
                '';
            if (looksLikeLoadError(title, bodySnippet)) {
              if (!completer.isCompleted) completer.complete(null);
              return;
            }
            if (isChallengePage(title: title, bodySnippet: bodySnippet)) {
              return;
            }
            fetchStarted = true;
            final res = await controller.callAsyncJavaScript(
              functionBody: '''
                try {
                  const r = await fetch(targetUrl, {
                    credentials: 'include',
                    headers: { 'Accept': 'application/json, text/plain, */*' }
                  });
                  if (!r.ok) return null;
                  return await r.text();
                } catch (e) {
                  return null;
                }
              ''',
              arguments: {'targetUrl': targetUrl},
            );
            final value = res?.value?.toString().trim();
            if (!completer.isCompleted) {
              completer.complete(
                (value != null && value.isNotEmpty) ? value : null,
              );
            }
          } catch (_) {
            if (!completer.isCompleted) completer.complete(null);
          }
        },
        onReceivedError: (_, request, __) {
          if (request.isForMainFrame == true && !completer.isCompleted) {
            completer.complete(null);
          }
        },
      );
      unawaited(headless.run());
      return await completer.future.timeout(timeout, onTimeout: () => null);
    } catch (e) {
      _logger.debug('Headless origin fetch failed',
          tag: 'ChallengeSolver', metadata: {'url': targetUrl, 'error': '$e'});
      return null;
    } finally {
      try {
        await headless?.dispose();
      } catch (_) {}
    }
  }

  static Future<InAppWebViewController?> _waitForController(
      Completer<InAppWebViewController> completer) async {
    if (completer.isCompleted) return await completer.future;
    // Poll the completer without a typed onTimeout closure.
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (DateTime.now().isBefore(deadline)) {
      if (completer.isCompleted) return await completer.future;
      await Future.delayed(const Duration(milliseconds: 200));
    }
    return null;
  }

  /// True when a challenge page carries something a person can act on.
  /// DDoS-Guard's silent JS check has none; Cloudflare's Turnstile does.
  static bool hasInteractiveChallengeMarkers(String bodySnippet) {
    final b = bodySnippet.toLowerCase();
    return b.contains('<iframe') ||
        b.contains('cf-turnstile') ||
        b.contains('challenge-stage') ||
        b.contains('type="checkbox"') ||
        b.contains('<canvas') ||
        b.contains('<button');
  }

  // ------------------------------------------------------------------
  // SHARED HELPERS
  // ------------------------------------------------------------------

  /// Captures outerHTML once the document is complete and settled.
  static Future<String?> _captureHtml(dynamic controllerOrWebview) async {
    final ready = await _js(controllerOrWebview, "document.readyState") ?? '';
    if (ready != 'complete') return null;
    // Settle delay so late XHR content lands in the DOM.
    await Future.delayed(const Duration(milliseconds: 2000));
    final html =
        await _js(controllerOrWebview, "document.documentElement.outerHTML");
    return html;
  }

  /// Evaluates JS and decodes the result, handling JSON-encoded bridges.
  static Future<String?> _js(dynamic view, String script) async {
    try {
      final result = await view.evaluateJavaScript(script);
      if (result == null) return null;
      var s = result.toString();
      if (s == 'null') return null;
      // WebKit and inappwebview bridges may return strings JSON-encoded.
      if (s.length >= 2 && s.startsWith('"') && s.endsWith('"')) {
        try {
          final decoded = json.decode(s);
          if (decoded is String) return decoded;
        } catch (_) {}
        return s.substring(1, s.length - 1);
      }
      return s;
    } catch (_) {
      return null;
    }
  }
}
