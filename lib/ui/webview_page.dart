// Dart imports:
import 'dart:async';
import 'dart:io' as io;

// Flutter imports:
import 'package:flutter/material.dart';
import 'package:openlib/l10n/app_localizations.dart';

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

// Project imports:
import 'package:openlib/services/logger.dart';
import 'package:openlib/services/ddos_protection_handler.dart';

class Webview extends ConsumerStatefulWidget {
  const Webview({
    super.key,
    required this.url,
    this.showOverlay = true,
    this.keepAlive,
    this.onBackgroundWaiting,
  });

  final String url;
  final InAppWebViewKeepAlive? keepAlive;
  final VoidCallback? onBackgroundWaiting;
  // When false, shows the full page for manual verification with CAPTCHA
  final bool showOverlay;

  @override
  // ignore: library_private_types_in_public_api
  _WebviewState createState() => _WebviewState();
}

class _WebviewState extends ConsumerState<Webview> {
  final GlobalKey webViewKey = GlobalKey();
  final AppLogger _logger = AppLogger();

  InAppWebViewController? webViewController;
  bool _linksFound = false;
  bool _queueReady = false;
  final List<String> _capturedDownloadLinks = [];
  Timer? _overlayTimeout;

  /// How long the blocking overlay waits for a page that carries a
  /// download link before it gives up. Without it a page that never
  /// finishes loading (or a direct file link the WebView cannot render)
  /// left "Preparing download..." on screen forever (issue #117).
  static const Duration _overlayTimeoutDuration = Duration(seconds: 60);

  @override
  void initState() {
    super.initState();
    if (widget.showOverlay) {
      // The overlay hides the page, so the user cannot act on whatever
      // the WebView is showing. Never leave it up indefinitely.
      _overlayTimeout = Timer(_overlayTimeoutDuration, _giveUpOnLinks);
    }
  }

  void _giveUpOnLinks() {
    if (_linksFound || !mounted) return;
    _linksFound = true;
    _logger.warning('No download links found before the timeout',
        tag: 'WebView', metadata: {'url': widget.url});
    Navigator.pop(context, const <String>[]);
  }

  void _returnLinksAndClose() async {
    if (_capturedDownloadLinks.isNotEmpty && !_linksFound && mounted) {
      _linksFound = true;
      _overlayTimeout?.cancel();
      _logger.info("Returning download links",
          tag: "WebView", metadata: {"count": _capturedDownloadLinks.length});

      final links = List<String>.from(_capturedDownloadLinks);
      if (mounted) {
        Navigator.pop(context, links);
      }
    }
  }

  @override
  void dispose() {
    _overlayTimeout?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Mobile (Android): Use InAppWebView
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: true,
        title: Text(AppLocalizations.of(context).verifyingAccess),
        actions: [
          if (_queueReady && widget.onBackgroundWaiting != null)
            TextButton(
                onPressed: () {
                  widget.onBackgroundWaiting!();
                  Navigator.pop(context, const <String>[]);
                },
                child: Text(
                    AppLocalizations.of(context).downloadWaitInBackground)),
        ],
      ),
      body: SafeArea(
        child: Stack(
          children: [
            InAppWebView(
              key: webViewKey,
              keepAlive: widget.keepAlive,
              initialUrlRequest: URLRequest(url: WebUri(widget.url)),
              onWebViewCreated: (controller) {
                webViewController = controller;
              },
              onLoadStart: (controller, url) {},
              // A direct file link (see isDirectFileUrl) never reaches
              // onLoadStop: Android hands the attachment to the download
              // listener instead. Treat it as the link we came for.
              onDownloadStartRequest: (controller, request) {
                final url = request.url.toString();
                if (!url.startsWith('http')) return;
                _logger.info('WebView started a file download',
                    tag: 'WebView',
                    metadata: {
                      'url': url,
                      'mimeType': request.mimeType,
                      'contentDisposition': request.contentDisposition,
                    });
                if (!_capturedDownloadLinks.contains(url)) {
                  _capturedDownloadLinks.add(url);
                }
                _returnLinksAndClose();
              },
              onLoadStop: (controller, url) async {
                // Extract and store cookies after page load
                try {
                  final cookieManager = CookieManager.instance();
                  final cookies =
                      await cookieManager.getCookies(url: WebUri.uri(url!));
                  if (cookies.isNotEmpty) {
                    final ddosCookies = cookies
                        .map((c) => io.Cookie(c.name, c.value.toString()))
                        .toList();
                    final domain = url.host;
                    await DDoSProtectionHandler()
                        .storeCookies(domain, ddosCookies);
                    _logger.info('Cookies saved from WebView',
                        tag: 'WebView',
                        metadata: {
                          'domain': domain,
                          'count': ddosCookies.length
                        });
                  }
                } catch (e) {
                  _logger.debug('Failed to extract cookies from WebView',
                      tag: 'WebView', metadata: {'error': e.toString()});
                }

                // The overlay timeout or a download-start callback may
                // have returned while the cookies were being read.
                if (!mounted || _linksFound) return;

                final text = await controller.evaluateJavascript(
                    source: "document.body?.innerText || ''");
                if (mounted &&
                    url.toString().contains('/slow_download/') &&
                    RegExp(r'\d+\s*(seconds?|秒)', caseSensitive: false)
                        .hasMatch('$text')) {
                  setState(() => _queueReady = true);
                }
                List<String> bookDownloadLinks = [];
                if (url.toString().contains("slow_download")) {
                  String query =
                      """var paragraphTag=document.querySelector('p[class="mb-4 text-xl font-bold"]');var anchorTagHref=paragraphTag?.querySelector('a')?.href;var url=()=>{return anchorTagHref};url();""";
                  String? mirrorLink = await webViewController
                      ?.evaluateJavascript(source: query);
                  if (mirrorLink != null) {
                    bookDownloadLinks.add(mirrorLink);
                  }
                } else {
                  String query =
                      """var ipfsLinkTags=document.querySelectorAll('ul>li>a');var ipfsLinks=[];var getIpfsLinks=()=>{ipfsLinkTags.forEach(e=>{ipfsLinks.push(e.href)});return ipfsLinks};getIpfsLinks();""";
                  List<dynamic> mirrorLinks = await webViewController
                      ?.evaluateJavascript(source: query);
                  bookDownloadLinks = mirrorLinks.cast<String>();
                }

                if (bookDownloadLinks.isNotEmpty) {
                  for (final link in bookDownloadLinks) {
                    if (link.startsWith('http') &&
                        !_capturedDownloadLinks.contains(link)) {
                      _capturedDownloadLinks.add(link);
                    }
                  }
                  // Keep the short settle delay, but let
                  // _returnLinksAndClose decide: the overlay timeout or a
                  // download-start callback may already have returned, and
                  // a second pop would close the book page underneath.
                  Future.delayed(
                      const Duration(milliseconds: 70), _returnLinksAndClose);
                }
              },
            ),
            // Loading overlay to hide countdown - only shown when showOverlay is true
            if (widget.showOverlay)
              Positioned.fill(
                child: Container(
                  color: Theme.of(context)
                      .colorScheme
                      .surface
                      .withValues(alpha: 0.9),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 40,
                          height: 40,
                          child: CircularProgressIndicator(
                            color: Theme.of(context).colorScheme.secondary,
                            strokeWidth: 3,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'Preparing download...',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.tertiary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 40),
                          child: Text(
                            'Please wait while we verify access and fetch download links',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: Theme.of(context)
                                  .colorScheme
                                  .tertiary
                                  .withValues(alpha: 0.67),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
