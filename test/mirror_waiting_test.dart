import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:openlib/core/annas_archive.dart';
import 'package:openlib/services/mirror_fetcher.dart';

void main() {
  test('queue snapshot distinguishes pending, challenge and safe links', () {
    final pending =
        MirrorPageState.decode({'text': 'Wait 60 seconds', 'links': []});
    expect(pending.seconds, 60);
    expect(pending.links, isEmpty);
    expect(pending.challenge, isFalse);
    expect(
        MirrorPageState.decode({
          'links': ['javascript:alert(1)', 'https://cdn.example/book.epub']
        }).links,
        ['https://cdn.example/book.epub']);
    expect(MirrorPageState.decode({'challenge': true}).challenge, isTrue);
  });

  testWidgets('empty initial queue survives 60 seconds then yields file',
      (tester) async {
    var seconds = 60;
    final updates = <int>[];
    List<String>? result;
    unawaited(waitForMirrorLinks(
            read: () async => seconds > 0
                ? MirrorPageState([], seconds, false)
                : const MirrorPageState(
                    ['https://cdn.example/book.epub'], null, false),
            onWaiting: updates.add)
        .then((value) => result = value));
    await tester.pump();
    expect(result, isNull);
    for (var i = 0; i < 20; i++) {
      seconds -= 3;
      await tester.pump(const Duration(seconds: 3));
    }
    expect(updates.first, 60);
    expect(result, ['https://cdn.example/book.epub']);
  });

  testWidgets(
      'cancellation stops polling immediately without waiting for next tick',
      (tester) async {
    final cancel = Completer<void>();
    var reads = 0;
    List<String>? result;
    unawaited(waitForMirrorLinks(
            read: () async {
              reads++;
              return const MirrorPageState([], 60, false);
            },
            cancelled: cancel.future)
        .then((value) => result = value));
    await tester.pump();
    cancel.complete();
    await tester.pump();
    expect(result, isEmpty);
    await tester.pump(const Duration(seconds: 9));
    expect(reads, 1);
  });

  testWidgets('interactive challenge returns for explicit verification',
      (tester) async {
    final result = await waitForMirrorLinks(
        read: () async => const MirrorPageState([], null, true));
    expect(result, isEmpty);
  });

  testWidgets('queue times out without leaving a periodic timer',
      (tester) async {
    List<String>? result;
    unawaited(waitForMirrorLinks(
            read: () async => const MirrorPageState([], null, false),
            timeout: const Duration(seconds: 6))
        .then((value) => result = value));
    await tester.pump();
    await tester.pump(const Duration(seconds: 6));
    expect(result, isEmpty);
  });

  test('Anna finds sibling and lazy relative cover images', () {
    final books = ArchiveParsing.parseSearchResults('''
      <div class="flex pt-3 pb-3 border-b">
        <div><img src="data:image/gif;base64,a" data-src="/covers/book.jpg"></div>
        <a href="/md5/123">书名</a>
      </div>''', baseUrl: 'https://annas.example');
    expect(books.single.thumbnail, 'https://annas.example/covers/book.jpg');
  });
}
