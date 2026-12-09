// Flutter imports:
import 'package:flutter/material.dart';

// Project imports:
import 'package:openlib/bookfinder/account/zlib_login_page.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/search_manager.dart';
import 'package:openlib/ui/instances_page.dart';
import 'package:openlib/ui/results_page.dart';

/// Localized actionable modal sheet displayed when Z-Library refuses a file
/// (login wall, daily limit exhausted, 517 DiamWall block, or 429 cooldown).
Future<void> showRefusalActionSheet(
  BuildContext context, {
  required ZlibraryRefusalKind kind,
  required String bookTitle,
  String? rawMessage,
  bool einkMode = false,
}) {
  final l10n = AppLocalizations.of(context);
  final title = switch (kind) {
    ZlibraryRefusalKind.loginRequired => l10n.refusalTitleLoginRequired,
    ZlibraryRefusalKind.dailyLimit => l10n.refusalTitleDailyLimit,
    ZlibraryRefusalKind.firewallBlocked517 => l10n.refusalTitleFirewall517,
    ZlibraryRefusalKind.rateLimited429 => l10n.refusalTitleRateLimited,
    ZlibraryRefusalKind.noLink => l10n.noMirrors,
  };

  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: einkMode ? Colors.white : null,
    shape: einkMode
        ? const RoundedRectangleBorder(
            side: BorderSide(color: Colors.black, width: 1.5),
          )
        : const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
    builder: (sheetCtx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: einkMode ? Colors.black : null,
                ),
              ),
              if (rawMessage != null && rawMessage.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  rawMessage,
                  style: TextStyle(
                    fontSize: 13,
                    color: einkMode ? Colors.black : Colors.grey[700],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              if (kind == ZlibraryRefusalKind.loginRequired ||
                  kind == ZlibraryRefusalKind.dailyLimit)
                ElevatedButton.icon(
                  icon: const Icon(Icons.login),
                  label: Text(l10n.refusalActionSignIn),
                  onPressed: () {
                    Navigator.pop(sheetCtx);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ZlibraryLoginPage(),
                      ),
                    );
                  },
                ),
              if (kind == ZlibraryRefusalKind.firewallBlocked517 ||
                  kind == ZlibraryRefusalKind.rateLimited429 ||
                  kind == ZlibraryRefusalKind.noLink)
                ElevatedButton.icon(
                  icon: const Icon(Icons.dns),
                  label: Text(l10n.refusalActionSwitchMirror),
                  onPressed: () {
                    Navigator.pop(sheetCtx);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const InstancesPage(),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.search),
                label: Text(l10n.refusalActionSwitchLibgen),
                onPressed: () {
                  Navigator.pop(sheetCtx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ResultPage(
                        searchQuery: bookTitle,
                        initialSource: SearchProviderId.libgen,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}
