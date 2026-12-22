// Flutter imports:
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// Project imports:
import 'package:openlib/bookfinder/l10n/localized_errors.dart';
import 'package:openlib/bookfinder/platform/android_platform_bridge.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/logger.dart';
import 'package:openlib/services/network_error.dart';
import 'package:openlib/services/platform_utils.dart';
import 'package:openlib/ui/challenge_solver_page.dart';

class CustomErrorWidget extends StatelessWidget {
  final Object error;
  final StackTrace stackTrace;
  final VoidCallback? onRefresh;

  CustomErrorWidget({
    super.key,
    required this.error,
    required this.stackTrace,
    this.onRefresh,
  }) {
    final logger = AppLogger();
    logger.error(
      "Error displayed to user",
      tag: "ErrorWidget",
      error: error,
      stackTrace: stackTrace,
    );
  }

  @override
  Widget build(BuildContext context) {
    final networkError = _parseError(error);

    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 28),
            _buildErrorTitle(context, networkError),
            const SizedBox(height: 16),
            _buildSolutionCard(context, networkError),
            const SizedBox(height: 20),
            if (onRefresh != null) _buildRefreshButton(context),
            const SizedBox(height: 12),
            if (networkError.rawResponseBody != null)
              _buildShowDetailsButton(context, networkError),
            if (networkError.blockedUrl != null &&
                (networkError.type == NetworkErrorType.cloudflareBlock ||
                    networkError.type == NetworkErrorType.forbidden))
              _buildOpenBrowserButton(context),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  NetworkError _parseError(Object error) {
    if (error is NetworkError) {
      return error;
    }

    if (error.toString().contains("socketException")) {
      return NetworkError(
        type: NetworkErrorType.noInternet,
        userMessage: "Unable to access the internet",
        solution:
            "Check your internet connection. Make sure WiFi or mobile data is enabled.",
      );
    }

    return NetworkError.fromException(error);
  }

  Widget _buildErrorTitle(BuildContext context, NetworkError networkError) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final isEink = scheme.primary == Colors.black &&
        theme.scaffoldBackgroundColor == Colors.white;

    final (IconData iconData, Color iconColor) = switch (networkError.type) {
      NetworkErrorType.noInternet => (Icons.wifi_off_rounded, scheme.error),
      NetworkErrorType.cloudflareBlock =>
        (Icons.shield_rounded, Colors.orange.shade700),
      NetworkErrorType.forbidden => (Icons.block_rounded, scheme.error),
      NetworkErrorType.timeout =>
        (Icons.timer_off_rounded, Colors.amber.shade800),
      NetworkErrorType.serverUnavailable =>
        (Icons.cloud_off_rounded, scheme.onSurfaceVariant),
      NetworkErrorType.rateLimited =>
        (Icons.speed_rounded, Colors.orange.shade700),
      NetworkErrorType.dnsError => (Icons.dns_rounded, scheme.primary),
      NetworkErrorType.sslError => (Icons.lock_open_rounded, scheme.error),
      _ => (Icons.error_outline_rounded, scheme.error),
    };

    final effectiveColor = isEink ? Colors.black : iconColor;

