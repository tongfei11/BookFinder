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

/// Compact Z-Library quota / rate-limit / login capsule shown on SearchPage.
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
    final einkMode = ref.watch(einkModeProvider);
    final creds = credentialsOverride ?? ref.watch(zlibCredentialsProvider).valueOrNull;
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

    final borderColor = einkMode
        ? Colors.black
        : (isWarning
            ? Colors.orange.shade700
            : Theme.of(context).colorScheme.outline.withValues(alpha: 0.45));
    final bgColor = einkMode
        ? Colors.white
        : (isWarning
            ? Colors.orange.withValues(alpha: 0.08)
            : Theme.of(context).colorScheme.surface);
    final textColor = einkMode
        ? Colors.black
        : (isWarning
            ? Colors.orange.shade900
            : Theme.of(context).colorScheme.onSurface);

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
      child: InkWell(
        key: const Key('zlib-quota-capsule'),
        onTap: onTapOverride ??
            () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ZlibraryLoginPage()),
              );
            },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(einkMode ? 4 : 10),
            border: Border.all(color: borderColor, width: einkMode ? 1.5 : 1),
          ),
          child: Row(
            children: [
              Icon(icon, size: 16, color: textColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (creds != null)
                IconButton(
                  key: const Key('zlib-quota-refresh-btn'),
                  constraints: const BoxConstraints(),
                  padding: const EdgeInsets.only(left: 6),
                  icon: Icon(Icons.refresh, size: 16, color: textColor),
                  tooltip: l10n.zlibRefreshQuota,
                  onPressed: () {
                    ref.read(zlibQuotaProvider.notifier).refresh();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
