// Flutter imports:
import 'package:flutter/material.dart';
import 'package:openlib/l10n/app_localizations.dart';

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_file/open_file.dart';

// Project imports:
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

  const FileOpenAndDeleteButtons(
      {super.key,
      required this.id,
      required this.format,
      this.fileName,
      required this.onDelete});

  // Get actual filename - uses fileName if provided, otherwise falls back to id.format
  String get actualFileName => fileName ?? "$id.$format";

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(top: 21, bottom: 21),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextButton(
            style: TextButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.secondary,
                textStyle: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: Theme.of(context).colorScheme.primary,
                )),
            onPressed: () async {
              await openBookExternally(
                fileName: actualFileName,
                format: format,
                context: context,
                ref: ref,
              );
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(17, 8, 17, 8),
              child: Text(AppLocalizations.of(context).open),
            ),
          ),
          const SizedBox(
            width: 10,
          ),
          TextButton(
            style: ButtonStyle(
              shape: WidgetStateProperty.all(
                RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(50.0),
                  side: BorderSide(
                      width: 3, color: Theme.of(context).colorScheme.secondary),
                ),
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
                  });
            },
            child: Padding(
              padding: const EdgeInsets.all(5.3),
              child: Text(
                AppLocalizations.of(context).delete,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.tertiary,
                ),
              ),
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
