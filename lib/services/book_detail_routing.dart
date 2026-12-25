// Which provider serves a book-detail page.

// Project imports:
import 'package:openlib/services/instance_manager.dart';

/// The provider that can serve a book-detail URL.
enum BookDetailRoute {
  libgen,
  zlibrary,
  haodoo,
  kgbook,
  welib,
  ixdzs8,
  yabook,
  copymanga,
  novelia,
  wenku8,
  sfacg,
  webNovel,
}

/// True when [url] points to a WeLib host (`welib.gl`, `welib.org`, etc.).
bool isWelibUrl(String? url) {
  if (url == null || url.isEmpty) return false;
  final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
  return host.contains('welib');
}

/// True when [url] points to Yabook (`yabook.blog` / `yabook.org`).
bool isYabookUrl(String? url) {
  if (url == null || url.isEmpty) return false;
  final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
  return host == 'yabook.blog' ||
      host.endsWith('.yabook.blog') ||
      host == 'yabook.org' ||
      host.endsWith('.yabook.org');
}

/// Book-detail services in matching order. A host belongs to exactly one
/// of them, so the first match wins.
const _routes = [
  (MirrorService.libgen, BookDetailRoute.libgen),
  (MirrorService.zlibrary, BookDetailRoute.zlibrary),
  (MirrorService.welib, BookDetailRoute.welib),
];

/// Routes a book-detail [url] to the provider that can actually serve it.
///
/// Mirrors come from open-slum.org and change over time, so the primary
/// signal is the host as the catalogue knows it. The catalogue is cached and
/// persisted, so the lookup normally costs nothing, and a mirror SLUM reports
/// DOWN still routes correctly: this only asks *which* service owns the host,
/// the providers themselves decide whether a request is attempted.
///
/// When no listed mirror matches (cold catalogue, unknown or bare host)
/// the URL's shape decides: libgen's `ads.php?md5=`, Z-Library's
/// `/book/...`, WeLib's `welib.*`, Haodoo, KGbook, Ixdzs8, or Yabook;
/// unsupported hosts return null.
Future<BookDetailRoute?> routeBookDetail(String url,
    {InstanceManager? manager}) async {
  if (url.contains('ads.php?md5=')) return BookDetailRoute.libgen;

  final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
  if (host.contains('mangacopy.com') ||
      host.contains('copy202601.com') ||
      host.contains('2026copy.com') ||
      host.contains('copy4000.com') ||
      host.contains('copy5000.com')) {
    return BookDetailRoute.copymanga;
  }
  if (host.contains('novelia.cc')) {
    return BookDetailRoute.novelia;
  }
  if (host.contains('wenku8.ywy.moe')) {
    return BookDetailRoute.wenku8;
  }
  if (host.contains('sfacg.com')) {
    return BookDetailRoute.sfacg;
  }
  if (host.contains('xbiquge.info') ||
      host.contains('d8zw.com') ||
      host.contains('fsshu.com') ||
      host.contains('quanben.io') ||
      host.contains('dingdian888.com') ||
      host.contains('sudugu.cc') ||
      host.contains('shuhaige.net') ||
      host.contains('linovelib.com')) {
    return BookDetailRoute.webNovel;
  }
  if (host == 'haodoo.net' || host.endsWith('.haodoo.net')) {
    return BookDetailRoute.haodoo;
  }
  if (host == 'kgbook.com' || host.endsWith('.kgbook.com')) {
    return BookDetailRoute.kgbook;
  }
  if (host == 'ixdzs8.com' || host.endsWith('.ixdzs8.com')) {
    return BookDetailRoute.ixdzs8;
  }
  if (isYabookUrl(url)) {
    return BookDetailRoute.yabook;
  }
  if (host.contains('welib')) {
    return BookDetailRoute.welib;
  }
  // Check custom direct-site domain overrides registered in InstanceManager.
  if (host.isNotEmpty) {
    final im = manager ?? InstanceManager();
    for (final key in const [
      'copymanga',
      'novelia',
      'wenku8',
      'sfacg',
      'xbiqugeInfo',
      'quanben',
      'dingdian888',
      'sudugu',
      'shuhaige',
      'linovelib',
    ]) {
      if (im.effectiveDirectSiteHost(key).toLowerCase() == host) {
        if (key == 'copymanga') return BookDetailRoute.copymanga;
        if (key == 'novelia') return BookDetailRoute.novelia;
        if (key == 'wenku8') return BookDetailRoute.wenku8;
        if (key == 'sfacg') return BookDetailRoute.sfacg;
        return BookDetailRoute.webNovel;
      }
    }
  }
  if (host.isNotEmpty) {
    try {
      final catalogueManager = manager ?? InstanceManager();
      for (final (service, route) in _routes) {
        final views = await catalogueManager.instances(service);
        if (views.any((view) => view.site.host == host)) return route;
      }
    } catch (_) {
      // Catalogue unavailable - the shape fallback below answers.
    }
  }

  final path = Uri.tryParse(url)?.path ?? url;
  if (RegExp(r'^/book/').hasMatch(path)) return BookDetailRoute.zlibrary;
  return null;
}
