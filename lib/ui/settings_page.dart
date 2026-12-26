// Dart imports:
import 'dart:io';

// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';

// Project imports:
import 'package:openlib/bookfinder/account/zlib_login_page.dart';
import 'package:openlib/bookfinder/display/display_settings.dart';
import 'package:openlib/bookfinder/mirrors/provider_mirror_summary.dart';
import 'package:openlib/bookfinder/network/network_config.dart';
import 'package:openlib/bookfinder/network/network_settings_page.dart';
import 'package:openlib/bookfinder/platform/android_platform_bridge.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/download_manager.dart';
import 'package:openlib/services/files.dart';
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/services/platform_utils.dart';
import 'package:openlib/services/search_manager.dart';
import 'package:openlib/services/webview_challenge_solver.dart';
import 'package:openlib/state/state.dart'
    show
        backgroundVerificationProvider,
        deviceTotalRamBytesProvider,
        einkHideCoversProvider,
        einkModeProvider,
        instanceManagerProvider,
        localeOverrideProvider,
        lowSpecModeProvider,
        mirrorStatusRevisionProvider,
        libraryBooksProvider,
        myLibraryProvider,
        providerMirrorSummaryProvider,
        reduceAnimationsProvider,
        searchProviderToggles,
        serviceInstancesProvider,
        showManualDownloadButtonProvider,
        themeModeProvider,
        zlibCredentialsProvider,
        zlibQuotaProvider;
import 'package:openlib/ui/about_page.dart';
import 'package:openlib/ui/components/reader_app_setting.dart';
import 'package:openlib/ui/components/snack_bar_widget.dart';
import 'package:openlib/ui/instances_page.dart';
import 'package:openlib/ui/mirror_update_page.dart';

// Scans a directory for book files (epub, pdf) and imports them to the library database
Future<void> scanAndImportBooks(
    String directoryPath, MyLibraryDb database, WidgetRef ref) async {
  if (directoryPath.isEmpty || directoryPath.startsWith('content://')) {
    return;
  }
  try {
    final directory = Directory(directoryPath);
    if (!await directory.exists()) return;

    final files = directory.listSync(recursive: false);
    int importedCount = 0;

    for (var entity in files) {
      if (entity is File) {
        final fileName = entity.path.split('/').last;
        final extension = fileName.split('.').last.toLowerCase();

        if (extension == 'epub' || extension == 'pdf') {
          final parts = fileName.split('.');
          if (parts.length >= 2) {
            final md5 = parts.sublist(0, parts.length - 1).join('.');
            final exists = await database.checkIdExists(md5);
            if (!exists) {
              final book = MyBook(
                id: md5,
                title: md5,
                author: "Unknown",
                thumbnail: "",
                link: "",
                publisher: "",
                info: "",
                description: "",
                format: extension,
              );
              await database.insert(book);
              importedCount++;
            }
          }
        }
      }
    }

    if (importedCount > 0) {
      // ignore: unused_result
      ref.refresh(myLibraryProvider);
    }
  } catch (_) {}
}

Future<bool> requestStoragePermission({bool allowManageExternal = false}) async {
  if (PlatformUtils.isDesktop || !Platform.isAndroid) return true;

  final sdkInt = await AndroidPlatformBridge.getAndroidSdkInt();
  if (sdkInt != null && sdkInt >= 30) {
    if (!allowManageExternal) return true;
    if (await Permission.manageExternalStorage.isGranted) return true;
    final result = await Permission.manageExternalStorage.request();
    return result.isGranted;
  }

  if (await Permission.storage.isGranted) return true;
  final result = await Permission.storage.request();
  if (result.isPermanentlyDenied) {
    await openAppSettings();
  }
  return result.isGranted;
}

class _SettingsGroupCard extends StatelessWidget {
  const _SettingsGroupCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        items.add(Divider(
          height: 1,
          indent: 16,
          endIndent: 16,
          color: scheme.outlineVariant,
        ));
      }
      items.add(children[i]);
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: items,
      ),
    );
  }
}

class _SettingsSectionLabel extends StatelessWidget {
  const _SettingsSectionLabel(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEink = theme.colorScheme.primary == Colors.black &&
        theme.scaffoldBackgroundColor == Colors.white;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.bold,
          color: isEink ? Colors.black : theme.colorScheme.primary,
        ),
      ),
    );
  }
}

