// Flutter imports:
import 'package:flutter/material.dart';

void showSnackBar({required BuildContext context, required String message}) {
  final messenger = ScaffoldMessenger.of(context);
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  messenger.clearSnackBars();
  messenger.showSnackBar(
    SnackBar(
      showCloseIcon: true,
      closeIconColor: theme.snackBarTheme.closeIconColor ?? scheme.onInverseSurface,
      content: Text(
        message,
        style: theme.snackBarTheme.contentTextStyle ??
            TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: scheme.onInverseSurface,
            ),
      ),
      backgroundColor: theme.snackBarTheme.backgroundColor ?? scheme.inverseSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