    return Column(
      children: [
        Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isEink
                ? Colors.white
                : iconColor.withValues(alpha: 0.12),
            border: isEink
                ? Border.all(color: Colors.black, width: 1.5)
                : null,
          ),
          alignment: Alignment.center,
          child: Icon(iconData, size: 36, color: effectiveColor),
        ),
        const SizedBox(height: 16),
        Text(
          LocalizedErrors.errorTitle(l10n, networkError.type),
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          LocalizedErrors.errorMessage(l10n, networkError),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        if (networkError.technicalDetails != null &&
            networkError.technicalDetails!.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            networkError.technicalDetails!.trim(),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              fontFamily: 'monospace',
              color: isEink
                  ? Colors.black87
                  : scheme.onSurfaceVariant.withValues(alpha: 0.8),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSolutionCard(BuildContext context, NetworkError networkError) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isEink = scheme.primary == Colors.black &&
        theme.scaffoldBackgroundColor == Colors.white;
    final accent = isEink
        ? Colors.black
        : _getAccentColorForType(context, networkError.type);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.lightbulb_outline_rounded, color: accent, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.suggestedSolutions,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: accent,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              LocalizedErrors.errorSolution(l10n, networkError),
              style: theme.textTheme.bodyMedium?.copyWith(
                height: 1.5,
                color: isEink ? Colors.black : scheme.onSurface,
              ),
            ),
            if (networkError.type == NetworkErrorType.cloudflareBlock) ...[
              const SizedBox(height: 10),
              Text(
                l10n.backgroundVerificationFix,
                style: theme.textTheme.bodySmall?.copyWith(
                  height: 1.4,
                  color: isEink ? Colors.black : Colors.orange.shade800,
                ),
              ),
            ],
            if (networkError.type == NetworkErrorType.cloudflareBlock ||
                networkError.type == NetworkErrorType.dnsError ||
                networkError.type == NetworkErrorType.forbidden) ...[
              const SizedBox(height: 14),
              _buildVpnRecommendation(context),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildVpnRecommendation(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isEink = scheme.primary == Colors.black &&
        theme.scaffoldBackgroundColor == Colors.white;
    final isZh = l10n.localeName.startsWith('zh');
    final fg = isEink ? Colors.black : scheme.onSecondaryContainer;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isEink ? Colors.white : scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(isEink ? 6 : 12),
        border: isEink ? Border.all(color: Colors.black, width: 1) : null,
      ),
      child: Row(
        children: [
          Icon(Icons.public_rounded, color: fg, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.tryUsingVpn,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isZh
                      ? '如果当前网络或代理节点反复超时、被拒或无法弹出人机验证，尝试切换其他网络/代理节点通常可恢复访问。'
                      : 'If this network or proxy node repeatedly times out, is blocked, or cannot load human verification, switching to another network or proxy node may help.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRefreshButton(BuildContext context) {
    return Center(
      child: FilledButton.icon(
        onPressed: onRefresh,
        icon: const Icon(Icons.refresh_rounded),
        label: Text(AppLocalizations.of(context).tryAgain),
      ),
    );
  }

  Widget _buildShowDetailsButton(
      BuildContext context, NetworkError networkError) {
    return Center(
      child: TextButton.icon(
        onPressed: () => _showDetailsDialog(context, networkError),
        icon: const Icon(Icons.info_outline_rounded, size: 18),
        label: Text(AppLocalizations.of(context).showBlockedContent),
      ),
    );
  }

  Widget _buildOpenBrowserButton(BuildContext context) {
    return Center(
      child: FilledButton.tonalIcon(
        onPressed: () => _openInBrowser(context),
        icon: const Icon(Icons.open_in_browser_rounded),
        label: Text(AppLocalizations.of(context).verifyInBrowser),
      ),
    );
  }

  void _openInBrowser(BuildContext context) {
    final networkError = _parseError(error);
    final targetUrl = networkError.blockedUrl;
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final isZh = l10n.localeName.startsWith('zh');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.security_rounded, color: Colors.orange),
        title: Text(l10n.manualVerificationRequired),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isZh
                    ? '当前站点要求完成人机验证，应用将打开浏览器页面供你手动验证。'
                    : "The site is asking you to verify that you're human. We'll open a browser window where you can complete the verification.",
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_rounded,
                        color: scheme.onSecondaryContainer),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isZh
                            ? '完成验证后返回应用，点击“重试”即可继续加载。'
                            : "Once you complete the verification, return to the app and tap 'Try Again'.",
                        style: TextStyle(
                          fontSize: 13,
                          color: scheme.onSecondaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          if (targetUrl != null)
            OutlinedButton.icon(
              onPressed: () async {
                Navigator.pop(context);
                await AndroidPlatformBridge.openUrl(targetUrl);
              },
              icon: const Icon(Icons.language),
              label: Text(l10n.systemBrowser),
            ),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _triggerBrowserVerification(context);
            },
            icon: const Icon(Icons.open_in_browser),
            label: Text(l10n.embeddedBrowser),
          ),
        ],
      ),
    );
  }

  void _triggerBrowserVerification(BuildContext context) {
    final networkError = _parseError(error);
    final targetUrl = networkError.blockedUrl;

    if (targetUrl == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).unableToOpenVerification),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    if (PlatformUtils.isMobile) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ChallengeSolverPage(url: targetUrl),
        ),
      ).then((solved) {
        if (solved == true && onRefresh != null && context.mounted) {
          onRefresh!();
        }
      });
    } else {
      AndroidPlatformBridge.openUrl(targetUrl);
    }
  }

  void _showDetailsDialog(BuildContext context, NetworkError networkError) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.code_rounded, size: 22),
            const SizedBox(width: 8),
            Text(l10n.blockedPageContent),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (networkError.technicalDetails != null) ...[
                  Text(
                    l10n.technicalDetailsLabel(networkError.technicalDetails!),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: SelectableText(
                    _formatResponseBody(
                        networkError.rawResponseBody ?? "No content available"),
                    style: const TextStyle(
                      fontFamily: "monospace",
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(
                text: networkError.rawResponseBody ?? "",
              ));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(l10n.copiedToClipboard)),
              );
            },
            child: Text(l10n.copy),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
  }

  String _formatResponseBody(String body) {
    if (body.length > 3000) {
      return "${body.substring(0, 3000)}\n\n... (truncated, ${body.length} total characters)";
    }
    return body;
  }

  Color _getAccentColorForType(BuildContext context, NetworkErrorType type) {
    final scheme = Theme.of(context).colorScheme;
    switch (type) {
      case NetworkErrorType.cloudflareBlock:
      case NetworkErrorType.forbidden:
        return Colors.orange.shade800;
      case NetworkErrorType.noInternet:
      case NetworkErrorType.dnsError:
        return scheme.error;
      case NetworkErrorType.timeout:
      case NetworkErrorType.rateLimited:
        return Colors.amber.shade800;
      default:
        return scheme.primary;
    }
  }
}

class ErrorSnackbar {
  static void show(BuildContext context, Object error,
      {VoidCallback? onRetry}) {
    final networkError =
        error is NetworkError ? error : NetworkError.fromException(error);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              networkError.userMessage,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              networkError.solution.split("\n").first,
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
        action: onRetry != null
            ? SnackBarAction(
                label: AppLocalizations.of(context).retry,
                onPressed: onRetry,
              )
            : null,
        duration: const Duration(seconds: 5),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
