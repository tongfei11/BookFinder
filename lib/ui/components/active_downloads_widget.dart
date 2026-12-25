// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Project imports:
import 'package:openlib/bookfinder/l10n/localized_errors.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/download_manager.dart';
import 'package:openlib/state/state.dart';
import 'package:openlib/ui/webview_page.dart';

class ActiveDownloadsWidget extends ConsumerWidget {
  const ActiveDownloadsWidget({super.key});

  String _bytesToFileSize(int bytes) {
    const int decimals = 1;
    const suffixes = ["B", "KB", "MB", "GB", "TB"];
    if (bytes == 0) return '0${suffixes[0]}';
    var i = 0;
    var size = bytes.toDouble();
    while (size >= 1024 && i < suffixes.length - 1) {
      size /= 1024;
      i++;
    }
    return '${size.toStringAsFixed(decimals)}${suffixes[i]}';
  }

  String _getStatusText(BuildContext context, DownloadStatus status) {
    return LocalizedErrors.downloadStatus(AppLocalizations.of(context), status);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final downloadsAsync = ref.watch(activeDownloadsProvider);
    final einkMode = ref.watch(einkModeProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return downloadsAsync.when(
      data: (downloads) {
        if (downloads.isEmpty) {
          return const SizedBox.shrink();
        }

        return Card(
          margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: einkMode ? Colors.white : scheme.primaryContainer,
                  border: einkMode
                      ? const Border(
                          bottom: BorderSide(color: Colors.black, width: 1),
                        )
                      : null,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.download_rounded,
                      size: 18,
                      color:
                          einkMode ? Colors.black : scheme.onPrimaryContainer,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      AppLocalizations.of(context).downloadsHeader,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: einkMode
                            ? Colors.black
                            : scheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: einkMode ? Colors.white : scheme.primary,
                        borderRadius:
                            BorderRadius.circular(einkMode ? 4 : 12),
                        border: einkMode
                            ? Border.all(color: Colors.black, width: 1)
                            : null,
                      ),
                      child: Text(
                        '${downloads.length}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: einkMode ? Colors.black : scheme.onPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: downloads.length > 2 ? 220 : null,
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  physics: downloads.length > 2
                      ? const AlwaysScrollableScrollPhysics()
                      : const NeverScrollableScrollPhysics(),
                  itemCount: downloads.length,
                  separatorBuilder: (context, index) => Divider(
                    height: 1,
                    thickness: einkMode ? 1 : 0.6,
                    color: einkMode ? Colors.black : scheme.outlineVariant,
                  ),
                  itemBuilder: (context, index) {
                    final task = downloads.values.elementAt(index);
                    final item = _DownloadItem(
                      key: ValueKey(task.id),
                      task: task,
                      bytesToFileSize: _bytesToFileSize,
                      getStatusText: (status) =>
                          _getStatusText(context, status),
                    );
                    if (task.status != DownloadStatus.failed) return item;
                    return Dismissible(
                      key: ValueKey('failed-${task.id}'),
                      direction: DismissDirection.horizontal,
                      onDismissed: (_) => ref
                          .read(downloadManagerProvider)
                          .removeDownload(task.id),
                      child: item,
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
    );
  }
}

class _DownloadItem extends ConsumerStatefulWidget {
  final DownloadTask task;
  final String Function(int) bytesToFileSize;
  final String Function(DownloadStatus) getStatusText;

  const _DownloadItem({
    super.key,
    required this.task,
    required this.bytesToFileSize,
    required this.getStatusText,
  });

  @override
  ConsumerState<_DownloadItem> createState() => _DownloadItemState();
}

class _DownloadItemState extends ConsumerState<_DownloadItem> {
  bool _isVerifying = false;

  String? get _activeMirrorLabel {
    final url = widget.task.mirrors.isNotEmpty
        ? widget.task.mirrors.first
        : (widget.task.mirrorUrl?.isNotEmpty == true
            ? widget.task.mirrorUrl!
            : widget.task.link);
    if (url.isEmpty) return null;
    final label = mirrorSourceLabel(url);
    if (label == 'webnovel' && widget.task.link.isNotEmpty) {
      return mirrorSourceLabel(widget.task.link);
    }
    return label;
  }

  Future<void> _triggerVerification() async {
    final task = widget.task;
    if (task.mirrorUrl == null || _isVerifying) return;

    if (mounted) {
      setState(() {
        _isVerifying = true;
      });
    }

    final downloadManager = ref.read(downloadManagerProvider);

    final session = InAppWebViewKeepAlive();
    var backgroundRequested = false;
    final route = MaterialPageRoute<List<String>>(
      builder: (BuildContext context) => Webview(
        url: task.mirrorUrl!,
        keepAlive: session,
        onBackgroundWaiting: () => backgroundRequested = true,
        showOverlay: false,
      ),
    );
    final mirrors = await Navigator.push(context, route);
    await route.completed;

    if (backgroundRequested) {
      await downloadManager.continueMirrorWaiting(task.id, session);
    } else {
      await InAppWebViewController.disposeKeepAlive(session);
    }
    if (mirrors != null && mirrors.isNotEmpty && mounted) {
      await downloadManager.restartDownloadWithMirrors(task.id, mirrors);
    }

    if (mounted) {
      setState(() {
        _isVerifying = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final downloadManager = ref.read(downloadManagerProvider);
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final einkMode = ref.watch(einkModeProvider);
    final reduceAnimations = ref.watch(reduceAnimationsProvider);
    final noMotion = einkMode || reduceAnimations;
    final task = widget.task;
    final statusColor =
        _getStatusColor(task.status, context, einkMode: einkMode);
    final primaryTextColor = einkMode ? Colors.black : scheme.onSurface;
    final mutedTextColor = einkMode ? Colors.black : scheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: einkMode
                      ? Colors.white
                      : statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(einkMode ? 4 : 10),
                  border: einkMode
                      ? Border.all(color: Colors.black, width: 1)
                      : null,
                ),
                child: Center(
                  child: _buildStatusIcon(
                    task.status,
                    context,
                    einkMode: einkMode,
                    noMotion: noMotion,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: primaryTextColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Text(
                          widget.getStatusText(task.status),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: statusColor,
                          ),
                        ),
                        if (_activeMirrorLabel != null) ...[
                          Text(
                            ' · ',
                            style: TextStyle(fontSize: 11, color: mutedTextColor),
                          ),
                          Flexible(
                            child: Text(
                              _activeMirrorLabel!,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: mutedTextColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        if (task.author != null && task.author!.isNotEmpty) ...[
                          Text(
                            ' · ',
                            style: TextStyle(fontSize: 11, color: mutedTextColor),
                          ),
                          Flexible(
                            child: Text(
                              task.author!,
                              style: TextStyle(
                                fontSize: 11,
                                color: mutedTextColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (task.status == DownloadStatus.downloading ||
                  task.status == DownloadStatus.downloadingMirrors ||
                  task.status == DownloadStatus.fetchingMirrors ||
                  task.status == DownloadStatus.queued) ...[
                IconButton(
                  icon: Icon(Icons.pause_rounded, size: 20, color: mutedTextColor),
                  onPressed: () => downloadManager.pauseDownload(task.id),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  tooltip: l10n.pauseDownload,
                ),
                const SizedBox(width: 8),
              ],
              if (task.status == DownloadStatus.paused) ...[
                IconButton(
                  icon: Icon(Icons.play_arrow_rounded,
                      size: 20, color: mutedTextColor),
                  onPressed: () => downloadManager.resumeDownload(task.id),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  tooltip: l10n.resumeDownload,
                ),
                const SizedBox(width: 8),
              ],
              if (task.status == DownloadStatus.failed)
                IconButton(
                  icon: Icon(Icons.close_rounded,
                      size: 20, color: primaryTextColor),
                  onPressed: () => downloadManager.removeDownload(task.id),
                  tooltip: l10n.close,
                ),
              if (task.status != DownloadStatus.completed &&
                  task.status != DownloadStatus.failed)
                IconButton(
                  icon: Icon(Icons.close_rounded, size: 20, color: mutedTextColor),
                  onPressed: () => downloadManager.cancelDownload(task.id),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  tooltip: l10n.cancelDownload,
                ),
            ],
          ),
          if (task.status == DownloadStatus.fetchingMirrors &&
              task.waitingSeconds != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                l10n.downloadQueueWaiting(task.waitingSeconds!),
                style: theme.textTheme.bodySmall?.copyWith(color: statusColor),
              ),
            ),
          const SizedBox(height: 8),
          if (task.status == DownloadStatus.downloading ||
              task.status == DownloadStatus.paused) ...[
            Container(
              decoration: einkMode
                  ? BoxDecoration(
                      border: Border.all(color: Colors.black, width: 1))
                  : null,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(einkMode ? 0 : 6),
                child: LinearProgressIndicator(
                  value: task.progress,
                  minHeight: 6,
                  backgroundColor:
                      einkMode ? Colors.white : scheme.surfaceContainerHighest,
                  color: einkMode ? Colors.black : scheme.primary,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${(task.progress * 100).toStringAsFixed(0)}%',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: einkMode ? Colors.black : scheme.primary,
                  ),
                ),
                Expanded(
                  child: Text(
                    task.totalBytes > 0
                        ? '${widget.bytesToFileSize(task.downloadedBytes)} / ${widget.bytesToFileSize(task.totalBytes)}'
                        : (task.statusLabel ?? ''),
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: mutedTextColor,
                    ),
                  ),
                ),
              ],
            ),
          ] else if (task.status == DownloadStatus.downloadingMirrors ||
              task.status == DownloadStatus.fetchingMirrors ||
              task.status == DownloadStatus.queued ||
              task.status == DownloadStatus.verifying) ...[
            if (noMotion)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: einkMode ? Colors.white : null,
                  border: einkMode
                      ? Border.all(color: Colors.black, width: 1)
                      : null,
                ),
                child: Text(
                  widget.getStatusText(task.status),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: statusColor,
                  ),
                ),
              )
            else
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  minHeight: 6,
                  backgroundColor: scheme.surfaceContainerHighest,
                  color: scheme.primary,
                ),
              ),
          ] else if (task.status == DownloadStatus.failed) ...[
            if (task.errorMessage?.contains('Manual verification required') ==
                true) ...[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: einkMode
                      ? Colors.white
                      : Colors.orange.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(einkMode ? 4 : 8),
                  border: Border.all(
                    color: einkMode
                        ? Colors.black
                        : Colors.orange.withValues(alpha: 0.35),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 15,
                      color: einkMode ? Colors.black : Colors.orange.shade800,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        task.errorMessage ?? 'Manual verification required',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: einkMode ? Colors.black : Colors.orange.shade900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _isVerifying ? null : _triggerVerification,
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            einkMode ? Colors.black : Colors.orange.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        minimumSize: const Size(40, 26),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: (_isVerifying && !noMotion)
                          ? const SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              l10n.downloadVerify,
                              style: const TextStyle(fontSize: 11),
                            ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: einkMode ? Colors.white : scheme.errorContainer,
                  borderRadius: BorderRadius.circular(einkMode ? 4 : 8),
                  border: Border.all(
                    color: einkMode
                        ? Colors.black
                        : scheme.error.withValues(alpha: 0.35),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 15,
                      color: einkMode ? Colors.black : scheme.onErrorContainer,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        task.errorMessage ?? l10n.downloadStatusFailed,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color:
                              einkMode ? Colors.black : scheme.onErrorContainer,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () => downloadManager.retryDownload(task.id),
                      style: FilledButton.styleFrom(
                        backgroundColor: einkMode ? Colors.black : scheme.error,
                        foregroundColor:
                            einkMode ? Colors.white : scheme.onError,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        l10n.retry,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildStatusIcon(
    DownloadStatus status,
    BuildContext context, {
    bool einkMode = false,
    bool noMotion = false,
  }) {
    final color = _getStatusColor(status, context, einkMode: einkMode);
    switch (status) {
      case DownloadStatus.queued:
        return Icon(Icons.schedule_rounded, size: 18, color: color);
      case DownloadStatus.fetchingMirrors:
        if (noMotion) {
          return Icon(Icons.dns_rounded, size: 18, color: color);
        }
        return SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2, color: color),
        );
      case DownloadStatus.downloadingMirrors:
        if (noMotion) {
          return Icon(Icons.sync, size: 18, color: color);
        }
        return SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2, color: color),
        );
      case DownloadStatus.downloading:
        return Icon(Icons.arrow_downward_rounded, size: 18, color: color);
      case DownloadStatus.paused:
        return Icon(Icons.pause_rounded, size: 18, color: color);
      case DownloadStatus.verifying:
        if (noMotion) {
          return Icon(Icons.verified_outlined, size: 18, color: color);
        }
        return SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2, color: color),
        );
      case DownloadStatus.completed:
        return Icon(Icons.check_circle_rounded, size: 18, color: color);
      case DownloadStatus.failed:
        return Icon(Icons.error_rounded, size: 18, color: color);
      case DownloadStatus.cancelled:
        return Icon(Icons.cancel_rounded, size: 18, color: color);
    }
  }

  Color _getStatusColor(
    DownloadStatus status,
    BuildContext context, {
    bool einkMode = false,
  }) {
    if (einkMode) return Colors.black;
    final scheme = Theme.of(context).colorScheme;
    switch (status) {
      case DownloadStatus.queued:
        return Colors.orange.shade700;
      case DownloadStatus.fetchingMirrors:
      case DownloadStatus.downloadingMirrors:
      case DownloadStatus.downloading:
        return scheme.primary;
      case DownloadStatus.paused:
        return Colors.amber.shade800;
      case DownloadStatus.verifying:
        return scheme.tertiary;
      case DownloadStatus.completed:
        return Colors.green.shade700;
      case DownloadStatus.failed:
        return scheme.error;
      case DownloadStatus.cancelled:
        return scheme.onSurfaceVariant;
    }
  }
}
