// Full-screen fallback page shown when the automatic headless challenge
// solver could not clear DDoS-Guard on its own (e.g. a real human CAPTCHA).
// The page loads the blocked URL in a visible InAppWebView, waits until the
// challenge is gone and the page has fully rendered, stores the captured HTML
// in ChallengeHtmlCache (keyed by request URL) and pops itself. The caller then
// simply retries - the cached HTML is used instead of a doomed Dio request.

// Dart imports:
import 'dart:async';
import 'dart:io' as io;

// Flutter imports:
import 'package:flutter/material.dart';
import 'package:openlib/l10n/app_localizations.dart';

// Package imports:
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

// Project imports:
import 'package:openlib/services/challenge_html_cache.dart';
import 'package:openlib/services/ddos_protection_handler.dart';
import 'package:openlib/services/logger.dart';
import 'package:openlib/services/webview_challenge_solver.dart';

class ChallengeSolverPage extends StatefulWidget {
  const ChallengeSolverPage({super.key, required this.url});

  final String url;

  @override
  State<ChallengeSolverPage> createState() => _ChallengeSolverPageState();
}

class _ChallengeSolverPageState extends State<ChallengeSolverPage> {
  final AppLogger _logger = AppLogger();
  InAppWebViewController? _controller;
  Timer? _pollTimer;
  bool _done = false;
  bool _capturing = false;

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _persistCookies(InAppWebViewController controller) async {
    try {
      final currentUrl = await controller.getUrl() ?? WebUri(widget.url);
      final cookies =
          await CookieManager.instance().getCookies(url: currentUrl);
      if (cookies.isEmpty) return;
      final ddosCookies =
          cookies.map((c) => io.Cookie(c.name, c.value.toString())).toList();
      final fallbackUri = Uri.tryParse(widget.url);
      final domain = currentUrl.host.isNotEmpty
          ? currentUrl.host
          : (fallbackUri?.host ?? '');
      if (domain.isNotEmpty) {
        await DDoSProtectionHandler().storeCookies(domain, ddosCookies);
      }
      final initialHost = fallbackUri?.host ?? '';
      if (initialHost.isNotEmpty && initialHost != domain) {
        await DDoSProtectionHandler().storeCookies(initialHost, ddosCookies);
      }
    } catch (e) {
      _logger.debug('Failed to persist solver cookies',
          tag: 'ChallengeSolver', metadata: {'error': e.toString()});
    }
  }

  Future<void> _captureAndFinish({bool manual = false}) async {
    if (_done || _capturing || !mounted) return;
    final controller = _controller;
    if (controller == null) return;
    _capturing = true;
    try {
      final html = (await controller.evaluateJavascript(
                  source: "document.documentElement.outerHTML"))
              ?.toString() ??
          '';
      if (html.isEmpty) return;
      if (!manual && !WebviewChallengeSolver.isUsableHtml(html)) return;

      await _persistCookies(controller);
      _done = true;
      ChallengeHtmlCache.store(widget.url, html);
      _logger.info(
        manual
            ? 'Solver page manually completed by user'
            : 'Solver page captured HTML',
        tag: 'ChallengeSolver',
        metadata: {'url': widget.url, 'length': html.length},
      );
      _pollTimer?.cancel();
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      // webview might be mid-navigation; allow retry
    } finally {
      _capturing = false;
    }
  }

  void _startPolling() {
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
      if (_done || _capturing || !mounted) return;
      final controller = _controller;
      if (controller == null) return;

      try {
        final title = (await controller.getTitle()) ?? '';
        final bodySnippet = (await controller.evaluateJavascript(
                source:
                    "document.body ? document.body.innerHTML.slice(0, 3000) : ''"))
            ?.toString() ?? '';

        if (title.isEmpty && bodySnippet.isEmpty) return;
        if (WebviewChallengeSolver.looksLikeLoadError(title, bodySnippet)) {
          return;
        }

        if (WebviewChallengeSolver.isChallengePage(
            title: title, bodySnippet: bodySnippet)) {
          _logger.debug('Challenge still active (solver page)',
              tag: 'ChallengeSolver', metadata: {'title': title});
          return;
        }

        final ready =
            (await controller.evaluateJavascript(source: "document.readyState"))
                ?.toString() ?? '';
        if (ready != 'complete') return;

        // Settle so late XHR content lands in the DOM.
        await Future.delayed(const Duration(milliseconds: 2000));
        if (_done || _capturing || !mounted) return;

        await _captureAndFinish();
      } catch (_) {
        // webview might be mid-navigation; keep polling
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.verifyingAccess),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: l10n.retry,
            onPressed: () => _controller?.reload(),
          ),
          TextButton(
            onPressed: () => _captureAndFinish(manual: true),
            child: Text(l10n.done),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                border: Border(
                  bottom: BorderSide(color: theme.dividerColor),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.shield_outlined,
                    size: 18,
                    color: theme.colorScheme.onSurface,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.manualVerifyBanner,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: InAppWebView(
                initialUrlRequest: URLRequest(url: WebUri(widget.url)),
                initialSettings: InAppWebViewSettings(
                  javaScriptEnabled: true,
                  supportZoom: true,
                  incognito: false,
                ),
                onWebViewCreated: (controller) {
                  _controller = controller;
                  _startPolling();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