const List<({SearchProviderId id, String title, String group, List<String> tags})>
    _allSourceEntries = [
  (id: SearchProviderId.zlibrary, title: 'Z-Library', group: '通用书库', tags: []),
  (id: SearchProviderId.libgen, title: 'LibGen', group: '通用书库', tags: []),
  (id: SearchProviderId.haodoo, title: '好读网', group: '通用书库', tags: ['繁体']),
  (id: SearchProviderId.kgbook, title: '苦瓜书盘', group: '通用书库', tags: []),
  (id: SearchProviderId.welib, title: 'WeLib', group: '通用书库', tags: ['需验证']),
  (id: SearchProviderId.yabook, title: '雅书', group: '通用书库', tags: ['网盘']),
  (id: SearchProviderId.wenku8, title: '轻小说文库', group: '轻小说', tags: ['插图EPUB']),
  (id: SearchProviderId.copymanga, title: 'CopyManga 轻小说', group: '轻小说', tags: ['分章']),
  (id: SearchProviderId.sfacg, title: 'SF轻小说', group: '轻小说', tags: ['分章']),
  (id: SearchProviderId.novelia, title: '轻小说机翻机器人', group: '轻小说', tags: ['EPUB', '机翻']),
  (id: SearchProviderId.linovelib, title: '哔哩轻小说', group: '轻小说', tags: ['可能验证', '分章']),
  (id: SearchProviderId.ixdzs8, title: '爱下电子书', group: '网文', tags: ['搜索需验证', 'TXT']),
  (id: SearchProviderId.xbiqugeInfo, title: '笔趣阁', group: '网文', tags: ['多镜像', '分章']),
  (id: SearchProviderId.quanben, title: '全本小说网', group: '网文', tags: ['完本', '分章']),
  (id: SearchProviderId.dingdian888, title: '顶点小说', group: '网文', tags: ['分章']),
  (id: SearchProviderId.sudugu, title: '速读谷', group: '网文', tags: ['分章']),
  (id: SearchProviderId.shuhaige, title: '书海阁', group: '网文', tags: ['分章']),
];

