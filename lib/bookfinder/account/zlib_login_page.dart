// Dart imports:
import 'dart:io';

// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Project imports:
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/state/state.dart';
import 'package:openlib/ui/components/snack_bar_widget.dart';

/// Three-way Z-Library authentication screen:
/// 1) Email & password (`/eapi/user/login`)
/// 2) In-app WebView capture of `remix_userid` & `remix_userkey`
/// 3) Direct manual token entry
class ZlibraryLoginPage extends ConsumerStatefulWidget {
  const ZlibraryLoginPage({super.key});

  @override
  ConsumerState<ZlibraryLoginPage> createState() => _ZlibraryLoginPageState();
}

class _ZlibraryLoginPageState extends ConsumerState<ZlibraryLoginPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _userIdController = TextEditingController();
  final _userKeyController = TextEditingController();

  bool _busy = false;
  bool _obscurePassword = true;
  String? _webUrl;
  List<String> _availableUrls = const [];
  InAppWebViewController? _webController;

  @override
  void initState() {
    super.initState();
    _loadDefaultMirror();
  }

  Future<void> _loadDefaultMirror() async {
    final urls = await InstanceManager().enabledUrls(MirrorService.zlibrary);
    if (!mounted || urls.isEmpty) return;
    setState(() {
      _availableUrls = urls;
      _webUrl = urls.first;
    });
  }

  void _selectMirror(String url) {
    if (url == _webUrl) return;
    setState(() => _webUrl = url);
    _webController?.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _userIdController.dispose();
    _userKeyController.dispose();
    super.dispose();
  }

  Future<void> _submitPassword() async {
    final l10n = AppLocalizations.of(context);
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      showSnackBar(context: context, message: l10n.pleaseFillAllFields);
      return;
    }

    setState(() => _busy = true);
    try {
      final service = ref.read(zlibAccountServiceProvider);
      final res = await service.loginWithPassword(
        email: email,
        password: password,
        origin: _webUrl,
      );
      if (!mounted) return;
      ref.invalidate(zlibCredentialsProvider);
      ref.read(zlibQuotaProvider.notifier).setQuota(res.quota);
      showSnackBar(context: context, message: l10n.zlibLoginSuccess);
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      showSnackBar(context: context, message: l10n.zlibLoginFailed('$e'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitToken() async {
    final l10n = AppLocalizations.of(context);
    final userId = _userIdController.text.trim();
    final userKey = _userKeyController.text.trim();
    if (userId.isEmpty || userKey.isEmpty) {
      showSnackBar(context: context, message: l10n.pleaseFillAllFields);
      return;
    }

    setState(() => _busy = true);
    try {
      final service = ref.read(zlibAccountServiceProvider);
      final res = await service.loginWithToken(
        userId: userId,
        userKey: userKey,
        origin: _webUrl,
      );
      if (!mounted) return;
      ref.invalidate(zlibCredentialsProvider);
      ref.read(zlibQuotaProvider.notifier).setQuota(res.quota);
      showSnackBar(context: context, message: l10n.zlibLoginSuccess);
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      showSnackBar(context: context, message: l10n.zlibLoginFailed('$e'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _captureCookiesFromUrl(String? rawUrl) async {
    if (_busy || rawUrl == null || rawUrl.isEmpty) return;
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || uri.host.isEmpty) return;

    try {
      final cookies = await CookieManager.instance().getCookies(
        url: WebUri(rawUrl),
      );
      String? userId;
      String? userKey;
      for (final c in cookies) {
        if (c.name == 'remix_userid' &&
            (c.value?.toString().isNotEmpty ?? false)) {
          userId = c.value.toString();
        } else if (c.name == 'remix_userkey' &&
            (c.value?.toString().isNotEmpty ?? false)) {
          userKey = c.value.toString();
        }
      }
      if (userId == null || userKey == null || !mounted) return;

      setState(() => _busy = true);
      final service = ref.read(zlibAccountServiceProvider);
      final res = await service.loginWithToken(
        userId: userId,
        userKey: userKey,
        origin: '${uri.scheme}://${uri.authority}',
      );
      if (!mounted) return;
      ref.invalidate(zlibCredentialsProvider);
      ref.read(zlibQuotaProvider.notifier).setQuota(res.quota);
      showSnackBar(
          context: context,
          message: AppLocalizations.of(context).zlibLoginSuccess);
      Navigator.of(context).pop(true);
    } catch (_) {
      // Cookie might not be ready yet; manual button can retry.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    setState(() => _busy = true);
    try {
      await ref.read(zlibAccountServiceProvider).logout();
      if (!mounted) return;
      ref.invalidate(zlibCredentialsProvider);
      ref.read(zlibQuotaProvider.notifier).clear();
    } catch (_) {
      if (!mounted) return;
      showSnackBar(context: context, message: AppLocalizations.of(context).signOutFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final credsAsync = ref.watch(zlibCredentialsProvider);
    final quotaAsync = ref.watch(zlibQuotaProvider);
    final webSupported = Platform.isAndroid ||
        Platform.isIOS ||
        Platform.isMacOS ||
        Platform.isWindows;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.zlibLoginTitle),
          bottom: TabBar(
            labelColor: scheme.primary,
            unselectedLabelColor: scheme.onSurfaceVariant,
            indicatorColor: scheme.primary,
            tabs: [
              Tab(text: l10n.zlibPasswordLoginTab),
              Tab(text: l10n.zlibWebLoginTab),
              Tab(text: l10n.zlibTokenLoginTab),
            ],
          ),
        ),
        body: Column(
          children: [
            if (credsAsync.valueOrNull != null)
              Card(
                margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.zlibSignedInAccount(
                                credsAsync.valueOrNull!.email ??
                                    credsAsync.valueOrNull!.userId,
                              ),
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (quotaAsync.valueOrNull != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                quotaAsync.valueOrNull!.isPremium
                                    ? l10n.zlibQuotaPremiumSummary(
                                        quotaAsync.valueOrNull!.used,
                                        quotaAsync.valueOrNull!.limit,
                                        quotaAsync.valueOrNull!.remaining,
                                      )
                                    : l10n.zlibQuotaSummary(
                                        quotaAsync.valueOrNull!.used,
                                        quotaAsync.valueOrNull!.limit,
                                        quotaAsync.valueOrNull!.remaining,
                                      ),
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.zlibRefreshQuota,
                        icon: const Icon(Icons.refresh),
                        onPressed: _busy
                            ? null
                            : () => ref
                                .read(zlibQuotaProvider.notifier)
                                .refresh(origin: _webUrl),
                      ),
                      TextButton(
                        onPressed: _busy ? null : _signOut,
                        child: Text(l10n.zlibSignOutButton),
                      ),
                    ],
                  ),
                ),
              ),
            if (_availableUrls.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: DropdownButtonFormField<String>(
                  key: const Key('zlib-login-mirror-dropdown'),
                  initialValue: _availableUrls.contains(_webUrl)
                      ? _webUrl
                      : _availableUrls.first,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: '当前登录站点',
                    prefixIcon: Icon(Icons.public, size: 18),
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  items: [
                    for (final url in _availableUrls)
                      DropdownMenuItem(
                        value: url,
                        child: Text(
                          Uri.tryParse(url)?.host ?? url,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (val) {
                    if (val != null) _selectMirror(val);
                  },
                ),
              ),
            Expanded(
              child: TabBarView(
                children: [
                  SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            labelText: l10n.zlibEmailLabel,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          decoration: InputDecoration(
                            labelText: l10n.zlibPasswordLabel,
                            suffixIcon: IconButton(
                              key: const Key('zlib-password-visibility-toggle'),
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              tooltip: _obscurePassword ? '显示密码' : '隐藏密码',
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _busy ? null : _submitPassword,
                          child: Text(
                              _busy ? l10n.loading : l10n.zlibSignInButton),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              l10n.zlibWebLoginHint,
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton(
                              onPressed: (_busy || _webController == null)
                                  ? null
                                  : () async {
                                      final current =
                                          await _webController?.getUrl();
                                      await _captureCookiesFromUrl(
                                          current?.toString() ?? _webUrl);
                                    },
                              child: Text(l10n.zlibWebCheckCookieButton),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: (!webSupported || _webUrl == null)
                            ? Center(child: Text(l10n.noMirrorsAvailable))
                            : InAppWebView(
                                initialUrlRequest:
                                    URLRequest(url: WebUri(_webUrl!)),
                                onWebViewCreated: (c) => _webController = c,
                                onLoadStop: (c, url) =>
                                    _captureCookiesFromUrl(url?.toString()),
                              ),
                      ),
                    ],
                  ),
                  SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.zlibTokenLoginHint,
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _userIdController,
                          decoration: InputDecoration(
                            labelText: l10n.zlibUserIdLabel,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _userKeyController,
                          decoration: InputDecoration(
                            labelText: l10n.zlibUserKeyLabel,
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _busy ? null : _submitToken,
                          child: Text(
                              _busy ? l10n.loading : l10n.zlibSignInButton),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
