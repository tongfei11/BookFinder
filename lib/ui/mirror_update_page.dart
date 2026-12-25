// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Project imports:
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/state/state.dart';

/// Dedicated "镜像更新" page showing ONLY the 3 updatable mirror catalogues
/// (Z-Library, Library Genesis, WeLib) and their current mirror addresses
/// without latency, status indicators, or toggle switches.
class MirrorUpdatePage extends ConsumerStatefulWidget {
  const MirrorUpdatePage({super.key});

  @override
  ConsumerState<MirrorUpdatePage> createState() => _MirrorUpdatePageState();
}

class _MirrorUpdatePageState extends ConsumerState<MirrorUpdatePage> {
  bool _refreshing = false;

  static const List<MirrorService> _services = [
    MirrorService.zlibrary,
    MirrorService.libgen,
    MirrorService.welib,
  ];

  static const Map<MirrorService, String> _titles = {
    MirrorService.zlibrary: 'Z-Library',
    MirrorService.libgen: 'Library Genesis',
    MirrorService.welib: 'WeLib',
  };

  Future<void> _refresh() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final errorColor = Theme.of(context).colorScheme.error;
    try {
      final result = await ref.read(instanceManagerProvider).refresh();
      if (!mounted) return;
      ref.read(mirrorStatusRevisionProvider.notifier).state++;
      if (!result.hasMirrorList) {
        messenger.showSnackBar(SnackBar(
          content: Text(l10n.mirrorCatalogUnreachable),
          backgroundColor: errorColor,
        ));
        return;
      }
      messenger.showSnackBar(SnackBar(
        content: Text(
          result.changes.isEmpty
              ? l10n.mirrorListUpToDate
              : l10n.mirrorListUpdatedCount(result.changes.length),
        ),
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final einkMode = ref.watch(einkModeProvider);
    final reduceAnimations = ref.watch(reduceAnimationsProvider);
    final noMotion = einkMode || reduceAnimations;

    return Scaffold(
      appBar: AppBar(
        title: const Text('镜像更新'),
        actions: [
          IconButton(
            key: const Key('mirror-update-refresh-button'),
            icon: (_refreshing && !noMotion)
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
            tooltip: '更新镜像地址',
            onPressed: _refreshing ? null : _refresh,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 28),
          children: [
            for (final service in _services) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
                child: Text(
                  _titles[service] ?? service.name,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              _buildAddressCard(context, l10n, scheme, service, noMotion),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAddressCard(
    BuildContext context,
    AppLocalizations l10n,
    ColorScheme scheme,
    MirrorService service,
    bool noMotion,
  ) {
    final async = ref.watch(serviceInstancesProvider(service));
    return Card(
      clipBehavior: Clip.antiAlias,
      child: async.when(
        skipLoadingOnReload: true,
        skipLoadingOnRefresh: true,
        data: (views) {
          if (views.isEmpty) {
            return ListTile(
              dense: true,
              title: Text(l10n.noMirrorsReported),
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
                ListTile(
                  dense: true,
                  title: Text(
                    views[i].url,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14),
                  ),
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
                : const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
          ),
        ),
        error: (error, _) => ListTile(
          dense: true,
          title: Text(l10n.couldNotLoadMirrors),
          subtitle: Text('$error'),
        ),
      ),
    );
  }
}
