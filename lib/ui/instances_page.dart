// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Project imports:
import 'package:openlib/bookfinder/l10n/localized_errors.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/state/state.dart';
import 'package:openlib/ui/challenge_solver_page.dart';

/// Mirror Test & Nodes management page with per-source speed testing.
class InstancesPage extends ConsumerStatefulWidget {
  const InstancesPage({
    super.key,
    this.initialService,
    this.initialDirectSiteKey,
  });

  /// When supplied, shows only that SLUM-backed service.
  final MirrorService? initialService;

  /// When supplied, shows only that direct site's own group card.
  final String? initialDirectSiteKey;

  @override
  ConsumerState<InstancesPage> createState() => _InstancesPageState();
}

class _InstancesPageState extends ConsumerState<InstancesPage> {
  bool _refreshing = false;
  bool _probingAll = false;
  final Set<MirrorService> _probingServices = {};
  final Set<String> _probingDirect = {};

  @override
  void initState() {
    super.initState();
    ref.read(instanceManagerProvider).isAutoMode().then((auto) {
      if (mounted && auto != ref.read(instanceAutoModeProvider)) {
        ref.read(instanceAutoModeProvider.notifier).state = auto;
      }
    });
  }

  bool get _isFiltered =>
      widget.initialService != null || widget.initialDirectSiteKey != null;

  List<MirrorService> get _serviceOrder {
    const defaults = [
      MirrorService.zlibrary,
      MirrorService.libgen,
      MirrorService.welib,
    ];
    if (widget.initialDirectSiteKey != null) return const [];
    final initial = widget.initialService;
    if (initial != null && defaults.contains(initial)) {
      return [initial];
    }
    return defaults;
  }

  List<({String key, String name, String host})> get _visibleDirectSites {
    if (widget.initialService != null) return const [];
    final key = widget.initialDirectSiteKey;
    if (key != null) {
      return _directSites.where((s) => s.key == key).toList(growable: false);
    }
    return _directSites;
  }

  static const _serviceTitles = {
    MirrorService.libgen: 'Library Genesis',
    MirrorService.zlibrary: 'Z-Library',
    MirrorService.welib: 'WeLib',
  };

  static const _directSites = [
    (key: 'haodoo', name: '好读网 (Haodoo)', host: 'www.haodoo.net'),
    (key: 'kgbook', name: '苦瓜书盘 (KGbook)', host: 'kgbook.com'),
    (key: 'yabook', name: '雅书 (Yabook)', host: 'yabook.blog'),
    (key: 'copymanga', name: 'CopyManga 轻小说', host: 'api.mangacopy.com'),
    (key: 'novelia', name: '轻小说机翻机器人', host: 'n.novelia.cc'),
    (key: 'wenku8', name: '轻小说文库', host: 'wenku8.ywy.moe'),
    (key: 'sfacg', name: 'SF轻小说', host: 'book.sfacg.com'),
    (key: 'linovelib', name: '哔哩轻小说', host: 'www.linovelib.com'),
    (key: 'xbiqugeInfo', name: '新笔趣阁', host: 'www.xbiquge.info'),
    (key: 'd8zw', name: '第八中文网', host: 'www.d8zw.com'),
    (key: 'fsshu', name: '笔趣屋', host: 'www.fsshu.com'),
    (key: 'quanben', name: '全本小说网', host: 'www.quanben.io'),
    (key: 'dingdian888', name: '顶点小说', host: 'www.dingdian888.com'),
    (key: 'sudugu', name: '速读谷', host: 'www.sudugu.cc'),
  ];

  static String _serviceSubtitle(AppLocalizations l10n, MirrorService service) {
    switch (service) {
      case MirrorService.libgen:
        return l10n.mirrorLibgenSubtitle;
      case MirrorService.zlibrary:
        return l10n.mirrorZlibSubtitle;
      case MirrorService.welib:
        return l10n.mirrorWelibSubtitle;
    }
  }

