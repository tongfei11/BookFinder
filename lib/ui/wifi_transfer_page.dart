import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:openlib/bookfinder/transfer/transfer_server.dart';
import 'package:openlib/bookfinder/transfer/wifi_transfer.dart';
import 'package:openlib/l10n/app_localizations.dart';

/// Dedicated full-screen page inspired by LocalSend's "Share via link" view.
///
/// Lists all reachable local links with one-tap copy, shows live transfer
/// activity, accepts requests directly without PIN prompts, and stays running
/// in the background until explicitly stopped.
class WifiTransferPage extends StatefulWidget {
  const WifiTransferPage({super.key});

  @override
  State<WifiTransferPage> createState() => _WifiTransferPageState();
}

class _WifiTransferPageState extends State<WifiTransferPage> {
  String? _copiedUrl;
  bool _busy = false;

  Future<void> _copy(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    setState(() => _copiedUrl = url);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted && _copiedUrl == url) {
        setState(() => _copiedUrl = null);
      }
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

  Future<void> _startServer() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await WifiTransfer.start();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isZh = Localizations.localeOf(context).languageCode == 'zh';

    return ValueListenableBuilder<List<String>>(
      valueListenable: WifiTransfer.activeAddresses,
      builder: (context, addresses, _) {
        final running = addresses.isNotEmpty;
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
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (running) ...[
                          Text(
                            isZh
                                ? (addresses.length > 1
                                    ? '在浏览器中打开其中一个链接：'
                                    : '在浏览器中打开以下链接：')
                                : (addresses.length > 1
                                    ? 'Open one of these links in a browser:'
                                    : 'Open this link in a browser:'),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primaryContainer
                                  .withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Column(
                              children: [
                                for (final url in addresses)
                                  Padding(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 4),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: SelectableText(
                                            url,
                                            style: theme.textTheme.bodyLarge
                                                ?.copyWith(
                                              fontSize: 15.5,
                                              color: scheme.onSurface,
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          onPressed: () => _copy(url),
                                          tooltip: l10n.copyLink,
                                          visualDensity: VisualDensity.compact,
                                          icon: Icon(
                                            _copiedUrl == url
                                                ? Icons.check_rounded
                                                : Icons.copy_rounded,
                                            size: 20,
                                            color: _copiedUrl == url
                                                ? scheme.primary
                                                : scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 28),
                          Text(
                            isZh ? '传输记录' : 'Requests',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                          ValueListenableBuilder<List<TransferActivity>>(
                            valueListenable: WifiTransfer.activities,
                            builder: (context, items, _) {
                              if (items.isEmpty) {
                                return Text(
                                  isZh ? '尚无请求。' : 'No requests yet.',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                );
                              }
                              return Column(
                                children: [
                                  for (final item in items)
                                    Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 8),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: scheme.surfaceContainerLow,
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              item.isUpload
                                                  ? Icons.upload_rounded
                                                  : Icons.download_rounded,
                                              size: 20,
                                              color: scheme.primary,
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    item.name,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: theme
                                                        .textTheme.bodyMedium
                                                        ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    '${item.isUpload ? (isZh ? '已上传' : 'Uploaded') : (isZh ? '已下载' : 'Downloaded')}'
                                                    '${item.remoteIp.isNotEmpty ? ' · ${item.remoteIp}' : ''}'
                                                    ' · ${_formatTime(item.timestamp)}',
                                                    style: theme
                                                        .textTheme.bodySmall
                                                        ?.copyWith(
                                                      color: scheme
                                                          .onSurfaceVariant,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 24),
                          Text(
                            isZh
                                ? '返回或切换应用后服务继续在后台运行，请仅在可信局域网中使用。'
                                : 'Runs in the background when you leave this page. Use only on a trusted local network.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.5,
                            ),
                          ),
                        ] else ...[
                          const SizedBox(height: 40),
                          Center(
                            child: Text(
                              isZh ? '传书服务已停止' : 'Transfer service stopped',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: running
                      ? Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 46,
                                child: OutlinedButton(
                                  onPressed: () => Navigator.of(context).pop(),
                                  child: Text(
                                      isZh ? '后台运行' : 'Run in background'),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: SizedBox(
                                height: 46,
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
                          height: 46,
                          child: FilledButton.icon(
                            onPressed: _busy ? null : _startServer,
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
