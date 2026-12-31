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
                          Text(isZh
                              ? '仅在可信网络使用。能访问此地址的设备均可上传和下载书籍。'
                              : 'Use a trusted network. Anyone who can reach this address can upload and download books.'),
                          const SizedBox(height: 8),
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
                            isZh ? '连接记录' : 'Connections',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ValueListenableBuilder<List<TransferClient>>(
                            valueListenable: WifiTransfer.connectedClients,
                            builder: (context, clients, _) {
                              if (clients.isEmpty) {
                                return Text(
                                  isZh ? '尚无连接。' : 'No connections yet.',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                );
                              }
                              return Column(
                                children: [
                                  for (final client in clients)
                                    Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 10),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 18,
                                          vertical: 14,
                                        ),
                                        decoration: BoxDecoration(
                                          color: scheme.surface,
                                          borderRadius:
                                              BorderRadius.circular(18),
                                          border: Border.all(
                                            color: scheme.outlineVariant
                                                .withValues(alpha: 0.5),
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: scheme.shadow
                                                  .withValues(alpha: 0.05),
                                              blurRadius: 8,
                                              offset: const Offset(0, 2),
                                            ),
                                          ],
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    client.deviceLabel,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: theme
                                                        .textTheme.titleMedium
                                                        ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    client.rejected
                                                        ? '${client.remoteIp} · 403 ${isZh ? "请求被拒绝" : "Rejected"}'
                                                        : client.remoteIp,
                                                    style: theme
                                                        .textTheme.bodyMedium
                                                        ?.copyWith(
                                                      color: scheme
                                                          .onSurfaceVariant,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Text(
                                              TimeOfDay.fromDateTime(client.lastSeen.toLocal()).format(context),
                                              style: theme.textTheme.bodyMedium
                                                  ?.copyWith(
                                                color: scheme.onSurface,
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
                                ? '停留在此页面时切到后台仍会保持运行，返回上一页或点击下方按钮将自动停止服务。请仅在可信局域网中使用。'
                                : 'Keeps running in the background while this page stays open; navigating back stops the server automatically. Use only on a trusted local network.',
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
                  child: SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: running
                        ? FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: scheme.error,
                              foregroundColor: scheme.onError,
                            ),
                            onPressed: _busy ? null : _stopServer,
                            icon: const Icon(Icons.stop_circle_outlined),
                            label: Text(isZh ? '停止传书' : 'Stop transfer'),
                          )
                        : FilledButton.icon(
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
