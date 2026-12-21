// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_file/open_file.dart';

// Project imports:
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/files.dart'
    show
        getFilePath,
        inferFormatFromFilenameOrUrl,
        isFileExists,
        normalizeBookFormat;
import 'package:openlib/state/state.dart'
    show readerAppsProvider, readerPreferencesProvider;
import 'package:openlib/ui/components/delete_dialog_widget.dart';
import 'package:openlib/ui/components/snack_bar_widget.dart';

class FileOpenAndDeleteButtons extends ConsumerWidget {
  final String id;
  final String format;
  final String? fileName;
  final Function onDelete;

  const FileOpenAndDeleteButtons({
    super.key,
    required this.id,
    required this.format,
    this.fileName,
    required this.onDelete,
  });

  String get actualFileName => fileName ?? "$id.$format";

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final isEink = scheme.primary == Colors.black &&
        Theme.of(context).scaffoldBackgroundColor == Colors.white;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 48,
              child: FilledButton.icon(
                onPressed: () async {
                  await openBookExternally(
                    fileName: actualFileName,
                    format: format,
                    context: context,
                    ref: ref,
                  );
                },
                icon: const Icon(Icons.menu_book_rounded, size: 18),
                label: Text(l10n.open),
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: isEink ? Colors.black : scheme.error,
                side: BorderSide(
                  color: isEink
                      ? Colors.black
                      : scheme.error.withValues(alpha: 0.6),
                ),
              ),
              onPressed: () {
                showDialog(
                  context: context,
                  barrierDismissible: false,
                  builder: (BuildContext context) {
                    return ShowDeleteDialog(
                      id: id,
                      format: format,
                      fileName: fileName,
                      onDelete: onDelete,
                    );
                  },
                );
              },
              icon: const Icon(Icons.delete_outline, size: 18),
              label: Text(l10n.delete),
            ),
          ),
        ],
      ),
    );
  }
}

const Set<String> _externalReaderFormats = {
  'epub',
  'pdf',
  'mobi',
  'azw',
  'azw3',
  'fb2',
  'djvu',
  'txt',
  'cbz',
  'cbr',
};

/// Opens a downloaded book using the configured external reader app or
/// the system file chooser when no dedicated reader is pinned.
Future<void> openBookExternally({
  required String fileName,
  required String format,
  required BuildContext context,
  required WidgetRef ref,
}) async {
  final l10n = AppLocalizations.of(context);
  var resolvedFormat = normalizeBookFormat(format);
  if (resolvedFormat.isEmpty) {
    resolvedFormat = inferFormatFromFilenameOrUrl(fileName);
  }
  try {
    final path = await getFilePath(fileName);
    if (!await isFileExists(path)) {
      if (context.mounted) {
        showSnackBar(context: context, message: l10n.unableToOpenFile);
      }
      return;
    }

    if (resolvedFormat.isEmpty) {
      resolvedFormat = inferFormatFromFilenameOrUrl(path);
    }

    if (_externalReaderFormats.contains(resolvedFormat) ||
        path.startsWith('content://')) {
      final reader =
          await ref.read(readerPreferencesProvider).read(resolvedFormat);
      await ref.read(readerAppsProvider).openBook(
            path: path,
            format: resolvedFormat,
            reader: reader,
          );
    } else {
      final result = await OpenFile.open(path, linuxByProcess: true);
      if (result.type != ResultType.done && context.mounted) {
        showSnackBar(context: context, message: l10n.unableToOpenFile);
      }
    }
  } catch (_) {
    if (context.mounted) {
      showSnackBar(context: context, message: l10n.unableToOpenFile);
    }
  }
}