  void _bumpRevision() {
    ref.read(mirrorStatusRevisionProvider.notifier).state++;
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final errorColor = Theme.of(context).colorScheme.error;
    try {
      final result = await ref.read(instanceManagerProvider).refresh();
      await ref.read(instanceManagerProvider).probeDirectSites();
      if (!mounted) return;
      for (final service in _serviceOrder) {
        ref.invalidate(serviceInstancesProvider(service));
      }
      _bumpRevision();
      if (!result.hasMirrorList) {
        messenger.showSnackBar(SnackBar(
          content: Text(l10n.mirrorCatalogUnreachable),
          backgroundColor: errorColor,
        ));
        return;
      }
      messenger.showSnackBar(SnackBar(
        content: Text(result.changes.isEmpty
            ? l10n.mirrorListUpToDate
            : l10n.mirrorListUpdatedCount(result.changes.length)),
        duration: const Duration(seconds: 2),
      ));
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(
        content: Text(l10n.refreshFailed('$e')),
        backgroundColor: errorColor,
      ));
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _probeAll() async {
    if (_probingAll) return;
    setState(() => _probingAll = true);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final errorColor = Theme.of(context).colorScheme.error;

    try {
      final manager = ref.read(instanceManagerProvider);
      final serviceBatchesFuture = Future.wait([
        for (final service in _serviceOrder) manager.probeService(service),
      ]);
      final directBatchFuture = manager.probeDirectSites();
      final batches = await serviceBatchesFuture;
      final directBatch = await directBatchFuture;
      if (!mounted) return;

      var total = 0;
      var reachable = 0;
      for (final batch in batches) {
        total += batch.length;
        for (final res in batch.values) {
          if (res.reachable) reachable++;
        }
      }
      total += directBatch.length;
      for (final res in directBatch.values) {
        if (res.reachable) reachable++;
      }

      for (final service in _serviceOrder) {
        ref.invalidate(serviceInstancesProvider(service));
      }
      _bumpRevision();

      messenger.showSnackBar(SnackBar(
        content: Text(l10n.probeSummary(reachable, total)),
        duration: const Duration(seconds: 3),
      ));
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(
        content: Text(l10n.testingFailed('$e')),
        backgroundColor: errorColor,
      ));
    } finally {
      if (mounted) setState(() => _probingAll = false);
    }
  }

