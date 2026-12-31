// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:package_info_plus/package_info_plus.dart';

// Project imports:
import 'package:openlib/bookfinder/update/automatic_update.dart';
import 'package:openlib/bookfinder/platform/android_platform_bridge.dart';
import 'package:openlib/bookfinder/update/app_update_service.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/logger.dart';
import 'package:openlib/ui/components/snack_bar_widget.dart';

class AboutPage extends StatefulWidget {
  const AboutPage({super.key});

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  bool? _auto;
  Future<void> _loadAuto([bool? value]) async {
    try {
      final updates = AutomaticUpdate.instance;
      if (value != null) await updates.setEnabled(value);
      final enabled = await updates.enabled();
      if (mounted) setState(() => _auto = enabled);
    } catch (e) {
      if (!mounted) return;
      showSnackBar(
          context: context,
          message: AppLocalizations.of(context).updateCheckFailed('$e'));
    }
  }

  String _version = '';
  bool _checkingUpdate = false;

  @override
  void initState() {
    super.initState();
    _loadVersion();
    _loadAuto();
  }

  Future<void> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      final rawBuild = int.tryParse(info.buildNumber) ?? 0;
      final build = rawBuild >= 1000 ? rawBuild % 1000 : rawBuild;
      final version = build > 0 ? '${info.version}+$build' : info.version;
      if (!mounted) return;
      setState(() {
        _version = version;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _version = AppLocalizations.of(context).unknown;
      });
    }
  }

  Future<void> _checkForUpdates() async {
    if (_checkingUpdate) return;
    setState(() => _checkingUpdate = true);
    try {
      final res = await AutomaticUpdate.instance.manual();
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      if (!res.hasUpdate) {
        showSnackBar(
          context: context,
          message: l10n.upToDateMessage(res.currentVersion),
        );
        return;
      }
      await showReleaseDialog(context, res);
    } catch (e) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      showSnackBar(
        context: context,
        message: l10n.updateCheckFailed('$e'),
      );
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.settingsAboutAndLogs),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.appTitle,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.aboutDescription,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${l10n.version}: ${_version.isEmpty ? l10n.loading : _version}',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  leading:
                      Icon(Icons.system_update_outlined, color: scheme.primary),
                  title: Text(
                    l10n.checkForUpdates,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    _checkingUpdate
                        ? l10n.checkingForUpdates
                        : l10n.checkForUpdatesSubtitle,
                    style: theme.textTheme.bodySmall,
                  ),
                  trailing: _checkingUpdate
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.chevron_right),
                  onTap: _checkingUpdate ? null : _checkForUpdates,
                ),
                SwitchListTile(
                  title: Text(l10n.enableAutoUpdates),
                  value: _auto ?? false,
                  onChanged: _auto == null ? null : _loadAuto,
                ),
                Divider(height: 1, color: scheme.outlineVariant),
                ListTile(
                  leading:
                      Icon(Icons.bug_report_outlined, color: scheme.primary),
                  title: Text(
                    l10n.exportLogs,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    l10n.shareDiagnosticLogs,
                    style: theme.textTheme.bodySmall,
                  ),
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
                Divider(height: 1, color: scheme.outlineVariant),
                _UrlTile(
                  text: l10n.thisForkByWarreth,
                  url: 'https://github.com/warreth/OpenlibExtended',
                ),
                Divider(height: 1, color: scheme.outlineVariant),
                _UrlTile(
                  text: l10n.originalProject,
                  url: 'https://github.com/dstark5/Openlib',
                ),
                Divider(height: 1, color: scheme.outlineVariant),
                _UrlTile(
                  text: l10n.gplLicense,
                  url: 'https://www.gnu.org/licenses/gpl-3.0.en.html',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UrlTile extends StatelessWidget {
  const _UrlTile({required this.text, required this.url});

  final String url;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      title: Text(text, style: const TextStyle(fontWeight: FontWeight.w500)),
      trailing: Icon(Icons.open_in_new, size: 18, color: scheme.primary),
      onTap: () async {
        final l10n = AppLocalizations.of(context);
        if (!await AndroidPlatformBridge.openUrl(url)) {
          if (context.mounted) {
            showSnackBar(context: context, message: l10n.couldNotLaunch(url));
          }
        }
      },
    );
  }
}

Future<void> showReleaseDialog(BuildContext context, AppUpdateResult res,
    {bool automatic = false}) async {
  final l10n = AppLocalizations.of(context);
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.newVersionAvailable(res.latestVersion)),
      content: SingleChildScrollView(
        child: Text(
          res.releaseNotes.isNotEmpty
              ? res.releaseNotes
              : '${res.currentVersion} → ${res.latestVersion}',
        ),
      ),
      actions: [
        if (automatic)
          TextButton(
              onPressed: () async {
                Navigator.of(ctx).pop();
                await AutomaticUpdate.instance.skip(res.latestVersion);
              },
              child: Text(l10n.skipVersion)),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(automatic ? l10n.remindLater : l10n.cancel),
        ),
        FilledButton(
          onPressed: () async {
            Navigator.of(ctx).pop();
            await AndroidPlatformBridge.openUrl(
              res.releaseUrl,
            );
          },
          child: Text(automatic ? l10n.updateNow : l10n.downloadUpdate),
        ),
      ],
    ),
  );
}
