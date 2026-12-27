// Flutter imports:
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// Project imports:
import 'package:openlib/bookfinder/network/network_config.dart';
import 'package:openlib/l10n/app_localizations.dart';

/// Settings sub-page for IPv4 preference, DNS over HTTPS (DoH), and proxy.
class NetworkSettingsPage extends StatefulWidget {
  const NetworkSettingsPage({super.key});

  @override
  State<NetworkSettingsPage> createState() => _NetworkSettingsPageState();
}

class _NetworkSettingsPageState extends State<NetworkSettingsPage> {
  late NetworkConfig _config;
  late final TextEditingController _dohController;
  late final TextEditingController _hostController;
  late final TextEditingController _portController;
  late final TextEditingController _userController;
  late final TextEditingController _passController;
  bool _saving = false;
  bool _testingDoh = false;
  String? _dohTestResult;

  @override
  void initState() {
    super.initState();
    _config = NetworkConfigService.instance.config;
    _dohController = TextEditingController(text: _config.customDohUrl);
    _hostController = TextEditingController(text: _config.proxyHost);
    _portController = TextEditingController(text: _config.proxyPort.toString());
    _userController = TextEditingController(text: _config.proxyUsername);
    _passController = TextEditingController(text: _config.proxyPassword);
  }

  @override
  void dispose() {
    _dohController.dispose();
    _hostController.dispose();
    _portController.dispose();
    _userController.dispose();
    _passController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final port = int.tryParse(_portController.text.trim()) ?? 7890;
    final next = _config.copyWith(
      customDohUrl: _dohController.text.trim(),
      proxyHost: _hostController.text.trim(),
      proxyPort: port.clamp(1, 65535),
      proxyUsername: _userController.text.trim(),
      proxyPassword: _passController.text,
    );
    if (next.dohPreset == DohPreset.custom &&
        next.customDohUrl.isNotEmpty &&
        !next.customDohUrl.startsWith('https://')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('自定义 DoH 地址必须以 https:// 开头')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await NetworkConfigService.instance.save(next);
      if (!mounted) return;
      setState(() => _config = next);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(NetworkConfigService.instance.sessionOnlyPassword &&
                next.proxyPassword.isNotEmpty
            ? '网络设置已保存，代理密码仅在本次运行期间有效'
            : '网络设置已保存并立即生效')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(NetworkConfigService.instance.recoveryRequired
            ? AppLocalizations.of(context).proxyRecoveryFailed
            : '保存失败，请检查安全存储后重试')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _testDoh() async {
    final dohUrl = _config.dohPreset == DohPreset.custom
        ? _dohController.text.trim()
        : _config.dohPreset.defaultUrl;
    if (!dohUrl.startsWith('https://')) {
      setState(() => _dohTestResult = '请先选择或填写有效的 https:// DoH 地址');
      return;
    }
    setState(() {
      _testingDoh = true;
      _dohTestResult = null;
    });
    try {
      final sw = Stopwatch()..start();
      final addrs = await NetworkConfigService.instance.dohResolver.resolve(
        'example.com',
        dohUrl: dohUrl,
        preferIpv4: _config.preferIpv4,
      );
      sw.stop();
      if (!mounted) return;
      setState(() {
        _dohTestResult = addrs.isEmpty
            ? '未解析到结果，请检查网络或地址'
            : '解析成功（${sw.elapsedMilliseconds}ms）：${addrs.map((e) => e.address).take(2).join(', ')}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _dohTestResult = '测试失败：$e');
    } finally {
      if (mounted) setState(() => _testingDoh = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final eink = scheme.primary == Colors.black &&
        theme.scaffoldBackgroundColor == Colors.white;

    return Scaffold(
      appBar: AppBar(
        title: const Text('网络与代理'),
        actions: [
          TextButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.check, size: 18),
            label: const Text('保存'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          if (NetworkConfigService.instance.recoveryRequired)
            ListTile(
              leading: const Icon(Icons.warning_amber),
              title: Text(AppLocalizations.of(context).proxyRecoveryFailed),
            ),
          Card(
            clipBehavior: Clip.antiAlias,
            child: SwitchListTile(
              key: const Key('network-prefer-ipv4-switch'),
              secondary: Icon(
                Icons.public,
                color: eink ? Colors.black : scheme.primary,
              ),
              title: const Text(
                'IPv4 优先',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text('直连时优先使用 IPv4 地址，避免部分网络 IPv6 超时或不可达'),
              value: _config.preferIpv4,
              onChanged: (val) =>
                  setState(() => _config = _config.copyWith(preferIpv4: val)),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.dns_outlined,
                        color: eink ? Colors.black : scheme.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'DoH（DNS over HTTPS）',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '启用代理时 DNS 由代理端处理；直连时使用 DoH 可降低域名劫持/污染影响。',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<DohPreset>(
                    key: const Key('network-doh-dropdown'),
                    initialValue: _config.dohPreset,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'DoH 服务',
                      isDense: true,
                    ),
                    items: [
                      for (final preset in DohPreset.values)
                        DropdownMenuItem(
                          value: preset,
                          child: Text(preset.displayName),
                        ),
                    ],
                    onChanged: (val) {
                      if (val == null) return;
                      setState(() {
                        _config = _config.copyWith(dohPreset: val);
                        _dohTestResult = null;
                      });
                    },
                  ),
                  if (_config.dohPreset == DohPreset.custom) ...[
                    const SizedBox(height: 10),
                    TextField(
                      key: const Key('network-doh-custom-input'),
                      controller: _dohController,
                      decoration: const InputDecoration(
                        labelText: '自定义 DoH URL',
                        hintText: 'https://dns.example.com/dns-query',
                        isDense: true,
                      ),
                    ),
                  ],
                  if (_config.dohPreset != DohPreset.off) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: _testingDoh ? null : _testDoh,
                          icon: _testingDoh
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.network_check, size: 16),
                          label: const Text('测试解析'),
                        ),
                        const SizedBox(width: 10),
                        if (_dohTestResult != null)
                          Expanded(
                            child: Text(
                              _dohTestResult!,
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.vpn_lock_outlined,
                        color: eink ? Colors.black : scheme.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        '代理设置',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<NetworkProxyType>(
                    key: const Key('network-proxy-type-selector'),
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: NetworkProxyType.none,
                        label: Text('关闭'),
                      ),
                      ButtonSegment(
                        value: NetworkProxyType.http,
                        label: Text('HTTP'),
                      ),
                      ButtonSegment(
                        value: NetworkProxyType.socks5,
                        label: Text('SOCKS5'),
                      ),
                    ],
                    selected: {_config.proxyType},
                    onSelectionChanged: (sel) {
                      if (sel.isEmpty) return;
                      setState(() =>
                          _config = _config.copyWith(proxyType: sel.first));
                    },
                  ),
                  if (_config.proxyType != NetworkProxyType.none) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextField(
                            key: const Key('network-proxy-host-input'),
                            controller: _hostController,
                            decoration: const InputDecoration(
                              labelText: '主机 / IP',
                              hintText: '127.0.0.1',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 1,
                          child: TextField(
                            key: const Key('network-proxy-port-input'),
                            controller: _portController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: const InputDecoration(
                              labelText: '端口',
                              hintText: '7890',
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _userController,
                            decoration: const InputDecoration(
                              labelText: '用户名（可选）',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _passController,
                            obscureText: true,
                            decoration: InputDecoration(
                              helperText: NetworkConfigService.instance.sessionOnlyPassword
                                  ? '重启后需重新输入密码'
                                  : null,
                              errorText: NetworkConfigService.instance.migrationPending
                                  ? '旧密码迁移失败，请重新保存'
                                  : null,
                              labelText: '密码（可选）',
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
