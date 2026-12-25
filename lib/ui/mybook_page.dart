import 'dart:async';

// Flutter imports:
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Project imports:
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/library_book_details.dart';
import 'package:openlib/state/state.dart'
    show einkModeProvider, reduceAnimationsProvider;
import 'package:openlib/ui/book_info_page.dart';
import 'package:openlib/ui/components/book_info_widget.dart';
import 'package:openlib/ui/components/file_buttons_widget.dart';
import 'package:openlib/ui/components/snack_bar_widget.dart';

final libraryBookDetailsProvider = Provider((ref) => LibraryBookDetails());

class BookPage extends ConsumerStatefulWidget {
  const BookPage({super.key, required this.id});

  final String id;

  @override
  ConsumerState<BookPage> createState() => _BookPageState();
}

class _BookPageState extends ConsumerState<BookPage> {
  late final Future<MyBook?> bookInfo;
  MyBook? _refreshedBook;

  @override
  void initState() {
    super.initState();
    bookInfo = _loadBook();
  }

  Future<MyBook?> _loadBook() async {
    final details = ref.read(libraryBookDetailsProvider);
    final book = await details.load(widget.id);
    if (book != null && mounted) unawaited(_refreshDescription(details, book));
    return book;
  }

  Future<void> _refreshDescription(
      LibraryBookDetails details, MyBook book) async {
    final updated = await details.refreshDescription(book);
    if (updated != null && mounted) {
      setState(() {
        _refreshedBook = updated;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final einkMode = ref.watch(einkModeProvider);
    final reduceAnimations = ref.watch(reduceAnimationsProvider);

    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        actions: [
          FutureBuilder(
            future: bookInfo,
            builder: (BuildContext context, AsyncSnapshot<MyBook?> snapshot) {
              if (!snapshot.hasData) return const SizedBox.shrink();
              final siteUrl = openInSiteUrl(link: snapshot.data!.link);
              if (siteUrl == null) return const SizedBox.shrink();
              final l10n = AppLocalizations.of(context);
              return TextButton.icon(
                key: const Key('copy-book-link-button'),
                icon: Icon(
                  Icons.link_rounded,
                  size: 18,
                  color: einkMode ? Colors.black : scheme.primary,
                ),
                label: Text(l10n.copyLink),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: siteUrl));
                  if (context.mounted) {
                    showSnackBar(
                      context: context,
                      message: l10n.copiedBookLink,
                    );
                  }
                },
              );
            },
          ),
        ],
      ),
      body: FutureBuilder(
        future: bookInfo,
        builder: (BuildContext context, AsyncSnapshot<MyBook?> snapshot) {
          if (snapshot.hasData) {
            final book = _refreshedBook ?? snapshot.data!;
            final isChapterBook = (book.info ?? '').contains('已下载至：') ||
                (book.info ?? '').contains('分章') ||
                book.id.startsWith('copymanga:') ||
                book.id.startsWith('sfacg:') ||
                book.id.startsWith('novelia:') ||
                book.id.startsWith('webnovel:');
            return BookInfoWidget(
              data: book,
              child: SelectionContainer.disabled(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FileOpenAndDeleteButtons(
                      id: book.id,
                      format: book.format ?? '',
                      fileName: book.fileName,
                      onDelete: () {
                        Navigator.of(context).pop();
                      },
                    ),
                    if (isChapterBook && book.link.startsWith('http')) ...[
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        key: const Key('mybook-check-update-button'),
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => BookInfoPage(url: book.link),
                            ),
                          );
                        },
                        icon: const Icon(Icons.update_rounded, size: 18),
                        label: const Text('前往源站详情 · 检测更新'),
                      ),
                    ],
                  ],
                ),
              ),
            );
          } else if (snapshot.hasError) {
            return Center(
              child: Text(snapshot.toString()),
            );
          } else {
            return Center(
              child: (einkMode || reduceAnimations)
                  ? Text(AppLocalizations.of(context).loading)
                  : SizedBox(
                      width: 25,
                      height: 25,
                      child: CircularProgressIndicator(
                        color: scheme.primary,
                      ),
                    ),
            );
          }
        },
      ),
    );
  }
}
