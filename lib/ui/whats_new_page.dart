// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Project imports:
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/main.dart' show MainScreen;
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/services/search_manager.dart';
import 'package:openlib/services/update_checker.dart';

/// Shown once after an app upgrade (not on first install).
class WhatsNewPage extends ConsumerStatefulWidget {
  const WhatsNewPage(
      {super.key, required this.fromVersion, required this.toVersion});

  final String fromVersion;
  final String toVersion;

  @override
  ConsumerState<WhatsNewPage> createState() => _WhatsNewPageState();
}

class _WhatsNewPageState extends ConsumerState<WhatsNewPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController =
      TabController(length: 2, vsync: this);

  bool _instancesUpdated = false;
  List<String> _changes = const [];
  bool _updating = false;
  String? _releaseNotes;

  @override
  void initState() {
    super.initState();
    _loadReleaseNotes();
  }

  Future<void> _loadReleaseNotes() async {
    final notes = await UpdateCheckerService().fetchReleaseNotes();
    if (mounted) {
      setState(() => _releaseNotes = notes ?? '');
    }
  }

  Future<void> _updateInstances() async {
    setState(() => _updating = true);
    try {
      final result = await InstanceManager().refresh();
      await SearchManager().enableAllProviders();
      if (mounted) {
        setState(() {
          _instancesUpdated = true;
          _changes = result.changes;
        });
      }
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  void _continue() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (context) => const MainScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.upgrade_rounded,
                          size: 34, color: theme.colorScheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l10n.whatsNewTitle(widget.toVersion),
                          style: theme.textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(l10n.whatsNewIntro,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                ],
              ),
            ),
            TabBar(
              controller: _tabController,
              labelColor: theme.colorScheme.primary,
              indicatorColor: theme.colorScheme.primary,
              tabs: [
                Tab(text: l10n.whatsNewTabFeatures),
                Tab(text: l10n.whatsNewTabSources),
              ],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _FeaturesTab(releaseNotes: _releaseNotes ?? ''),
                  _SourcesTab(
                    updated: _instancesUpdated,
                    updating: _updating,
                    changes: _changes,
                    onUpdate: _updateInstances,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: FilledButton(
                onPressed: _continue,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(l10n.whatsNewContinue),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeaturesTab extends ConsumerWidget {
  const _FeaturesTab({required this.releaseNotes});

  final String releaseNotes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    if (releaseNotes.isNotEmpty) {
      return Markdown(
        data: releaseNotes,
        padding: const EdgeInsets.all(20),
        styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
          h2: theme.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
          h3: theme.textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.bold),
          p: theme.textTheme.bodyMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          listBullet: theme.textTheme.bodyMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          a: TextStyle(color: theme.colorScheme.primary),
        ),
      );
    }

    final notes = [
      (Icons.speed_rounded, l10n.whatsNewFeatureSpeed),
      (Icons.source_rounded, l10n.whatsNewFeatureSourceLabels),
      (Icons.image_rounded, l10n.whatsNewFeatureCovers),
    ];

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        for (final (icon, text) in notes)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 22, color: theme.colorScheme.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(text,
                      style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _SourcesTab extends ConsumerWidget {
  const _SourcesTab({
    required this.updated,
    required this.updating,
    required this.changes,
    required this.onUpdate,
  });

  final bool updated;
  final bool updating;
  final List<String> changes;
  final Future<void> Function() onUpdate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(l10n.whatsNewProvidersHint,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 16),
        if (updated) ...[
          Row(
            children: [
              Icon(Icons.check_circle_rounded,
                  color: Colors.green.shade600, size: 20),
              const SizedBox(width: 8),
              Text(l10n.whatsNewInstancesUpdated,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.bold)),
            ],
          ),
          if (changes.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final change in changes)
              Padding(
                padding: const EdgeInsets.only(left: 28, bottom: 4),
                child: Text(change,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ),
          ],
        ] else
          FilledButton.tonalIcon(
            onPressed: updating ? null : () => onUpdate(),
            icon: updating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync_rounded),
            label: Text(l10n.whatsNewUpdateInstances),
          ),
      ],
    );
  }
}
