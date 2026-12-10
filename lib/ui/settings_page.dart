// Dart imports:
import 'dart:io';

// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';

// Project imports:
import 'package:openlib/bookfinder/account/zlib_login_page.dart';
import 'package:openlib/bookfinder/mirrors/provider_mirror_summary.dart';
import 'package:openlib/bookfinder/platform/android_platform_bridge.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/download_manager.dart';
import 'package:openlib/services/files.dart';
import 'package:openlib/services/logger.dart';
import 'package:openlib/services/platform_utils.dart';
import 'package:openlib/services/search_manager.dart';
import 'package:openlib/services/webview_challenge_solver.dart';
import 'package:openlib/state/state.dart'
    show
        backgroundVerificationProvider,
        deviceTotalRamBytesProvider,
        donationKeyProvider,
        einkHideCoversProvider,
        einkModeProvider,
        localeOverrideProvider,
        mirrorStatusRevisionProvider,
        myLibraryProvider,
        providerMirrorSummaryProvider,
        reduceAnimationsProvider,
        searchProviderToggles,
        showManualDownloadButtonProvider,
        themeModeProvider,
        zlibCredentialsProvider,
        zlibQuotaProvider;
import 'package:openlib/ui/about_page.dart';
import 'package:openlib/ui/components/reader_app_setting.dart';
import 'package:openlib/ui/components/snack_bar_widget.dart';
import 'package:openlib/ui/instances_page.dart';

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

        // Only process epub and pdf files
        if (extension == 'epub' || extension == 'pdf') {
          // Extract the md5 hash from the filename (the part before the extension)
          final parts = fileName.split('.');
          if (parts.length >= 2) {
            final md5 = parts.sublist(0, parts.length - 1).join('.');

            // Check if this book already exists in the database
            final exists = await database.checkIdExists(md5);
            if (!exists) {
              // Create a minimal book entry for the imported file
              final book = MyBook(
                id: md5,
                title:
                    md5, // Use filename as title since we don't have metadata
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
  } catch (e) {
    // Silently fail - don't interrupt user flow
  }
}

Future<void> requestStoragePermission() async {
  if (PlatformUtils.isDesktop || !Platform.isAndroid) return;

  final plugin = DeviceInfoPlugin();
  final android = await plugin.androidInfo;
  if (android.version.sdkInt <= 29) {
    final result = await Permission.storage.request();
    if (result.isPermanentlyDenied) {
      await openAppSettings();
    }
  }
}

// ---------------------------------------------------------------------------
// Shared MD3 building blocks
// ---------------------------------------------------------------------------

class _SettingsSectionHeader extends StatelessWidget {
  const _SettingsSectionHeader(this.title, {this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEink = theme.colorScheme.primary == Colors.black &&
        theme.scaffoldBackgroundColor == Colors.white;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: isEink ? Colors.black : theme.colorScheme.primary,
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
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

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _editingProviders = false;

  Future<void> _openMirrorTestPage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const InstancesPage()),
    );
    if (!mounted) return;
    ref.read(mirrorStatusRevisionProvider.notifier).state++;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final themeMode = ref.watch(themeModeProvider);
    final showManualDownload = ref.watch(showManualDownloadButtonProvider);
    final backgroundVerification = ref.watch(backgroundVerificationProvider);
    final einkMode = ref.watch(einkModeProvider);
    final reduceAnimations = ref.watch(reduceAnimationsProvider);
    final einkHideCovers = ref.watch(einkHideCoversProvider);
    final totalRamBytes = ref.watch(deviceTotalRamBytesProvider);
    final isLowRamDevice = totalRamBytes != null &&
        totalRamBytes > 0 &&
        totalRamBytes < kLowRamThresholdBytes;

    final zlibCreds = ref.watch(zlibCredentialsProvider).valueOrNull;
    final zlibQuota = ref.watch(zlibQuotaProvider).valueOrNull;
    final String zlibAccountSubtitle;
    if (zlibCreds == null && zlibQuota == null) {
      zlibAccountSubtitle = l10n.zlibNotSignedIn;
    } else if (zlibQuota != null) {
      final baseSummary = zlibQuota.isPremium
          ? l10n.zlibQuotaPremiumSummary(
              zlibQuota.used, zlibQuota.limit, zlibQuota.remaining)
          : l10n.zlibQuotaSummary(
              zlibQuota.used, zlibQuota.limit, zlibQuota.remaining);
      zlibAccountSubtitle = zlibQuota.stale
          ? '$baseSummary · ${l10n.zlibQuotaStaleTag}'
          : baseSummary;
    } else {
      final label = (zlibCreds?.email?.isNotEmpty == true)
          ? zlibCreds!.email!
          : (zlibCreds?.userId ?? '');
      zlibAccountSubtitle = l10n.zlibSignedInAccount(label);
    }

    final MyLibraryDb dataBase = MyLibraryDb.instance;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Text(
            l10n.settingsTitle,
            style: theme.textTheme.displayLarge,
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SettingsSectionHeader(
                  l10n.searchProvidersSection,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton.icon(
                        key: const Key('mirror-test-button'),
                        onPressed: _openMirrorTestPage,
                        icon: const Icon(Icons.speed_rounded, size: 18),
                        label: Text(l10n.mirrorTestButton),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                        ),
                      ),
                      const SizedBox(width: 4),
                      if (_editingProviders)
                        FilledButton.tonalIcon(
                          key: const Key('edit-providers-button'),
                          onPressed: () {
                            setState(() => _editingProviders = false);
                          },
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: Text(l10n.done),
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                          ),
                        )
                      else
                        TextButton.icon(
                          key: const Key('edit-providers-button'),
                          onPressed: () {
                            setState(() => _editingProviders = true);
                          },
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: Text(l10n.edit),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                          ),
                        ),
                    ],
                  ),
                ),
                _SearchProvidersSection(
                  editing: _editingProviders,
                  onOpenMirrorTest: _openMirrorTestPage,
                ),
                _SettingsSectionHeader(l10n.accountAndDownloadsSection),
                _SettingsGroupCard(
                  children: [
                    ListTile(
                      leading: Icon(Icons.account_circle_outlined,
                          color: einkMode ? Colors.black : scheme.primary),
                      title: Text(l10n.zlibAccountTitle,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(zlibAccountSubtitle,
                          style: theme.textTheme.bodySmall),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ZlibraryLoginPage(),
                          ),
                        );
                        ref.invalidate(zlibCredentialsProvider);
                      },
                    ),
                    FutureBuilder<dynamic>(
                      future: dataBase.getPreference('bookStorageDirectory'),
                      builder: (context, snapshot) {
                        String subtitle = l10n.selectFolder;
                        if (snapshot.hasData && snapshot.data is String) {
                          final rawPath = snapshot.data as String;
                          if (rawPath.isNotEmpty) {
                            subtitle = formatStorageDirectoryLabel(rawPath);
                          }
                        }
                        return ListTile(
                          leading: Icon(Icons.folder_outlined,
                              color: einkMode ? Colors.black : scheme.primary),
                          title: Text(l10n.storageLocation,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle:
                              Text(subtitle, style: theme.textTheme.bodySmall),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () async {
                            final currentDirectory = await dataBase
                                .getPreference('bookStorageDirectory');
                            String? pickedDirectory =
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
                            if (!pickedDirectory.startsWith('content://')) {
                              await scanAndImportBooks(
                                  pickedDirectory, dataBase, ref);
                            }
                            // ignore: unused_result
                            ref.refresh(myLibraryProvider);
                            if (context.mounted) {
                              (context as Element).markNeedsBuild();
                            }
                          },
                        );
                      },
                    ),
                    SwitchListTile(
                      title: Text(l10n.backgroundVerification,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(l10n.backgroundVerificationHint,
                          style: theme.textTheme.bodySmall),
                      value: backgroundVerification,
                      onChanged: (val) {
                        ref
                            .read(backgroundVerificationProvider.notifier)
                            .state = val;
                        WebviewChallengeSolver.headlessEnabled = val;
                        dataBase.savePreference(
                            'backgroundVerification', val ? 1 : 0);
                      },
                    ),
                    SwitchListTile(
                      title: Text(l10n.manualDownloadButton,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(l10n.showManualDownloadHint,
                          style: theme.textTheme.bodySmall),
                      value: showManualDownload,
                      onChanged: (val) {
                        ref
                            .read(showManualDownloadButtonProvider.notifier)
                            .state = val;
                        dataBase.savePreference(
                            'showManualDownloadButton', val);
                      },
                    ),
                    ListTile(
                      leading: Icon(Icons.key_outlined,
                          color: einkMode ? Colors.black : scheme.primary),
                      title: Text(l10n.donationKeyTitle,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(l10n.enterKeyForFasterDownloads,
                          style: theme.textTheme.bodySmall),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () =>
                          _showDonationKeyDialog(context, ref, dataBase),
                    ),
                  ],
                ),
                _SettingsSectionHeader(l10n.readerSection),
                const _SettingsGroupCard(
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(16, 14, 16, 2),
                      child: ReaderAppSetting(format: 'epub'),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(16, 14, 16, 2),
                      child: ReaderAppSetting(format: 'pdf'),
                    ),
                  ],
                ),
                _SettingsSectionHeader(l10n.appearanceSection),
                _SettingsGroupCard(
                  children: [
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
                                  constraints: BoxConstraints(
                                      minWidth: constraints.maxWidth),
                                  child: SegmentedButton<ThemeMode>(
                                    key: const Key('theme-mode-selector'),
                                    showSelectedIcon: false,
                                    segments: [
                                      ButtonSegment<ThemeMode>(
                                        value: ThemeMode.system,
                                        icon: const Icon(
                                            Icons.brightness_auto_outlined,
                                            size: 16),
                                        label: Text(l10n.followSystem),
                                      ),
                                      ButtonSegment<ThemeMode>(
                                        value: ThemeMode.light,
                                        icon: const Icon(
                                            Icons.light_mode_outlined,
                                            size: 16),
                                        label: Text(l10n.lightTheme),
                                      ),
                                      ButtonSegment<ThemeMode>(
                                        value: ThemeMode.dark,
                                        icon: const Icon(
                                            Icons.dark_mode_outlined,
                                            size: 16),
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
                    SwitchListTile(
                      title: Text(l10n.einkModeTitle,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(l10n.einkModeSubtitle,
                          style: theme.textTheme.bodySmall),
                      value: einkMode,
                      onChanged: (val) {
                        ref.read(einkModeProvider.notifier).state = val;
                        DownloadManager().einkThrottleEnabled = val;
                        dataBase.savePreference('einkMode', val ? 1 : 0);
                        if (val) {
                          ref.read(reduceAnimationsProvider.notifier).state =
                              true;
                          dataBase.savePreference('reduceAnimations', 1);
                        } else {
                          final restored = shouldAutoReduceAnimations(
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
                    if (einkMode)
                      SwitchListTile(
                        title: Text(l10n.einkHideCoversTitle,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(l10n.einkHideCoversSubtitle,
                            style: theme.textTheme.bodySmall),
                        value: einkHideCovers,
                        onChanged: (val) {
                          ref.read(einkHideCoversProvider.notifier).state = val;
                          dataBase.savePreference(
                              'einkHideCovers', val ? 1 : 0);
                        },
                      ),
                    SwitchListTile(
                      title: Text(l10n.reduceAnimationsTitle,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        isLowRamDevice
                            ? '${l10n.reduceAnimationsSubtitle}\n${l10n.reduceAnimationsAutoLowRam}'
                            : l10n.reduceAnimationsSubtitle,
                        style: theme.textTheme.bodySmall,
                      ),
                      value: reduceAnimations,
                      onChanged: (val) {
                        ref.read(reduceAnimationsProvider.notifier).state = val;
                        dataBase.savePreference(
                            'reduceAnimations', val ? 1 : 0);
                      },
                    ),
                  ],
                ),
                _SettingsSectionHeader(l10n.aboutSection),
                _SettingsGroupCard(
                  children: [
                    ListTile(
                      leading: Icon(Icons.info_outline,
                          color: einkMode ? Colors.black : scheme.primary),
                      title: Text(l10n.aboutOpenlib,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const AboutPage()),
                        );
                      },
                    ),
                    ListTile(
                      leading: Icon(Icons.bug_report_outlined,
                          color: einkMode ? Colors.black : scheme.primary),
                      title: Text(l10n.exportLogs,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(l10n.shareDiagnosticLogs,
                          style: theme.textTheme.bodySmall),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        final logL10n = AppLocalizations.of(context);
                        try {
                          await AppLogger().exportLogs();
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                  content: Text(logL10n.failedExportLogs('$e'))),
                            );
                          }
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                FutureBuilder<PackageInfo>(
                  future: PackageInfo.fromPlatform(),
                  builder: (context, snapshot) {
                    if (snapshot.hasData) {
                      return Center(
                        child: Text(
                          "Version ${snapshot.data!.version}+${snapshot.data!.buildNumber}",
                          style: theme.textTheme.bodySmall,
                        ),
                      );
                    }
                    return const SizedBox.shrink();
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _showDonationKeyDialog(
      BuildContext context, WidgetRef ref, MyLibraryDb dataBase) {
    final dialogL10n = AppLocalizations.of(context);
    final currentKey = ref.read(donationKeyProvider);
    final controller = TextEditingController(text: currentKey);
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogL10n.donationKeyDialog),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: dialogL10n.enterYourKey,
            helperText: dialogL10n.donationKeyHelper,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(dialogL10n.cancel),
          ),
          FilledButton(
            onPressed: () {
              final newKey = controller.text.trim();
              ref.read(donationKeyProvider.notifier).state = newKey;
              dataBase.savePreference('donationKey', newKey);
              Navigator.pop(dialogContext);
            },
            child: Text(dialogL10n.save),
          ),
        ],
      ),
    );
  }
}

class _SearchProvidersSection extends ConsumerWidget {
  const _SearchProvidersSection({
    required this.editing,
    required this.onOpenMirrorTest,
  });

  final bool editing;
  final VoidCallback onOpenMirrorTest;

  static List<(SearchProviderId, String, String Function(AppLocalizations))>
      get _providers => [
            (
              SearchProviderId.annasArchive,
              "Anna's Archive",
              (l) => l.providerSourceOriginal,
            ),
            (
              SearchProviderId.libgen,
              'Library Genesis',
              (l) => l.providerLibgenCatalog,
            ),
            (
              SearchProviderId.zlibrary,
              'Z-Library',
              (l) => l.providerZlibMirrors,
            ),
            (
              SearchProviderId.haodoo,
              '好读网 (Haodoo)',
              (l) => l.providerHaodooSubtitle,
            ),
            (
              SearchProviderId.kgbook,
              '苦瓜书盘 (KGbook)',
              (l) => l.providerKgbookSubtitle,
            ),
          ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final enabledAsync = ref.watch(searchProviderToggles);
    final enabledIds = enabledAsync.valueOrNull ??
        {for (final p in SearchProviderId.values) p};
    final manager = SearchManager();

    return _SettingsGroupCard(
      children: [
        for (final item in _providers)
          if (editing)
            SwitchListTile(
              key: Key('provider-switch-${item.$1.name}'),
              title: Text(
                item.$2,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                item.$3(l10n),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              value: enabledIds.contains(item.$1),
              onChanged: (on) async {
                if (!on && enabledIds.length == 1) {
                  showSnackBar(
                      context: context, message: l10n.atLeastOneSource);
                  return;
                }
                await manager.setProviderEnabled(item.$1, on);
                // ignore: unused_result
                ref.refresh(searchProviderToggles);
              },
            )
          else
            _ProviderStatusTile(
              providerId: item.$1,
              title: item.$2,
              enabled: enabledIds.contains(item.$1),
              onTap: onOpenMirrorTest,
            ),
      ],
    );
  }
}

class _ProviderStatusTile extends ConsumerWidget {
  const _ProviderStatusTile({
    required this.providerId,
    required this.title,
    required this.enabled,
    required this.onTap,
  });

  final SearchProviderId providerId;
  final String title;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final einkMode = ref.watch(einkModeProvider);

    final summary = ref.watch(providerMirrorSummaryProvider(providerId)).valueOrNull ??
        ProviderMirrorSummary(
          providerId: providerId,
          level: ProviderHealthLevel.untested,
        );

    final effectiveLevel =
        enabled ? summary.level : ProviderHealthLevel.disabled;

    final (IconData icon, Color color, String badge, String detail) =
        _describeStatus(l10n, scheme, einkMode, effectiveLevel, summary);

    return ListTile(
      key: Key('provider-status-${providerId.name}'),
      onTap: onTap,
      leading: Icon(icon, color: color),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: enabled
              ? (einkMode ? Colors.black : scheme.onSurface)
              : (einkMode ? Colors.black54 : scheme.onSurfaceVariant),
        ),
      ),
      subtitle: Text(
        detail,
        style: theme.textTheme.bodySmall?.copyWith(
          color: einkMode ? Colors.black87 : scheme.onSurfaceVariant,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: einkMode ? Colors.white : color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(einkMode ? 4 : 10),
              border: Border.all(
                color: einkMode ? Colors.black : color.withValues(alpha: 0.35),
              ),
            ),
            child: Text(
              badge,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: einkMode ? Colors.black : color,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            Icons.chevron_right,
            color: einkMode ? Colors.black : scheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }

  (IconData, Color, String, String) _describeStatus(
    AppLocalizations l10n,
    ColorScheme scheme,
    bool einkMode,
    ProviderHealthLevel level,
    ProviderMirrorSummary summary,
  ) {
    final isDirect = providerId == SearchProviderId.haodoo ||
        providerId == SearchProviderId.kgbook;
    final defaultHost = providerId == SearchProviderId.haodoo
        ? 'www.haodoo.net'
        : 'kgbook.com';
    final host = summary.host ?? defaultHost;

    switch (level) {
      case ProviderHealthLevel.disabled:
        return (
          Icons.pause_circle_outline,
          einkMode ? Colors.black54 : scheme.onSurfaceVariant,
          l10n.sourceDisabledLabel,
          l10n.sourceDisabledLabel,
        );
      case ProviderHealthLevel.reachable:
        final detail = isDirect
            ? (summary.bestLatencyMs != null
                ? l10n.directSiteReachable(host, summary.bestLatencyMs!)
                : l10n.directSiteUntested(host))
            : (summary.bestLatencyMs != null
                ? l10n.mirrorSummaryReachable(
                    summary.reachableMirrors,
                    summary.totalMirrors,
                    summary.bestLatencyMs!,
                  )
                : l10n.mirrorSummaryReachableNoLatency(
                    summary.reachableMirrors,
                    summary.totalMirrors,
                  ));
        return (
          Icons.check_circle_outline,
          einkMode ? Colors.black : Colors.green.shade700,
          l10n.mirrorStatusReady,
          detail,
        );
      case ProviderHealthLevel.challenge:
        final detail = isDirect
            ? l10n.directSiteUntested(host)
            : l10n.mirrorSummaryChallenge(
                summary.challengeMirrors,
                summary.totalMirrors,
              );
        return (
          Icons.verified_user_outlined,
          einkMode ? Colors.black : Colors.orange.shade800,
          l10n.providerStatusChallenge,
          detail,
        );
      case ProviderHealthLevel.online:
        final detail = isDirect
            ? l10n.directSiteUntested(host)
            : l10n.mirrorSummaryOnline(
                summary.onlineMirrors,
                summary.totalMirrors,
              );
        return (
          Icons.cloud_done_outlined,
          einkMode ? Colors.black : scheme.primary,
          l10n.mirrorStatusOnline,
          detail,
        );
      case ProviderHealthLevel.unavailable:
        return (
          Icons.error_outline,
          einkMode ? Colors.black : scheme.error,
          l10n.mirrorStatusRestricted,
          isDirect
              ? l10n.directSiteUnreachable(host)
              : l10n.mirrorStatusRestricted,
        );
      case ProviderHealthLevel.untested:
        return (
          Icons.help_outline,
          einkMode ? Colors.black : scheme.onSurfaceVariant,
          l10n.mirrorStatusUntested,
          isDirect ? l10n.directSiteUntested(host) : l10n.mirrorStatusUntested,
        );
    }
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
