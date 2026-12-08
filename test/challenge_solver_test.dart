// Unit tests for the challenge HTML cache and the challenge-page and
// loadStop-race heuristics of the webview solver. No real webview is
// opened: guiEnabled stays off and the visible fallback is a fake.

// Flutter imports:
import 'package:flutter_test/flutter_test.dart';

// Project imports:
import 'package:openlib/services/challenge_html_cache.dart';
import 'package:openlib/services/webview_challenge_solver.dart';

/// A page long enough for the solver to accept it.
final _usableHtml = '<html>${'results ' * 200}</html>';

void main() {
  group('ChallengeHtmlCache', () {
    setUp(() {
      ChallengeHtmlCache.clear();
    });

    test('stores and retrieves HTML by URL', () {
      ChallengeHtmlCache.store(
          'https://annas-archive.pk/search?q=test', '<html>results</html>');

      expect(ChallengeHtmlCache.get('https://annas-archive.pk/search?q=test'),
          equals('<html>results</html>'));
      expect(ChallengeHtmlCache.has('https://annas-archive.pk/search?q=test'),
          isTrue);
    });

    test('returns null for uncached URLs', () {
      ChallengeHtmlCache.store('https://annas-archive.pk/search?q=a', 'x');

      expect(ChallengeHtmlCache.get('https://annas-archive.pk/search?q=b'),
          isNull);
      expect(ChallengeHtmlCache.has('https://annas-archive.pk/search?q=b'),
          isFalse);
    });

    test('rejects empty keys and values', () {
      ChallengeHtmlCache.store('', '<html></html>');
      ChallengeHtmlCache.store('https://a', '');

      expect(ChallengeHtmlCache.get(''), isNull);
      expect(ChallengeHtmlCache.get('https://a'), isNull);
    });

    test('overwrites previous entries for the same URL', () {
      ChallengeHtmlCache.store('https://a', 'first');
      ChallengeHtmlCache.store('https://a', 'second');

      expect(ChallengeHtmlCache.get('https://a'), equals('second'));
    });

    test('clear removes all entries', () {
      ChallengeHtmlCache.store('https://a', 'x');
      ChallengeHtmlCache.clear();

      expect(ChallengeHtmlCache.has('https://a'), isFalse);
    });
  });

  group('WebviewChallengeSolver.isChallengePage', () {
    test('detects DDoS-Guard challenge by title', () {
      expect(
          WebviewChallengeSolver.isChallengePage(
              title: 'DDoS-Guard', bodySnippet: ''),
          isTrue);
    });

    test('detects DDoS-Guard challenge by body markers', () {
      expect(
          WebviewChallengeSolver.isChallengePage(
              title: '',
              bodySnippet: '<script src="https://check.ddos-guard.net/x">'),
          isTrue);
    });

    test('detects Cloudflare challenge', () {
      expect(
          WebviewChallengeSolver.isChallengePage(
              title: 'Just a moment...', bodySnippet: 'cf-turnstile'),
          isTrue);
    });

    test('does not flag real search results', () {
      expect(
          WebviewChallengeSolver.isChallengePage(
              title: 'harry potter - Search - Anna’s Archive',
              bodySnippet: '<div class="js-aarecord-list-outer">books</div>'),
          isFalse);
    });

    test('does not flag a book detail page', () {
      expect(
          WebviewChallengeSolver.isChallengePage(
              title: 'Villa Coco: A Novel - Anna’s Archive',
              bodySnippet: '<div class="main-inner">book details</div>'),
          isFalse);
    });
  });

  // Regression from an Android field log: the challenge had been
  // cleared (title = real page) but the page was not done loading, so
  // onLoadStop completed the solve with null and killed the poll loop.
  // A loadStop may only complete with real captured HTML in hand.
  group('loadStop race regression', () {
    test('real title but empty HTML must not complete', () {
      expect(
          WebviewChallengeSolver.shouldCompleteFromLoadStop(
              'harry potter - Search - Anna’s Archive', null),
          isFalse);
      expect(
          WebviewChallengeSolver.shouldCompleteFromLoadStop(
              'harry potter - Search - Anna’s Archive', ''),
          isFalse);
    });

    test('challenge title with HTML must not complete', () {
      expect(
          WebviewChallengeSolver.shouldCompleteFromLoadStop(
              'DDoS-Guard', '<html>challenge page</html>'),
          isFalse);
    });

    test('real title with captured HTML completes', () {
      expect(
          WebviewChallengeSolver.shouldCompleteFromLoadStop(
              'harry potter - Search - Anna’s Archive', _usableHtml),
          isTrue);
    });

    test('a redirect stub is not a solved page', () {
      expect(
          WebviewChallengeSolver.shouldCompleteFromLoadStop(
              'Redirecting...', '<html><body>Redirecting</body></html>'),
          isFalse);
    });
  });

  group('WebviewChallengeSolver.isUsableHtml', () {
    test('requires the length the callers parse', () {
      expect(WebviewChallengeSolver.isUsableHtml(null), isFalse);
      expect(WebviewChallengeSolver.isUsableHtml(''), isFalse);
      expect(WebviewChallengeSolver.isUsableHtml('<html>short</html>'),
          isFalse);
      expect(WebviewChallengeSolver.isUsableHtml(_usableHtml), isTrue);
    });
  });

  group('WebviewChallengeSolver.looksLikeLoadError', () {
    test('recognizes a DNS error page', () {
      expect(
          WebviewChallengeSolver.looksLikeLoadError(
              "This site can't be reached", 'ERR_NAME_NOT_RESOLVED'),
          isTrue);
      expect(
          WebviewChallengeSolver.looksLikeLoadError(
              '', 'dns_probe_finished_nxdomain'),
          isTrue);
    });

    test('does not flag a challenge or a real page', () {
      expect(
          WebviewChallengeSolver.looksLikeLoadError(
              'DDoS-Guard', 'Checking your browser'),
          isFalse);
      expect(
          WebviewChallengeSolver.looksLikeLoadError(
              'harry potter - Search - Anna’s Archive', 'results'),
          isFalse);
    });
  });

  group('WebviewChallengeSolver.hasInteractiveChallengeMarkers', () {
    test('a silent DDoS-Guard check has nothing to click', () {
      expect(
          WebviewChallengeSolver.hasInteractiveChallengeMarkers(
              '<div class="ddg-l10n-title">Checking your browser</div>'),
          isFalse);
    });

    test('a Turnstile iframe or checkbox is interactive', () {
      expect(
          WebviewChallengeSolver.hasInteractiveChallengeMarkers(
              '<iframe src="https://challenges.cloudflare.com/x"></iframe>'),
          isTrue);
      expect(
          WebviewChallengeSolver.hasInteractiveChallengeMarkers(
              '<input type="checkbox" id="challenge">'),
          isTrue);
    });
  });

  // A failed headless mobile solve must consult the registered
  // visible-solver hook and cache its result.
  group('visible solver fallback', () {
    test('used and cached when the headless solve returns nothing', () async {
      ChallengeHtmlCache.clear();
      var askedFor = '';
      WebviewChallengeSolver.guiEnabled = false; // no real webview
      WebviewChallengeSolver.overrideIsMobile = true;
      WebviewChallengeSolver.visibleSolverFallback = (url) async {
        askedFor = url;
        return _usableHtml;
      };
      addTearDown(() {
        WebviewChallengeSolver.guiEnabled = true;
        WebviewChallengeSolver.overrideIsMobile = null;
        WebviewChallengeSolver.visibleSolverFallback = null;
      });

      const url = 'https://annas-archive.gl/search?q=race';
      final html = await WebviewChallengeSolver.fetchHtmlAfterChallenge(url);

      expect(askedFor, url);
      expect(html, _usableHtml);
      expect(ChallengeHtmlCache.get(url), _usableHtml);
    });

    test('returns null without caching when the user backs out', () async {
      WebviewChallengeSolver.guiEnabled = false;
      WebviewChallengeSolver.overrideIsMobile = true;
      WebviewChallengeSolver.visibleSolverFallback = (url) async => null;
      addTearDown(() {
        WebviewChallengeSolver.guiEnabled = true;
        WebviewChallengeSolver.overrideIsMobile = null;
        WebviewChallengeSolver.visibleSolverFallback = null;
      });

      final result = await WebviewChallengeSolver.fetchHtmlAfterChallenge(
          'https://annas-archive.pk/backout');

      expect(result, isNull);
      expect(
          ChallengeHtmlCache.get('https://annas-archive.pk/backout'), isNull);
    });

    test('a short visible-fallback page is not cached or returned', () async {
      ChallengeHtmlCache.clear();
      WebviewChallengeSolver.guiEnabled = false;
      WebviewChallengeSolver.overrideIsMobile = true;
      WebviewChallengeSolver.visibleSolverFallback =
          (url) async => '<html>short</html>';
      addTearDown(() {
        WebviewChallengeSolver.guiEnabled = true;
        WebviewChallengeSolver.overrideIsMobile = null;
        WebviewChallengeSolver.visibleSolverFallback = null;
      });

      const url = 'https://annas-archive.pk/short';
      final result = await WebviewChallengeSolver.fetchHtmlAfterChallenge(url);

      expect(result, isNull);
      expect(ChallengeHtmlCache.get(url), isNull,
          reason: 'a page the callers discard must not be cached as solved');
    });

    // The settings toggle: background verification off means no headless
    // attempt at all - the visible window runs straight away.
    test('headless disabled skips the headless attempt and goes visible',
        () async {
      var fallbackCalls = 0;
      WebviewChallengeSolver.guiEnabled = false;
      WebviewChallengeSolver.headlessEnabled = false;
      WebviewChallengeSolver.overrideIsMobile = true;
      WebviewChallengeSolver.visibleSolverFallback = (url) async {
        fallbackCalls++;
        return _usableHtml;
      };
      addTearDown(() {
        WebviewChallengeSolver.guiEnabled = true;
        WebviewChallengeSolver.headlessEnabled = true;
        WebviewChallengeSolver.overrideIsMobile = null;
        WebviewChallengeSolver.visibleSolverFallback = null;
      });

      final result = await WebviewChallengeSolver.fetchHtmlAfterChallenge(
          'https://annas-archive.pk/toggle');

      expect(fallbackCalls, 1);
      expect(result, _usableHtml);
    });
  });
}