/// Zero-scroll level-1 Settings page showing only enabled source cards.
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  final Set<SearchProviderId> _probingSources = {};

  Future<void> _openMirrorTestPage({
    MirrorService? initialService,
    String? initialDirectSiteKey,
  }) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => InstancesPage(
          initialService: initialService,
          initialDirectSiteKey: initialDirectSiteKey,
        ),
      ),
    );
    if (!mounted) return;
    ref.read(mirrorStatusRevisionProvider.notifier).state++;
  }

  Future<void> _openZlibAccount() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ZlibraryLoginPage()),
    );
    if (!mounted) return;
    ref.invalidate(zlibCredentialsProvider);
    ref.read(zlibQuotaProvider.notifier).refresh().catchError((_) => null);
  }

  Future<void> _probeSource(SearchProviderId id) async {
    if (_probingSources.contains(id)) return;
    setState(() => _probingSources.add(id));
    try {
      final manager = ref.read(instanceManagerProvider);
      switch (id) {
        case SearchProviderId.zlibrary:
          await manager.probeService(MirrorService.zlibrary);
          if (mounted) ref.invalidate(serviceInstancesProvider(MirrorService.zlibrary));
          break;
        case SearchProviderId.libgen:
          await manager.probeService(MirrorService.libgen);
          if (mounted) ref.invalidate(serviceInstancesProvider(MirrorService.libgen));
          break;
        case SearchProviderId.haodoo:
          await manager.probeDirectSite('haodoo');
          break;
        case SearchProviderId.kgbook:
          await manager.probeDirectSite('kgbook');
          break;
        case SearchProviderId.ixdzs8:
          await manager.probeDirectSite('ixdzs8');
          break;
        case SearchProviderId.yabook:
          await manager.probeDirectSite('yabook');
          break;
        case SearchProviderId.welib:
          await manager.probeService(MirrorService.welib);
          if (mounted) ref.invalidate(serviceInstancesProvider(MirrorService.welib));
          break;
        case SearchProviderId.copymanga:
        case SearchProviderId.novelia:
        case SearchProviderId.wenku8:
        case SearchProviderId.sfacg:
        case SearchProviderId.linovelib:
        case SearchProviderId.xbiqugeInfo:
        case SearchProviderId.quanben:
        case SearchProviderId.dingdian888:
        case SearchProviderId.sudugu:
        case SearchProviderId.shuhaige:
          await manager.probeDirectSite(id.name);
          break;
      }
      if (mounted) {
        ref.read(mirrorStatusRevisionProvider.notifier).state++;
      }
    } catch (e) {
      if (mounted) {
        showSnackBar(
          context: context,
          message: AppLocalizations.of(context).testingFailed('$e'),
        );
      }
    } finally {
      if (mounted) setState(() => _probingSources.remove(id));
    }
  }

  Future<void> _toggleSource(
    SearchProviderId id,
    bool enabled,
    Set<SearchProviderId> enabledIds,
  ) async {
    final l10n = AppLocalizations.of(context);
    if (!enabled && enabledIds.length == 1) {
      showSnackBar(context: context, message: l10n.atLeastOneSource);
      return;
    }
    await SearchManager().setProviderEnabled(id, enabled);
    // ignore: unused_result
    ref.refresh(searchProviderToggles);
  }

  String _themeSummary(AppLocalizations l10n, ThemeMode mode, bool einkMode) {
    if (einkMode) return l10n.einkModeTitle;
    return switch (mode) {
      ThemeMode.system => l10n.followSystem,
      ThemeMode.light => l10n.lightTheme,
      ThemeMode.dark => l10n.darkTheme,
    };
  }

  String _localeLabel(AppLocalizations l10n, Locale? locale) {
    if (locale == null) return l10n.systemLanguage;
    return switch (locale.languageCode) {
      'zh' => '简体中文',
      'en' => 'English',
      'de' => 'Deutsch',
      'fr' => 'Français',
      'es' => 'Español',
      'ru' => 'Русский',
      _ => locale.languageCode,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final einkMode = ref.watch(einkModeProvider);
    final themeMode = ref.watch(themeModeProvider);
    final localeOverride = ref.watch(localeOverrideProvider);
    final enabledIds = ref.watch(searchProviderToggles).valueOrNull ??
        SearchManager.defaultEnabledProviders;

    final enabledSources = _allSourceEntries
        .where((e) => enabledIds.contains(e.id))
        .toList(growable: false);
    // Exclude ixdzs8 from the top latency cards (automated probes hit 403);
    // it remains toggleable inside SourceManagementPage.
    final cardSources = enabledSources
        .where((e) => e.id != SearchProviderId.ixdzs8)
        .toList(growable: false);

    Widget buildCard(({SearchProviderId id, String title, String group, List<String> tags}) item) {
      return _SourceSquareCard(
        providerId: item.id,
        title: item.title,
        enabled: true,
        editing: false,
        probing: _probingSources.contains(item.id),
        onTapCard: () {
          switch (item.id) {
            case SearchProviderId.zlibrary:
              _openMirrorTestPage(initialService: MirrorService.zlibrary);
              break;
            case SearchProviderId.libgen:
              _openMirrorTestPage(initialService: MirrorService.libgen);
              break;
            case SearchProviderId.welib:
              _openMirrorTestPage(initialService: MirrorService.welib);
              break;
            case SearchProviderId.ixdzs8:
              // Ixdzs8 returns HTTP 403 on automated probes; open source manager.
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SourceManagementPage()),
              );
              break;
            case SearchProviderId.haodoo:
            case SearchProviderId.kgbook:
            case SearchProviderId.yabook:
            case SearchProviderId.copymanga:
            case SearchProviderId.novelia:
            case SearchProviderId.wenku8:
            case SearchProviderId.sfacg:
            case SearchProviderId.linovelib:
            case SearchProviderId.xbiqugeInfo:
            case SearchProviderId.quanben:
            case SearchProviderId.dingdian888:
            case SearchProviderId.sudugu:
            case SearchProviderId.shuhaige:
              _openMirrorTestPage(initialDirectSiteKey: item.id.name);
              break;
          }
        },
        onProbe: () => _probeSource(item.id),
        onToggle: (on) => _toggleSource(item.id, on, enabledIds),
        onOpenZlibAccount:
            item.id == SearchProviderId.zlibrary ? _openZlibAccount : null,
      );
    }

    final gridRows = <Widget>[];
    for (var i = 0; i < cardSources.length; i += 2) {
      if (i > 0) gridRows.add(const SizedBox(height: 8));
      final left = cardSources[i];
      final right =
          i + 1 < cardSources.length ? cardSources[i + 1] : null;
      gridRows.add(Row(
        children: [
          Expanded(child: buildCard(left)),
          const SizedBox(width: 8),
          Expanded(
            child: right != null ? buildCard(right) : const SizedBox.shrink(),
          ),
        ],
      ));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.settingsTitle,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TextButton.icon(
                key: const Key('mirror-update-button'),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const MirrorUpdatePage()),
                  );
                },
                icon: const Icon(Icons.sync_rounded, size: 18),
                label: const Text('镜像更新'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                ),
              ),
              TextButton.icon(
                key: const Key('mirror-test-button'),
                onPressed: _openMirrorTestPage,
                icon: const Icon(Icons.speed_outlined, size: 18),
                label: const Text('测速'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  key: const Key('source-cards-grid'),
                  children: gridRows,
                ),
                const SizedBox(height: 12),
                _SettingsGroupCard(
                  children: [
                    ListTile(
                      key: const Key('settings-nav-sources'),
                      leading: Icon(
                        Icons.tune_rounded,
                        color: einkMode ? Colors.black : scheme.primary,
                      ),
                      title: const Text(
                        '书源管理',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '已启用 ${enabledSources.length} / ${_allSourceEntries.length} 个书源',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const SourceManagementPage(),
                          ),
                        );
                        if (!mounted) return;
                        // ignore: unused_result
                        ref.refresh(searchProviderToggles);
                      },
                    ),
                    FutureBuilder<dynamic>(
                      future:
                          MyLibraryDb.instance.getPreference('bookStorageDirectory'),
                      builder: (context, snapshot) {
                        var folder = l10n.selectFolder;
                        final raw = snapshot.data;
                        if (raw is String && raw.isNotEmpty) {
                          folder = formatStorageDirectoryLabel(raw);
                        }
                        return ListTile(
                          key: const Key('settings-nav-downloads'),
                          leading: Icon(
                            Icons.download_for_offline_outlined,
                            color: einkMode ? Colors.black : scheme.primary,
                          ),
                          title: Text(
                            l10n.settingsDownloadsAndReader,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            folder,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const DownloadSettingsPage(),
                              ),
                            );
                          },
                        );
                      },
                    ),
                    ListTile(
                      key: const Key('settings-nav-display'),
                      leading: Icon(
                        Icons.palette_outlined,
                        color: einkMode ? Colors.black : scheme.primary,
                      ),
                      title: Text(
                        l10n.settingsDisplayAndEink,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${_themeSummary(l10n, themeMode, einkMode)} · '
                        '${_localeLabel(l10n, localeOverride)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const DisplaySettingsPage(),
                          ),
                        );
                      },
                    ),
                    ValueListenableBuilder<NetworkConfig>(
                      valueListenable: NetworkConfigService.instance.notifier,
                      builder: (context, netCfg, _) {
                        final parts = <String>[
                          if (netCfg.preferIpv4) 'IPv4 优先',
                          if (netCfg.hasDoh) 'DoH',
                          if (netCfg.hasProxy)
                            '${netCfg.proxyType.name.toUpperCase()} 代理',
                        ];
                        final summary =
                            parts.isEmpty ? '系统默认' : parts.join(' · ');
                        return ListTile(
                          key: const Key('settings-nav-network'),
                          leading: Icon(
                            Icons.vpn_lock_outlined,
                            color: einkMode ? Colors.black : scheme.primary,
                          ),
                          title: const Text(
                            '网络与代理',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            summary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const NetworkSettingsPage(),
                              ),
                            );
                          },
                        );
                      },
                    ),
                    FutureBuilder<PackageInfo>(
                      future: PackageInfo.fromPlatform(),
                      builder: (context, snapshot) {
                        final ver = snapshot.hasData
                            ? 'v${snapshot.data!.version}'
                            : l10n.exportLogs;
                        return ListTile(
                          key: const Key('settings-nav-about'),
                          leading: Icon(
                            Icons.info_outline,
                            color: einkMode ? Colors.black : scheme.primary,
                          ),
                          title: Text(
                            l10n.settingsAboutAndLogs,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            ver,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const AboutPage(),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SourceSquareCard extends ConsumerWidget {
  const _SourceSquareCard({
    required this.providerId,
    required this.title,
    required this.enabled,
    required this.editing,
    required this.probing,
    required this.onTapCard,
    required this.onProbe,
    required this.onToggle,
    this.onOpenZlibAccount,
  });

  final SearchProviderId providerId;
  final String title;
  final bool enabled;
  final bool editing;
  final bool probing;
  final VoidCallback onTapCard;
  final VoidCallback onProbe;
  final ValueChanged<bool> onToggle;
  final VoidCallback? onOpenZlibAccount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final einkMode = ref.watch(einkModeProvider);
    final reduceAnimations = ref.watch(reduceAnimationsProvider);
    final noMotion = einkMode || reduceAnimations;

    ref.watch(mirrorStatusRevisionProvider);
    final manager = ref.watch(instanceManagerProvider);
    final managerProbing = switch (providerId) {
      SearchProviderId.zlibrary =>
        manager.isProbingService(MirrorService.zlibrary),
      SearchProviderId.libgen =>
        manager.isProbingService(MirrorService.libgen),
      SearchProviderId.welib =>
        manager.isProbingService(MirrorService.welib),
      SearchProviderId.haodoo => manager.isProbingDirect('haodoo'),
      SearchProviderId.kgbook => manager.isProbingDirect('kgbook'),
      SearchProviderId.ixdzs8 => manager.isProbingDirect('ixdzs8'),
      SearchProviderId.yabook => manager.isProbingDirect('yabook'),
      SearchProviderId.copymanga => manager.isProbingDirect('copymanga'),
      SearchProviderId.novelia => manager.isProbingDirect('novelia'),
      SearchProviderId.wenku8 => manager.isProbingDirect('wenku8'),
      SearchProviderId.sfacg => manager.isProbingDirect('sfacg'),
      SearchProviderId.linovelib => manager.isProbingDirect('linovelib'),
      SearchProviderId.xbiqugeInfo => manager.isProbingDirect('xbiqugeInfo'),
      SearchProviderId.quanben => manager.isProbingDirect('quanben'),
      SearchProviderId.dingdian888 => manager.isProbingDirect('dingdian888'),
      SearchProviderId.sudugu => manager.isProbingDirect('sudugu'),
      SearchProviderId.shuhaige => manager.isProbingDirect('shuhaige'),
    };
    final effectiveProbing = probing || managerProbing;

    final summary =
        ref.watch(providerMirrorSummaryProvider(providerId)).valueOrNull ??
            ProviderMirrorSummary(
              providerId: providerId,
              level: ProviderHealthLevel.untested,
            );

    final effectiveLevel =
        enabled ? summary.level : ProviderHealthLevel.disabled;

    var (IconData icon, Color statusColor, String statusText) =
        _describeCompact(l10n, scheme, einkMode, effectiveLevel, summary);
    final showProbingStatus = enabled &&
        effectiveProbing &&
        (probing || summary.level != ProviderHealthLevel.reachable);
    if (showProbingStatus) {
      icon = einkMode ? Icons.hourglass_empty : Icons.sync;
      statusColor = einkMode ? Colors.black : scheme.primary;
      statusText = l10n.mirrorStatusProbing;
    }

    final isZlib = providerId == SearchProviderId.zlibrary;
    final isDirect = providerId != SearchProviderId.zlibrary &&
        providerId != SearchProviderId.libgen &&
        providerId != SearchProviderId.welib;

    Widget footer;
    if (isZlib) {
      final creds = ref.watch(zlibCredentialsProvider).valueOrNull;
      final quota = ref.watch(zlibQuotaProvider).valueOrNull;
      final String accountText;
      if (creds == null && quota == null) {
        accountText = l10n.zlibGuestCompact;
      } else if (quota != null) {
        if (quota.remaining <= 0) {
          accountText = l10n.zlibQuotaExhaustedCompact;
        } else if (quota.isPremium) {
          accountText = l10n.zlibPremiumCompact(quota.remaining, quota.limit);
        } else {
          accountText = l10n.zlibQuotaCompact(quota.remaining, quota.limit);
        }
      } else {
        accountText = l10n.zlibSignedInCompact;
      }

      footer = Material(
        color: einkMode ? Colors.white : scheme.secondaryContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(einkMode ? 4 : 8),
          side: einkMode
              ? const BorderSide(color: Colors.black, width: 1)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('zlib-card-account-row'),
          onTap: onOpenZlibAccount,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            child: Row(
              children: [
                Icon(
                  Icons.person_outline,
                  size: 13,
                  color: einkMode ? Colors.black : scheme.onSecondaryContainer,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    accountText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color:
                          einkMode ? Colors.black : scheme.onSecondaryContainer,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  size: 14,
                  color: einkMode ? Colors.black : scheme.onSecondaryContainer,
                ),
              ],
            ),
          ),
        ),
      );
    } else if (isDirect) {
      final host = manager.effectiveDirectSiteHost(providerId.name);
      footer = Row(
        children: [
          Expanded(
            child: Text(
              host,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: einkMode ? Colors.black87 : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      );
    } else {
      final nodeLabel = summary.totalMirrors > 0
          ? l10n.sourceNodesAvailable(
              summary.reachableMirrors > 0
                  ? summary.reachableMirrors
                  : summary.onlineMirrors,
              summary.totalMirrors,
            )
          : l10n.mirrorNodesButton;
      footer = Row(
        children: [
          Expanded(
            child: Text(
              nodeLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: einkMode ? Colors.black87 : scheme.onSurfaceVariant,
              ),
            ),
          ),
          Icon(
            Icons.chevron_right,
            size: 14,
            color: einkMode ? Colors.black : scheme.onSurfaceVariant,
          ),
        ],
      );
    }

    return Card(
      key: Key('provider-card-${providerId.name}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: editing ? () => onToggle(!enabled) : onTapCard,
        child: SizedBox(
          height: 104,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 6, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: enabled
                              ? (einkMode ? Colors.black : scheme.onSurface)
                              : (einkMode
                                  ? Colors.black54
                                  : scheme.onSurfaceVariant),
                        ),
                      ),
                    ),
                    if (editing)
                      SizedBox(
                        height: 32,
                        child: Transform.scale(
                          scale: 0.78,
                          child: Switch(
                            key: Key('provider-switch-${providerId.name}'),
                            value: enabled,
                            onChanged: onToggle,
                          ),
                        ),
                      )
                    else
                      IconButton(
                        key: Key('probe-source-${providerId.name}'),
                        tooltip: l10n.probeSingleSourceTooltip(title),
                        visualDensity: VisualDensity.compact,
                        constraints:
                            const BoxConstraints.tightFor(width: 32, height: 32),
                        padding: EdgeInsets.zero,
                        icon: effectiveProbing
                            ? (noMotion
                                ? Icon(
                                    Icons.hourglass_empty,
                                    size: 16,
                                    color: einkMode
                                        ? Colors.black
                                        : scheme.primary,
                                  )
                                : SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: scheme.primary,
                                    ),
                                  ))
                            : Icon(
                                Icons.speed_rounded,
                                size: 18,
                                color: einkMode
                                    ? Colors.black
                                    : scheme.onSurfaceVariant,
                              ),
                        onPressed: effectiveProbing ? null : onProbe,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Row(
                    key: Key('provider-status-${providerId.name}'),
                    children: [
                      Icon(icon, size: 15, color: statusColor),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          statusText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: einkMode ? Colors.black : statusColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: footer,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  (IconData, Color, String) _describeCompact(
    AppLocalizations l10n,
    ColorScheme scheme,
    bool einkMode,
    ProviderHealthLevel level,
    ProviderMirrorSummary summary,
  ) {
    final latency = summary.bestLatencyMs;
    final latencySuffix =
        (latency != null && latency > 0) ? ' · ${latency}ms' : '';
    switch (level) {
      case ProviderHealthLevel.disabled:
        return (
          Icons.pause_circle_outline,
          einkMode ? Colors.black54 : scheme.onSurfaceVariant,
          l10n.sourceDisabledLabel,
        );
      case ProviderHealthLevel.reachable:
        return (
          Icons.check_circle_outline,
          einkMode ? Colors.black : Colors.green.shade700,
          '${l10n.mirrorStatusReady}$latencySuffix',
        );
      case ProviderHealthLevel.challenge:
        return (
          Icons.verified_user_outlined,
          einkMode ? Colors.black : Colors.orange.shade800,
          l10n.providerStatusChallenge,
        );
      case ProviderHealthLevel.online:
        return (
          Icons.cloud_done_outlined,
          einkMode ? Colors.black : scheme.primary,
          l10n.mirrorStatusOnline,
        );
      case ProviderHealthLevel.unavailable:
        return (
          Icons.error_outline,
          einkMode ? Colors.black : scheme.error,
          l10n.mirrorStatusRestricted,
        );
      case ProviderHealthLevel.untested:
        return (
          Icons.help_outline,
          einkMode ? Colors.black : scheme.onSurfaceVariant,
          l10n.mirrorStatusUntested,
        );
    }
  }
}

/// Level-2 sub-page: storage location, external readers, and download behavior.
class DownloadSettingsPage extends ConsumerStatefulWidget {
  const DownloadSettingsPage({super.key});

  @override
  ConsumerState<DownloadSettingsPage> createState() =>
      _DownloadSettingsPageState();
}

class _DownloadSettingsPageState extends ConsumerState<DownloadSettingsPage> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final einkMode = ref.watch(einkModeProvider);
    final backgroundVerification = ref.watch(backgroundVerificationProvider);
    final showManualDownload = ref.watch(showManualDownloadButtonProvider);
    final dataBase = MyLibraryDb.instance;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsDownloadsAndReader)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          _SettingsSectionLabel(l10n.readerSection),
          _SettingsGroupCard(
            children: [
              FutureBuilder<dynamic>(
                future: dataBase.getPreference('bookStorageDirectory'),
                builder: (context, snapshot) {
                  var subtitle = l10n.selectFolder;
                  final raw = snapshot.data;
                  if (raw is String && raw.isNotEmpty) {
                    subtitle = formatStorageDirectoryLabel(raw);
                  }
                  return ListTile(
                    leading: Icon(
                      Icons.folder_outlined,
                      color: einkMode ? Colors.black : scheme.primary,
                    ),
                    title: Text(
                      l10n.storageLocation,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(subtitle, style: theme.textTheme.bodySmall),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      final currentDirectory =
                          await dataBase.getPreference('bookStorageDirectory');
                      final pickedDirectory =
                          await pickSafOrStorageDirectory();
                      if (pickedDirectory == null) return;
                      if (!pickedDirectory.startsWith('content://')) {
                        await requestStoragePermission();
                      }
                      final oldStr = currentDirectory?.toString() ?? '';
                      if (oldStr.isNotEmpty &&
                          oldStr != pickedDirectory &&
                          !oldStr.startsWith('content://') &&
                          !pickedDirectory.startsWith('content://')) {
                        await moveLibraryFiles(oldStr, pickedDirectory);
                      }
                      await dataBase.savePreference(
                          'bookStorageDirectory', pickedDirectory);
                      await syncLibraryWithDisk();
                      if (!pickedDirectory.startsWith('content://')) {
                        await scanAndImportBooks(
                            pickedDirectory, dataBase, ref);
                      }
                      ref.invalidate(myLibraryProvider);
                      ref.invalidate(libraryBooksProvider);
                      if (mounted) setState(() {});
                    },
                  );
                },
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 14, 16, 2),
                child: ReaderAppSetting(format: 'epub'),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 14, 16, 2),
                child: ReaderAppSetting(format: 'pdf'),
              ),
            ],
          ),
          _SettingsSectionLabel(l10n.accountAndDownloadsSection),
          _SettingsGroupCard(
            children: [
              SwitchListTile(
                title: Text(
                  l10n.backgroundVerification,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  l10n.backgroundVerificationHint,
                  style: theme.textTheme.bodySmall,
                ),
                value: backgroundVerification,
                onChanged: (val) {
                  ref.read(backgroundVerificationProvider.notifier).state = val;
                  WebviewChallengeSolver.headlessEnabled = val;
                  dataBase.savePreference('backgroundVerification', val ? 1 : 0);
                },
              ),
              SwitchListTile(
                title: Text(
                  l10n.manualDownloadButton,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  l10n.showManualDownloadHint,
                  style: theme.textTheme.bodySmall,
                ),
                value: showManualDownload,
                onChanged: (val) {
                  ref.read(showManualDownloadButtonProvider.notifier).state =
                      val;
                  dataBase.savePreference('showManualDownloadButton', val);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Level-2 sub-page: theme, language, and E-Ink display options.
class DisplaySettingsPage extends ConsumerWidget {
  const DisplaySettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final themeMode = ref.watch(themeModeProvider);
    final einkMode = ref.watch(einkModeProvider);
    final lowSpecMode = ref.watch(lowSpecModeProvider);
    final einkHideCovers = ref.watch(einkHideCoversProvider);
    final reduceAnimations = ref.watch(reduceAnimationsProvider);
    final totalRamBytes = ref.watch(deviceTotalRamBytesProvider);
    final isLowRamDevice = totalRamBytes != null &&
        totalRamBytes > 0 &&
        totalRamBytes < kLowRamThresholdBytes;
    final isUltraLowRamDevice = totalRamBytes != null &&
        totalRamBytes > 0 &&
        totalRamBytes < kUltraLowRamThresholdBytes;
    final dataBase = MyLibraryDb.instance;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsDisplayAndEink)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          _SettingsGroupCard(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.themeTitle,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 10),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        return FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: ConstrainedBox(
                            constraints:
                                BoxConstraints(minWidth: constraints.maxWidth),
                            child: SegmentedButton<ThemeMode>(
                              key: const Key('theme-mode-selector'),
                              showSelectedIcon: false,
                              segments: [
                                ButtonSegment<ThemeMode>(
                                  value: ThemeMode.system,
                                  icon: const Icon(
                                    Icons.brightness_auto_outlined,
                                    size: 16,
                                  ),
                                  label: Text(l10n.followSystem),
                                ),
                                ButtonSegment<ThemeMode>(
                                  value: ThemeMode.light,
                                  icon: const Icon(
                                    Icons.light_mode_outlined,
                                    size: 16,
                                  ),
                                  label: Text(l10n.lightTheme),
                                ),
                                ButtonSegment<ThemeMode>(
                                  value: ThemeMode.dark,
                                  icon: const Icon(
                                    Icons.dark_mode_outlined,
                                    size: 16,
                                  ),
                                  label: Text(l10n.darkTheme),
                                ),
                              ],
                              selected: {themeMode},
                              onSelectionChanged: (selection) {
                                if (selection.isEmpty) return;
                                ref
                                    .read(themeModeProvider.notifier)
                                    .setTheme(selection.first);
                              },
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.languageSetting,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 10),
                    _LanguageSelectorWidget(),
                  ],
                ),
              ),
              if (Platform.isAndroid)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.uiVersionTitle,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              key: const Key('settings-ui-version-lite'),
                              onPressed: () {
                                AndroidPlatformBridge.openLiteMode();
                              },
                              child: Text(l10n.uiVersionLite),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton(
                              key: const Key('settings-ui-version-full'),
                              onPressed: () {},
                              child: Text(l10n.uiVersionFull),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              SwitchListTile(
                title: Text(
                  l10n.einkModeTitle,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  l10n.einkModeSubtitle,
                  style: theme.textTheme.bodySmall,
                ),
                value: einkMode,
                onChanged: (val) {
                  ref.read(einkModeProvider.notifier).state = val;
                  DownloadManager().einkThrottleEnabled = val || lowSpecMode;
                  dataBase.savePreference('einkMode', val ? 1 : 0);
                  if (val) {
                    ref.read(reduceAnimationsProvider.notifier).state = true;
                    dataBase.savePreference('reduceAnimations', 1);
                  } else {
                    final restored = lowSpecMode ||
                        shouldAutoReduceAnimations(
                          totalRamBytes: totalRamBytes,
                          userOverride: null,
                        );
                    ref.read(reduceAnimationsProvider.notifier).state =
                        restored;
                    dataBase.savePreference(
                        'reduceAnimations', restored ? 1 : 0);
                  }
                },
              ),
              SwitchListTile(
                title: Text(
                  l10n.lowSpecModeTitle,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  isUltraLowRamDevice
                      ? '${l10n.lowSpecModeSubtitle}\n${l10n.lowSpecModeAutoRam}'
                      : l10n.lowSpecModeSubtitle,
                  style: theme.textTheme.bodySmall,
                ),
                value: lowSpecMode,
                onChanged: (val) {
                  ref.read(lowSpecModeProvider.notifier).state = val;
                  configureImageCacheForDevice(lowSpecMode: val);
                  DownloadManager().einkThrottleEnabled = einkMode || val;
                  dataBase.savePreference('lowSpecMode', val ? 1 : 0);
                  if (val) {
                    ref.read(reduceAnimationsProvider.notifier).state = true;
                    dataBase.savePreference('reduceAnimations', 1);
                    ref.read(einkHideCoversProvider.notifier).state = true;
                    dataBase.savePreference('einkHideCovers', 1);
                    ref.read(backgroundVerificationProvider.notifier).state =
                        false;
                    WebviewChallengeSolver.headlessEnabled = false;
                    dataBase.savePreference('backgroundVerification', 0);
                  }
                },
              ),
              if (einkMode || lowSpecMode)
                SwitchListTile(
                  title: Text(
                    l10n.einkHideCoversTitle,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    l10n.einkHideCoversSubtitle,
                    style: theme.textTheme.bodySmall,
                  ),
                  value: einkHideCovers,
                  onChanged: (val) {
                    ref.read(einkHideCoversProvider.notifier).state = val;
                    dataBase.savePreference('einkHideCovers', val ? 1 : 0);
                  },
                ),
              if (!einkMode)
                SwitchListTile(
                  title: Text(
                    l10n.reduceAnimationsTitle,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    isLowRamDevice
                        ? '${l10n.reduceAnimationsSubtitle}\n${l10n.reduceAnimationsAutoLowRam}'
                        : l10n.reduceAnimationsSubtitle,
                    style: theme.textTheme.bodySmall,
                  ),
                  value: reduceAnimations,
                  onChanged: (val) {
                    ref.read(reduceAnimationsProvider.notifier).state = val;
                    dataBase.savePreference('reduceAnimations', val ? 1 : 0);
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LanguageSelectorWidget extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeOverrideProvider);
    final l10n = AppLocalizations.of(context);

    const nativeNames = {
      'en': 'English',
      'zh': '简体中文',
      'de': 'Deutsch',
      'fr': 'Français',
      'es': 'Español',
      'ru': 'Русский',
    };

    return DropdownButtonFormField<Locale?>(
      initialValue: locale,
      isExpanded: true,
      decoration: const InputDecoration(
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      items: [
        DropdownMenuItem(
          value: null,
          child: Text(l10n.systemLanguage),
        ),
        ...AppLocalizations.supportedLocales.map(
          (loc) => DropdownMenuItem(
            value: loc,
            child: Text(nativeNames[loc.languageCode] ?? loc.languageCode),
          ),
        ),
      ],
      onChanged: (Locale? val) {
        ref.read(localeOverrideProvider.notifier).state = val;
        MyLibraryDb.instance
            .savePreference('locale', val?.languageCode ?? '')
            .catchError((_) => 0);
      },
    );
  }
}

/// Dedicated source-toggle management page grouped by catalog type.
class SourceManagementPage extends ConsumerWidget {
  const SourceManagementPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final einkMode = ref.watch(einkModeProvider);
    final scheme = Theme.of(context).colorScheme;
    final enabledIds = ref.watch(searchProviderToggles).valueOrNull ??
        SearchManager.defaultEnabledProviders;
    final groups = <String, List<({SearchProviderId id, String title, String group, List<String> tags})>>{};
    for (final entry in _allSourceEntries) {
      groups.putIfAbsent(entry.group, () => []).add(entry);
    }

    Future<void> toggle(SearchProviderId id, bool enabled) async {
      if (!enabled && enabledIds.length == 1) {
        showSnackBar(context: context, message: l10n.atLeastOneSource);
        return;
      }
      await SearchManager().setProviderEnabled(id, enabled);
      // ignore: unused_result
      ref.refresh(searchProviderToggles);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('书源管理'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
            child: Text(
              '开启的书源会展示在设置页顶部并参与搜索；关闭后不再查询，也不占用延迟卡片。',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          for (final entry in groups.entries) ...[
            _SettingsSectionLabel(entry.key),
            _SettingsGroupCard(
              children: [
                for (final src in entry.value)
                  SwitchListTile(
                    key: Key('source-manage-switch-${src.id.name}'),
                    title: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          src.title,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        for (final tag in src.tags)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: einkMode
                                  ? Colors.white
                                  : scheme.secondaryContainer,
                              borderRadius:
                                  BorderRadius.circular(einkMode ? 3 : 4),
                              border: einkMode
                                  ? Border.all(color: Colors.black, width: 1)
                                  : null,
                            ),
                            child: Text(
                              tag,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    fontSize: 10,
                                    fontWeight: einkMode
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                    color: einkMode
                                        ? Colors.black
                                        : scheme.onSecondaryContainer,
                                  ),
                            ),
                          ),
                      ],
                    ),
                    value: enabledIds.contains(src.id),
                    onChanged: (val) => toggle(src.id, val),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
