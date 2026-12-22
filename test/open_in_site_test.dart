// Where the book page's "open in site" button points.

// Flutter imports:
import 'package:flutter_test/flutter_test.dart';

// Project imports:
import 'package:openlib/ui/components/book_info_widget.dart'
    show openInSiteUrl;

void main() {
  const md5 = '00f8a97a0e03ac203235b306e249aa76';

  group('openInSiteUrl', () {
    test('returns trimmed Z-Library book URL directly', () {
      expect(
        openInSiteUrl(link: '  https://z-lib.gd/book/PqXveNwx3n/flutter.html  '),
        'https://z-lib.gd/book/PqXveNwx3n/flutter.html',
      );
    });

    test('returns LibGen book page directly', () {
      expect(
        openInSiteUrl(link: 'https://libgen.la/ads.php?md5=$md5'),
        'https://libgen.la/ads.php?md5=$md5',
      );
    });

    test('empty or whitespace link disables the button', () {
      expect(openInSiteUrl(link: ''), isNull);
      expect(openInSiteUrl(link: '   '), isNull);
    });
  });
}