  Future<void> _probeSingleService(MirrorService service) async {
    if (_probingServices.contains(service)) return;
    setState(() => _probingServices.add(service));
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final errorColor = Theme.of(context).colorScheme.error;

    try {
      final batch =
          await ref.read(instanceManagerProvider).probeService(service);
      if (!mounted) return;
      ref.invalidate(serviceInstancesProvider(service));
      _bumpRevision();
      final reachable = batch.values.where((res) => res.reachable).length;
      messenger.showSnackBar(SnackBar(
        content: Text(
          '${_serviceTitles[service] ?? service.name} · '
          '${l10n.probeSummary(reachable, batch.length)}',
        ),
        duration: const Duration(seconds: 2),
      ));
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(
        content: Text(l10n.testingFailed('$e')),
        backgroundColor: errorColor,
      ));
    } finally {
      if (mounted) setState(() => _probingServices.remove(service));
    }
  }

  Future<void> _probeSingleDirect(String key, String name) async {
    if (_probingDirect.contains(key)) return;
    setState(() => _probingDirect.add(key));
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final errorColor = Theme.of(context).colorScheme.error;

    try {
      final result =
          await ref.read(instanceManagerProvider).probeDirectSite(key);
      if (!mounted) return;
      _bumpRevision();
      messenger.showSnackBar(SnackBar(
        content: Text(
          '$name · ${result.reachable ? l10n.probeLocalReachable : l10n.mirrorStatusRestricted}'
          '${result.latencyMs != null && result.latencyMs! > 0 ? ' · ${result.latencyMs}ms' : ''}',
        ),
        duration: const Duration(seconds: 2),
      ));
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(
        content: Text(l10n.testingFailed('$e')),
        backgroundColor: errorColor,
      ));
    } finally {
      if (mounted) setState(() => _probingDirect.remove(key));
    }
  }

  Future<void> _openManualVerify(
    MirrorService service,
    InstanceView view,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final targetUrl = view.effectiveUrl;
    final solved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ChallengeSolverPage(url: targetUrl),
      ),
    );
    if (!mounted || solved != true) return;

    ref.read(instanceManagerProvider).markManualVerified(
          service,
          view.url,
          finalOrigin: targetUrl,
        );
    ref.invalidate(serviceInstancesProvider(service));
    _bumpRevision();
    messenger.showSnackBar(SnackBar(
      content: Text(l10n.manualVerifySuccess),
      duration: const Duration(seconds: 2),
    ));
  }

  Future<void> _showAddCustomMirrorDialog(MirrorService service) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final errorColor = Theme.of(context).colorScheme.error;
    final controller = TextEditingController();

    final submittedUrl = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        String? validationError;
        return StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: Text(l10n.addServiceMirror(
                _serviceTitles[service] ?? service.name)),
            content: TextField(
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: l10n.urlLabel,
                hintText: l10n.customMirrorUrlHint,
                errorText: validationError,
              ),
              onSubmitted: (val) {
                final normalized = normalizeCustomMirrorUrl(val);
                if (normalized == null) {
                  setDialogState(() => validationError = l10n.enterValidUrl);
                } else {
                  Navigator.pop(dialogContext, normalized);
                }
              },
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: () {
                  final normalized = normalizeCustomMirrorUrl(controller.text);
                  if (normalized == null) {
                    setDialogState(
                        () => validationError = l10n.enterValidUrl);
                  } else {
                    Navigator.pop(dialogContext, normalized);
                  }
                },
                child: Text(l10n.add),
              ),
            ],
          ),
        );
      },
    );
    controller.dispose();

    if (submittedUrl == null || !mounted) return;
    final manager = ref.read(instanceManagerProvider);
    final added = await manager.addCustomMirror(service, submittedUrl);
    if (added == null) {
      messenger.showSnackBar(SnackBar(
        content: Text(l10n.enterValidUrl),
        backgroundColor: errorColor,
      ));
      return;
    }

    await manager.probeService(service);
    if (!mounted) return;
    ref.invalidate(serviceInstancesProvider(service));
    _bumpRevision();

    messenger.showSnackBar(SnackBar(
      content: Text(l10n.mirrorAlreadyExists),
      duration: const Duration(seconds: 2),
    ));
  }

  Future<void> _confirmDeleteCustomMirror(
    MirrorService service,
    InstanceView view,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.deleteMirror),
        content: Text(l10n.deleteMirrorConfirm(view.host)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    await ref
        .read(instanceManagerProvider)
        .removeCustomMirror(service, view.host);
    if (!mounted) return;
    ref.invalidate(serviceInstancesProvider(service));
    _bumpRevision();

    messenger.showSnackBar(SnackBar(
      content: Text(l10n.mirrorDeleted),
      duration: const Duration(seconds: 2),
    ));
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(mirrorStatusRevisionProvider);
    final manager = ref.watch(instanceManagerProvider);
    final autoMode = ref.watch(instanceAutoModeProvider);
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final einkMode = ref.watch(einkModeProvider);
    final reduceAnimations = ref.watch(reduceAnimationsProvider);
    final noMotion = einkMode || reduceAnimations;
    final anyProbing = _probingAll || manager.isAnyProbing;

    return Scaffold(
      appBar: AppBar(
        title: const Text('镜像测速'),
        actions: [
          IconButton(
            key: const Key('run-speed-test-button'),
            icon: (anyProbing && !noMotion)
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.speed_rounded),
            tooltip: l10n.probeMirrorsTooltip,
            onPressed: anyProbing ? null : _probeAll,
          ),
          IconButton(
            key: const Key('refresh-mirrors-button'),
            icon: (_refreshing && !noMotion)
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
            tooltip: l10n.reloadHealthData,
            onPressed: _refreshing ? null : _refresh,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 32),
          children: [
            if (_serviceOrder.isNotEmpty) _buildModeCard(l10n, autoMode),
            for (final service in _serviceOrder) ...[
              _sectionHeader(
                context,
                l10n,
                service,
                noMotion: noMotion,
                serviceProbing: _probingServices.contains(service) ||
                    _probingAll ||
                    manager.isProbingService(service),
              ),
              _serviceCard(
                context,
                l10n,
                service,
                autoMode,
                noMotion: noMotion,
                serviceProbing: _probingServices.contains(service) ||
                    _probingAll ||
                    manager.isProbingService(service),
              ),
            ],
            for (final site in _visibleDirectSites)
              _singleDirectSiteSection(
                context,
                l10n,
                manager,
                site,
                noMotion: noMotion,
              ),
            if (!_isFiltered)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 14, 4, 16),
                child: Text(
                  l10n.mirrorFooterNote,
                  style: theme.textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildModeCard(AppLocalizations l10n, bool autoMode) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: SwitchListTile(
        dense: true,
        value: autoMode,
        onChanged: (value) async {
          await ref.read(instanceManagerProvider).setAutoMode(value);
          ref.read(instanceAutoModeProvider.notifier).state = value;
          for (final service in _serviceOrder) {
            ref.invalidate(serviceInstancesProvider(service));
          }
          _bumpRevision();
        },
        title: Text(l10n.automaticMirrorOrder),
        subtitle: Text(autoMode
            ? l10n.automaticMirrorOrderSubtitle
            : l10n.manualMirrorOrderSubtitle),
        secondary: Icon(autoMode ? Icons.auto_awesome : Icons.touch_app),
      ),
    );
  }

  Widget _sectionHeader(
    BuildContext context,
    AppLocalizations l10n,
    MirrorService service, {
    required bool noMotion,
    required bool serviceProbing,
  }) {
    final title = _serviceTitles[service] ?? service.name;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 0, 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                Text(
                  _serviceSubtitle(l10n, service),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          IconButton(
            key: Key('instances-probe-${service.name}'),
            icon: serviceProbing
                ? (noMotion
                    ? const Icon(Icons.hourglass_empty, size: 20)
                    : const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ))
                : const Icon(Icons.speed_rounded, size: 21),
            tooltip: l10n.probeSingleSourceTooltip(title),
            onPressed:
                serviceProbing ? null : () => _probeSingleService(service),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline, size: 21),
            tooltip: l10n.addServiceMirror(title),
            onPressed: () => _showAddCustomMirrorDialog(service),
          ),
        ],
      ),
    );
  }

  Widget _serviceCard(
    BuildContext context,
    AppLocalizations l10n,
    MirrorService service,
    bool autoMode, {
    required bool noMotion,
    required bool serviceProbing,
  }) {
    final async = ref.watch(serviceInstancesProvider(service));
    final scheme = Theme.of(context).colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: async.when(
        data: (views) {
          if (views.isEmpty) {
            return ListTile(
              dense: true,
              leading: const Icon(Icons.cloud_off),
              title: Text(l10n.noMirrorsReported),
              subtitle: Text(l10n.noMirrorsReportedSubtitle),
              trailing: IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: _refresh,
              ),
            );
          }
          return Column(
            children: [
              for (var i = 0; i < views.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    indent: 16,
                    endIndent: 16,
                    color: scheme.outlineVariant,
                  ),
                _mirrorTile(
                  context,
                  l10n,
                  service,
                  views[i],
                  i,
                  views.length,
                  autoMode,
                  serviceProbing: serviceProbing,
                ),
              ],
            ],
          );
        },
        loading: () => Padding(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: noMotion
                ? Text(l10n.loading)
                : const CircularProgressIndicator(),
          ),
        ),
        error: (error, _) => ListTile(
          dense: true,
          leading: const Icon(Icons.error_outline),
          title: Text(l10n.couldNotLoadMirrors),
          subtitle: Text('$error'),
        ),
      ),
    );
  }

  Widget _singleDirectSiteSection(
    BuildContext context,
    AppLocalizations l10n,
    InstanceManager manager,
    ({String key, String name, String host}) site, {
    required bool noMotion,
  }) {
    final urls = manager.effectiveDirectSiteUrls(site.key);
    final isOverridden = manager.hasDirectSiteOverride(site.key);
    final probing = _probingDirect.contains(site.key) ||
        _probingAll ||
        manager.isProbingDirect(site.key);
    final scheme = Theme.of(context).colorScheme;

    Widget buildRow(String url, {required bool isCustom}) {
      final host = Uri.tryParse(url)?.host ?? url;
      final hostLabel = isCustom ? '$host (自定义)' : host;
      final probe = urls.length > 1
          ? manager.directPoolProbeResultFor(site.key, url)
          : manager.directProbeResultFor(site.key);
      final Icon icon;
      final String subtitle;
      if (probe == null) {
        icon = Icon(
          probing ? Icons.schedule : Icons.help_outline,
          color: Colors.grey,
        );
        subtitle = probing
            ? '${l10n.mirrorStatusProbing} · $hostLabel'
            : l10n.directSiteUntested(hostLabel);
      } else if (probe.reachable) {
        icon = const Icon(Icons.check_circle, color: Colors.green);
        subtitle = probe.latencyMs != null && probe.latencyMs! > 0
            ? l10n.directSiteReachable(hostLabel, probe.latencyMs!)
            : '${l10n.probeLocalReachable} · $hostLabel';
      } else if (probe.needsChallenge) {
        icon = const Icon(Icons.verified_user_outlined, color: Colors.blue);
        subtitle = '${l10n.probeChallengeSolvable} · $hostLabel';
      } else {
        icon = const Icon(Icons.error_outline, color: Colors.redAccent);
        subtitle = l10n.directSiteUnreachable(hostLabel);
      }
      return ListTile(
        dense: true,
        leading: icon,
        title: Text(host),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        onTap: () => _editDirectSiteDomain(site.key, site.name),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 0, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  site.name,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ),
              IconButton(
                key: Key('instances-probe-${site.key}'),
                icon: probing
                    ? (noMotion
                        ? const Icon(Icons.hourglass_empty, size: 18)
                        : const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ))
                    : const Icon(Icons.speed_rounded, size: 20),
                tooltip: l10n.probeSingleSourceTooltip(site.name),
                onPressed: probing
                    ? null
                    : () => _probeSingleDirect(site.key, site.name),
              ),
              IconButton(
                key: Key('instances-edit-domain-${site.key}'),
                icon: const Icon(Icons.edit_outlined, size: 18),
                tooltip: '修改域名',
                onPressed: () => _editDirectSiteDomain(site.key, site.name),
              ),
            ],
          ),
        ),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < urls.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    indent: 16,
                    endIndent: 16,
                    color: scheme.outlineVariant,
                  ),
                buildRow(urls[i], isCustom: isOverridden && i == 0),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _directSourcesHeader(BuildContext context, AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
      child: Text(
        l10n.directSourcesSection,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
      ),
    );
  }

  Future<void> _editDirectSiteDomain(String siteKey, String siteName) async {
    final manager = ref.read(instanceManagerProvider);
    final defaultUrl = InstanceManager.directSiteUrls[siteKey] ?? '';
    final controller = TextEditingController(
      text: manager.effectiveDirectSiteUrl(siteKey),
    );
    final saved = await showDialog<String?>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('配置 $siteName 域名'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: Key('direct-domain-input-$siteKey'),
              controller: controller,
              decoration: InputDecoration(
                labelText: '站点域名 / URL',
                hintText: defaultUrl,
                isDense: true,
              ),
              autofocus: true,
            ),
            const SizedBox(height: 8),
            Text(
              '默认：$defaultUrl',
              style: Theme.of(dialogContext).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          if (manager.hasDirectSiteOverride(siteKey))
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(''),
              child: const Text('恢复默认'),
            ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(null),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (saved == null) return;
    final result = await manager.setDirectSiteOverride(siteKey, saved);
    if (!mounted) return;
    if (result == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('域名格式无效，请输入有效的 http/https 地址')),
      );
      return;
    }
    _bumpRevision();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved.isEmpty ? '已恢复 $siteName 默认域名' : '$siteName 域名已更新为 $result',
        ),
      ),
    );
  }

  Widget _directSourcesCard(
    BuildContext context,
    AppLocalizations l10n, {
    required bool noMotion,
  }) {
    ref.watch(mirrorStatusRevisionProvider);
    final manager = ref.watch(instanceManagerProvider);
    final scheme = Theme.of(context).colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < _directSites.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 16,
                endIndent: 16,
                color: scheme.outlineVariant,
              ),
            Builder(builder: (context) {
              final site = _directSites[i];
              final activeHost = manager.effectiveDirectSiteHost(site.key);
              final isOverridden = manager.hasDirectSiteOverride(site.key);
              final hostLabel =
                  isOverridden ? '$activeHost (自定义)' : activeHost;
              final probe = manager.directProbeResultFor(site.key);
              final probing = _probingDirect.contains(site.key) ||
                  _probingAll ||
                  manager.isProbingDirect(site.key);
              final Icon icon;
              final String subtitle;
              if (probe == null) {
                icon = Icon(
                  probing ? Icons.schedule : Icons.help_outline,
                  color: Colors.grey,
                );
                subtitle = probing
                    ? '${l10n.mirrorStatusProbing} · $hostLabel'
                    : l10n.directSiteUntested(hostLabel);
              } else if (probe.reachable) {
                icon = const Icon(Icons.check_circle, color: Colors.green);
                subtitle = probe.latencyMs != null && probe.latencyMs! > 0
                    ? l10n.directSiteReachable(hostLabel, probe.latencyMs!)
                    : '${l10n.probeLocalReachable} · $hostLabel';
              } else if (probe.needsChallenge) {
                icon = const Icon(Icons.verified_user_outlined,
                    color: Colors.blue);
                subtitle = '${l10n.probeChallengeSolvable} · $hostLabel';
              } else {
                icon = const Icon(Icons.error_outline, color: Colors.redAccent);
                subtitle = l10n.directSiteUnreachable(hostLabel);
              }

              return ListTile(
                dense: true,
                leading: icon,
                title: Text(site.name),
                subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
                onTap: () => _editDirectSiteDomain(site.key, site.name),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: Key('instances-edit-domain-${site.key}'),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      tooltip: '修改域名',
                      onPressed: () =>
                          _editDirectSiteDomain(site.key, site.name),
                    ),
                    IconButton(
                      key: Key('instances-probe-${site.key}'),
                      icon: probing
                          ? (noMotion
                              ? const Icon(Icons.hourglass_empty, size: 18)
                              : const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ))
                          : const Icon(Icons.speed_rounded, size: 20),
                      tooltip: l10n.probeSingleSourceTooltip(site.name),
                      onPressed: probing
                          ? null
                          : () => _probeSingleDirect(site.key, site.name),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _mirrorTile(
    BuildContext context,
    AppLocalizations l10n,
    MirrorService service,
    InstanceView view,
    int index,
    int total,
    bool autoMode, {
    required bool serviceProbing,
  }) {
    final site = view.site;
    final down = view.isDown;
    final probe = view.probeResult;
    final protectionText = LocalizedErrors.protectionLabel(l10n, site.protection);
    final effectiveHost = probe?.reachable == true && probe?.finalOrigin != null
        ? Uri.tryParse(probe!.finalOrigin!)?.host
        : null;

    final metaParts = <String>[
      if (view.isCustom) l10n.customPinnedBadge,
      if (probe?.reachable == true)
        l10n.probeLocalReachable
      else if (view.needsChallenge)
        l10n.probeChallengeSolvable
      else if (view.isFirewallBlocked)
        l10n.probeFirewall517
      else if (probe == null && !down && !view.isCustom) ...[
        serviceProbing
            ? l10n.mirrorStatusProbing
            : l10n.mirrorStatusUntested,
        if (site.status != SlumStatus.unknown)
          LocalizedErrors.slumStatusLabel(l10n, site.status),
        if (protectionText.isNotEmpty) protectionText,
      ] else ...[
        LocalizedErrors.slumStatusLabel(l10n, site.status),
        if (protectionText.isNotEmpty) protectionText,
      ],
      if (probe?.reachable == true &&
          probe!.latencyMs != null &&
          probe.latencyMs! > 0)
        '${probe.latencyMs}ms',
      if (effectiveHost != null &&
          effectiveHost.toLowerCase() != site.host.toLowerCase())
        '-> $effectiveHost',
      if (view.isCircuitOpen) l10n.circuitTrippedBadge,
      if (view.isLocallyUnreachable) l10n.locallyUnreachableBadge,
      if (down) l10n.reportedDownNeverContacted,
    ];

    return Opacity(
      opacity: down ? 0.55 : 1,
      child: ListTile(
        dense: true,
        onTap: down ? null : () => _openManualVerify(service, view),
        leading: _statusDot(view, serviceProbing: serviceProbing),
        title: Text(
          site.host,
          style: TextStyle(
            fontWeight: view.isCustom ? FontWeight.bold : FontWeight.normal,
            decoration: down ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Text(
          metaParts.join(' · '),
          style: const TextStyle(fontSize: 12),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!down &&
                (view.needsChallenge ||
                    view.isFirewallBlocked ||
                    site.status == SlumStatus.protected))
              IconButton(
                icon: const Icon(Icons.open_in_browser_outlined, size: 20),
                tooltip: l10n.manualVerifyMirrorTooltip,
                onPressed: () => _openManualVerify(service, view),
              ),
            if (view.isCustom)
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 20),
                tooltip: l10n.deleteMirrorTooltip,
                onPressed: () => _confirmDeleteCustomMirror(service, view),
              ),
            if (!autoMode) ...[
              IconButton(
                icon: const Icon(Icons.keyboard_arrow_up),
                iconSize: 20,
                tooltip: l10n.moveUp,
                onPressed: index == 0
                    ? null
                    : () async {
                        await ref
                            .read(instanceManagerProvider)
                            .move(service, site.host, -1);
                        ref.invalidate(serviceInstancesProvider(service));
                        _bumpRevision();
                      },
              ),
              IconButton(
                icon: const Icon(Icons.keyboard_arrow_down),
                iconSize: 20,
                tooltip: l10n.moveDown,
                onPressed: index == total - 1
                    ? null
                    : () async {
                        await ref
                            .read(instanceManagerProvider)
                            .move(service, site.host, 1);
                        ref.invalidate(serviceInstancesProvider(service));
                        _bumpRevision();
                      },
              ),
            ],
            Switch(
              value: view.enabled && !down,
              onChanged: down
                  ? null
                  : (value) async {
                      await ref
                          .read(instanceManagerProvider)
                          .setEnabled(service, site.host, value);
                      ref.invalidate(serviceInstancesProvider(service));
                      _bumpRevision();
                    },
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusDot(InstanceView view, {required bool serviceProbing}) {
    if (view.isCustom) {
      return const Icon(Icons.push_pin, color: Colors.blue);
    }
    if (view.isDown) {
      return const Icon(Icons.cancel, color: Colors.red);
    }
    if (view.isCircuitOpen || view.isLocallyUnreachable) {
      return const Icon(Icons.block, color: Colors.redAccent);
    }
    if (view.probeResult?.reachable == true) {
      return const Icon(Icons.check_circle, color: Colors.green);
    }
    if (view.needsChallenge) {
      return const Icon(Icons.verified_user_outlined, color: Colors.blue);
    }
    if (view.isFirewallBlocked) {
      return const Icon(Icons.warning_amber_rounded, color: Colors.orange);
    }
    if (view.probeResult == null) {
      return Icon(
        serviceProbing ? Icons.schedule : Icons.help_outline,
        color: Colors.grey,
      );
    }
    final (color, icon) = switch (view.site.status) {
      SlumStatus.up => (Colors.green, Icons.check_circle),
      SlumStatus.degraded => (Colors.orange, Icons.error_outline),
      SlumStatus.protected => (Colors.blue, Icons.shield),
      SlumStatus.down => (Colors.red, Icons.cancel),
      SlumStatus.unknown => (Colors.grey, Icons.help_outline),
    };
    return Icon(icon, color: color);
  }
}
