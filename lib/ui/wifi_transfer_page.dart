import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:openlib/bookfinder/transfer/wifi_transfer.dart';
import 'package:openlib/l10n/app_localizations.dart';

/// Dedicated full-screen page for the local Wi-Fi book transfer service.
///
/// The HTTP server stays active in the background when navigating away or
/// switching apps, and only shuts down when the user explicitly taps Stop.
class WifiTransferPage extends StatefulWidget {
  const WifiTransferPage({super.key});

  @override
  State<WifiTransferPage> createState() => _WifiTransferPageState();
}

class _WifiTransferPageState extends State<WifiTransferPage> {
  bool _copiedAddress = false;
  bool _busy = false;

  Future<void> _copyAddress(String address) async {
    await Clipboard.setData(ClipboardData(text: address));
    if (!mounted) return;
    setState(() => _copiedAddress = true);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedAddress = false);
    });
  }

  Future<void> _stopServer() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await WifiTransfer.stop();
      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restartServer() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await WifiTransfer.start();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isZh = Localizations.localeOf(context).languageCode == 'zh';

    return ValueListenableBuilder<String?>(
      valueListenable: WifiTransfer.activeAddress,
      builder: (context, address, _) {
        final running = address != null && address.isNotEmpty;
        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.wifiTransfer),
            centerTitle: false,
          ),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Status header
                        Center(
                          child: Column(
                            children: [
                              Container(
                                width: 76,
                                height: 76,
                                decoration: BoxDecoration(
                                  color: running
                                      ? scheme.primaryContainer
                                      : scheme.surfaceContainerHighest,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  running
                                      ? Icons.wifi_rounded
                                      : Icons.wifi_off_rounded,
                                  size: 38,
                                  color: running
                                      ? scheme.onPrimaryContainer
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: running
                                      ? scheme.secondaryContainer
                                      : scheme.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: running
                                            ? scheme.primary
                                            : scheme.outline,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      running
                                          ? (isZh
                                              ? '服务运行中 · 支持后台传输'
                                              : 'Running in background')
                                          : (isZh ? '已停止' : 'Stopped'),
                                      style:
                                          theme.textTheme.labelMedium?.copyWith(
                                        color: running
                                            ? scheme.onSecondaryContainer
                                            : scheme.onSurfaceVariant,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 28),

                        if (running) ...[
                          // Browser URL card
                          Card(
                            elevation: 0,
                            color: scheme.surfaceContainerLow,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                              side: BorderSide(
                                color:
                                    scheme.outlineVariant.withValues(alpha: 0.6),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isZh
                                        ? '在同一 Wi-Fi 下用浏览器打开'
                                        : 'Open in a browser on the same Wi-Fi',
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 14,
                                    ),
                                    decoration: BoxDecoration(
                                      color: scheme.surface,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: scheme.outlineVariant
                                            .withValues(alpha: 0.7),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: SelectableText(
                                            address,
                                            style: theme.textTheme.titleMedium
                                                ?.copyWith(
                                              fontFamily: 'monospace',
                                              fontWeight: FontWeight.w700,
                                              color: scheme.primary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        IconButton.filledTonal(
                                          onPressed: () =>
                                              _copyAddress(address),
                                          tooltip: l10n.copyLink,
                                          icon: Icon(
                                            _copiedAddress
                                                ? Icons.check_rounded
                                                : Icons.copy_rounded,
                                            size: 18,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Usage & background hint
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHighest
                                  .withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.info_outline_rounded,
                                  size: 18,
                                  color: scheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    isZh
                                        ? '返回或切到后台后传书服务会保持运行，无需连接码即可直接下载和上传电子书。传输未加密，请仅在可信的局域网中使用，用完后点击下方“停止传书”。'
                                        : 'The server keeps running in the background when you leave this page or switch apps. Transfer is unencrypted; use only on a trusted local network and stop it when finished.',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      height: 1.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                // Bottom actions
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: running
                      ? Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 48,
                                child: OutlinedButton(
                                  onPressed: () => Navigator.of(context).pop(),
                                  child: Text(isZh ? '后台运行' : 'Run in background'),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: SizedBox(
                                height: 48,
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: scheme.error,
                                    foregroundColor: scheme.onError,
                                  ),
                                  onPressed: _busy ? null : _stopServer,
                                  icon: const Icon(Icons.stop_circle_outlined),
                                  label: Text(isZh ? '停止传书' : 'Stop'),
                                ),
                              ),
                            ),
                          ],
                        )
                      : SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: FilledButton.icon(
                            onPressed: _busy ? null : _restartServer,
                            icon: const Icon(Icons.wifi_rounded),
                            label: Text(isZh ? '开启传书' : 'Start transfer'),
                          ),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
