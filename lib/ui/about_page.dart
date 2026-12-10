// Flutter imports:
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

// Package imports:
import 'package:url_launcher/url_launcher.dart';
import 'package:yaml/yaml.dart';

// Project imports:
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/ui/components/snack_bar_widget.dart';

class AboutPage extends StatefulWidget {
  const AboutPage({super.key});

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  String _version = '';

  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    try {
      final yamlString = await rootBundle.loadString('pubspec.yaml');
      final yamlMap = loadYaml(yamlString);
      final version = yamlMap['version'] as String;
      if (!mounted) return;
      setState(() {
        _version = version;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _version = AppLocalizations.of(context).unknown;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.about),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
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
                  const SizedBox(height: 8),
                  Text(
                    l10n.aboutDescription,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l10n.aboutForkNote,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.aboutOriginalNote,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 14),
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
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              l10n.github,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: scheme.primary,
              ),
            ),
          ),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                _UrlTile(
                  text: l10n.thisForkByWarreth,
                  url: 'https://github.com/warreth/OpenlibExtended',
                ),
                Divider(height: 1, color: scheme.outlineVariant),
                _UrlTile(
                  text: l10n.reportAnIssue,
                  url: 'https://github.com/warreth/OpenlibExtended/issues',
                ),
                Divider(height: 1, color: scheme.outlineVariant),
                _UrlTile(
                  text: l10n.originalProject,
                  url: 'https://github.com/dstark5/Openlib',
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              l10n.licence,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: scheme.primary,
              ),
            ),
          ),
          Card(
            clipBehavior: Clip.antiAlias,
            child: _UrlTile(
              text: l10n.gplLicense,
              url: 'https://www.gnu.org/licenses/gpl-3.0.en.html',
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
        final Uri uri = Uri.parse(url);
        if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
          if (context.mounted) {
            showSnackBar(context: context, message: l10n.couldNotLaunch('$uri'));
          }
        }
      },
    );
  }
}
