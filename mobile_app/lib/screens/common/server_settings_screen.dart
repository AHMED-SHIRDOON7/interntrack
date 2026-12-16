import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config.dart';
import '../../providers/auth_provider.dart';
import '../../services/server_config.dart';
import '../../utils/ui.dart';
import '../../widgets/common.dart';

/// "Server URL" setting: where the PHP API runs (laptop IP on the Wi-Fi), with
/// "Test connection", and the offline demo-mode switch. Saved on the phone, used at once.
class ServerSettingsScreen extends StatefulWidget {
  const ServerSettingsScreen({super.key});

  @override
  State<ServerSettingsScreen> createState() => _ServerSettingsScreenState();
}

class _ServerSettingsScreenState extends State<ServerSettingsScreen> {
  late final _url = TextEditingController(text: ServerConfig.baseUrl);
  late bool _mock = ServerConfig.useMock;
  bool _testing = false;
  ConnectionResult? _result;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  String get _normalized => ServerConfig.normalize(_url.text);

  Future<void> _test() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _testing = true;
      _result = null;
    });
    final r = await ServerConfig.test(_url.text);
    if (!mounted) return;
    setState(() {
      _testing = false;
      _result = r;
    });
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final changed = _normalized != ServerConfig.baseUrl || _mock != ServerConfig.useMock;
    if (!changed) {
      Navigator.pop(context);
      return;
    }
    final auth = context.read<AuthProvider>();
    if (auth.isLoggedIn) {
      final ok = await confirm(context, 'Change server?',
          'You will be logged out, because your account lives on the current server. Continue?',
          confirmLabel: 'Change & log out', icon: Icons.dns_rounded);
      if (!ok || !mounted) return;
    }
    await ServerConfig.save(_url.text);
    await ServerConfig.setUseMock(_mock);
    if (auth.isLoggedIn) {
      if (mounted) Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst);
      await auth.logout();
    } else if (mounted) {
      Navigator.pop(context, true);
    }
    showMsg(null, _mock ? 'Demo mode is on (offline data)' : 'Server saved: ${ServerConfig.baseUrl}');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final r = _result;
    return Scaffold(
      appBar: AppBar(title: const Text('Server URL')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FormSection(
            title: 'API server',
            icon: Icons.dns_outlined,
            children: [
              AppField(
                controller: _url,
                label: 'Server URL',
                icon: Icons.link_rounded,
                keyboard: TextInputType.url,
                hint: 'http://192.168.1.10/internship_api/index.php',
                helper: 'You can also type only the IP address, e.g. 192.168.1.10',
                enabled: !_mock,
                onChanged: (_) => setState(() => _result = null),
              ),
              if (!_mock)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text('Will use: $_normalized', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                ),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _mock || _testing ? null : _test,
                    icon: _testing
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.wifi_tethering_rounded),
                    label: const Text('Test connection'),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _mock
                      ? null
                      : () => setState(() {
                            _url.text = AppConfig.defaultBaseUrl;
                            _result = null;
                          }),
                  child: const Text('Default'),
                ),
              ]),
              if (r != null) ...[
                const SizedBox(height: 12),
                NoticeCard(
                  secondary: !r.ok,
                  icon: r.ok ? Icons.check_circle_rounded : Icons.wifi_off_rounded,
                  title: r.ok ? 'Connection OK' : 'Connection failed',
                  message: r.message,
                ),
              ],
              const SizedBox(height: 8),
            ],
          ).staggered(0),
          Card(
            child: SwitchListTile(
              secondary: const Icon(Icons.science_outlined),
              title: const Text('Demo mode (offline)'),
              subtitle: const Text('Uses built-in sample data instead of the server. Data resets when the app restarts.'),
              value: _mock,
              onChanged: (v) => setState(() => _mock = v),
            ),
          ).staggered(1),
          const SizedBox(height: 8),
          const NoticeCard(
            icon: Icons.tips_and_updates_outlined,
            title: 'How to find the address',
            message: '1. Start Apache and MySQL in XAMPP on the laptop.\n'
                '2. On the laptop run "ipconfig" and copy the Wi-Fi IPv4 address.\n'
                '3. Connect the phone to the same Wi-Fi and enter that IP here.\n'
                'Android emulator: use 10.0.2.2',
          ).staggered(2),
          const SizedBox(height: 16),
          FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save_rounded), label: const Text('Save')).staggered(3),
        ],
      ),
    );
  }
}
