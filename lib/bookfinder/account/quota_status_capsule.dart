// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Project imports:
import 'package:openlib/bookfinder/account/secure_credential_store.dart';
import 'package:openlib/bookfinder/account/zlib_account_service.dart';
import 'package:openlib/bookfinder/account/zlib_login_page.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/state/state.dart';

/// Compact Z-Library quota / rate-limit / login capsule shown at the top of
/// Download History.
class QuotaStatusCapsule extends ConsumerWidget {
  const QuotaStatusCapsule({
    super.key,
    this.credentialsOverride,
    this.quotaOverride,
    this.rateLimitRemainingOverride,
    this.onTapOverride,
  });

  final ZlibraryCredentials? credentialsOverride;
  final ZlibraryQuota? quotaOverride;
  final Duration? rateLimitRemainingOverride;
  final VoidCallback? onTapOverride;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final einkMode = ref.watch(einkModeProvider);
    final creds =
        credentialsOverride ?? ref.watch(zlibCredentialsProvider).valueOrNull;
    final quota = quotaOverride ?? ref.watch(zlibQuotaProvider).valueOrNull;
    final rateLimitRemaining = rateLimitRemainingOverride ??
        MirrorCircuitBreaker.instance
            .providerCooldownRemaining(MirrorService.zlibrary);

    final IconData icon;
    final String label;
    final bool isWarning;

    if (rateLimitRemaining != null && rateLimitRemaining > Duration.zero) {
      icon = Icons.hourglass_bottom;
      label = l10n.zlibRateLimitCooldown(rateLimitRemaining.inSeconds);
      isWarning = true;
    } else if (creds == null && quota == null) {
      icon = Icons.person_outline;
      label = l10n.zlibNotSignedIn;
      isWarning = false;
    } else if (quota == null) {
      icon = Icons.sync;
      label = l10n.zlibQuotaPending;
      isWarning = false;
    } else if (quota.remaining <= 0) {
      icon = Icons.warning_amber_rounded;
      label = l10n.zlibQuotaExhaustedHint;
      isWarning = true;
    } else {
      icon = Icons.verified_user_outlined;
      final baseText = quota.isPremium
          ? l10n.zlibQuotaPremiumSummary(quota.used, quota.limit, quota.remaining)
          : l10n.zlibQuotaSummary(quota.used, quota.limit, quota.remaining);
      final needsRefresh = quota.stale || !quota.isFromToday(DateTime.now());
      label = needsRefresh ? '$baseText · ${l10n.zlibQuotaStaleTag}' : baseText;
      isWarning = false;
    }

    final isHealthySignedIn = !isWarning && quota != null && quota.remaining > 0;
    final bgColor = einkMode
        ? Colors.white
        : (isWarning
            ? scheme.errorContainer
            : (isHealthySignedIn
                ? scheme.secondaryContainer
                : scheme.surfaceContainerHigh));
    final fgColor = einkMode
        ? Colors.black
        : (isWarning
            ? scheme.onErrorContainer
            : (isHealthySignedIn
                ? scheme.onSecondaryContainer
                : scheme.onSurface));
    final borderColor = einkMode
        ? Colors.black
        : (isWarning
            ? scheme.error.withValues(alpha: 0.4)
            : scheme.outlineVariant.withValues(alpha: 0.7));

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      child: Material(
        color: bgColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(einkMode ? 4 : 14),
          side: BorderSide(color: borderColor, width: einkMode ? 1.5 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('zlib-quota-capsule'),
          onTap: onTapOverride ??
              () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ZlibraryLoginPage()),
                );
              },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Icon(icon, size: 18, color: fgColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: fgColor,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (creds != null)
                  IconButton(
                    key: const Key('zlib-quota-refresh-btn'),
                    constraints: const BoxConstraints(),
                    padding: const EdgeInsets.only(left: 8),
                    icon: Icon(Icons.refresh, size: 18, color: fgColor),
                    tooltip: l10n.zlibRefreshQuota,
                    onPressed: () {
                      ref.read(zlibQuotaProvider.notifier).refresh();
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
