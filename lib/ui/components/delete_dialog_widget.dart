// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Project imports:
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/state/state.dart' show FileName, deleteFileFromMyLib;

class ShowDeleteDialog extends ConsumerWidget {
  final String id;
  final String format;
  final String? fileName;
  final VoidCallback? onDelete;

  const ShowDeleteDialog({
    super.key,
    required this.id,
    required this.format,
    this.fileName,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isEink = scheme.primary == Colors.black &&
        theme.scaffoldBackgroundColor == Colors.white;

    return AlertDialog(
      icon: Icon(
        Icons.delete_outline,
        color: isEink ? Colors.black : scheme.error,
      ),
      title: Text(l10n.deleteBook),
      content: Text(
        l10n.deletePermanentWarning,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: isEink ? Colors.black : scheme.onSurfaceVariant,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: isEink ? Colors.black : scheme.error,
            foregroundColor: isEink ? Colors.white : scheme.onError,
          ),
          onPressed: () async {
            final request = deleteFileFromMyLib(
                FileName(md5: id, format: format, fileName: fileName));
            final messenger = ScaffoldMessenger.of(context);
            final deletion = ref.read(request.future);
            Navigator.of(context).pop();
            final bool synced;
            try {
              synced = await deletion;
            } catch (_) {
              if (messenger.mounted) {
                messenger.showSnackBar(
                    SnackBar(content: Text(l10n.libraryDeleteFailed)));
              }
              return;
            }
            if (messenger.mounted) {
              messenger.showSnackBar(SnackBar(
                  content: Text(
                      synced ? l10n.bookDeleted : l10n.historySyncFailed)));
            }
            onDelete?.call();
          },
          child: Text(l10n.delete),
        ),
      ],
    );
  }
}
