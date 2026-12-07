import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/trading_models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  final DashboardSnapshot snapshot;
  final ApiService api;
  final void Function(DashboardSnapshot snapshot, [String? msg]) onSnapshot;
  final Future<void> Function() onRunAllSymbolTest;
  final VoidCallback onLoggedOut;
  final void Function(String msg) onMessage;
  final void Function(String msg) onError;

  const SettingsScreen({
    super.key,
    required this.snapshot,
    required this.api,
    required this.onSnapshot,
    required this.onRunAllSymbolTest,
    required this.onLoggedOut,
    required this.onMessage,
    required this.onError,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _brokerCtrl;
  late final TextEditingController _serverCtrl;
  late final TextEditingController _loginCtrl;
  final _mt5PasswordCtrl = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _brokerCtrl = TextEditingController(text: widget.snapshot.mt5.brokerName);
    _serverCtrl = TextEditingController(text: widget.snapshot.mt5.server);
    _loginCtrl = TextEditingController(text: widget.snapshot.mt5.login);
  }

  @override
  void dispose() {
    _brokerCtrl.dispose();
    _serverCtrl.dispose();
    _loginCtrl.dispose();
    _mt5PasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveMt5() async {
    setState(() => _saving = true);
    try {
      final snap = await widget.api.updateMt5Config(
        brokerName: _brokerCtrl.text,
        server: _serverCtrl.text,
        login: _loginCtrl.text,
        password: _mt5PasswordCtrl.text,
      );
      _mt5PasswordCtrl.clear();
      widget.onSnapshot(snap, 'MT5 configuration saved & encrypted');
    } catch (e) {
      widget.onError(e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _syncSymbols() async {
    setState(() => _saving = true);
    try {
      final snap = await widget.api.refreshSymbols();
      widget.onSnapshot(snap, 'Broker symbols refreshed (${snap.availableSymbols.length} instruments)');
    } catch (e) {
      widget.onError(e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _logout() async {
    await widget.api.logout();
    widget.onLoggedOut();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.snapshot;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'MetaTrader 5 Broker Account',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _brokerCtrl,
                  decoration: const InputDecoration(labelText: 'Broker Name (e.g. EXNESS DEMO)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _serverCtrl,
                  decoration: const InputDecoration(labelText: 'MT5 Server (e.g. Exness-MT5Trial)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _loginCtrl,
                  decoration: const InputDecoration(labelText: 'MT5 Login ID'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _mt5PasswordCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: s.mt5.hasSavedPassword
                        ? 'MT5 Password (Encrypted on server)'
                        : 'MT5 Password',
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: _saving ? null : _saveMt5,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.gold,
                    foregroundColor: AppColors.background,
                  ),
                  child: const Text('Save MT5 Credentials'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'MT5 Dynamic Symbol Discovery & Testing',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 6),
                Text(
                  'Catalog Source: ${s.mt5.symbolCatalogSource} · ${s.mt5.totalAvailableSymbols} symbols',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _saving ? null : _syncSymbols,
                        icon: const Icon(Icons.sync, size: 16, color: AppColors.gold),
                        label: const Text('Sync Symbols'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _saving ? null : widget.onRunAllSymbolTest,
                        icon: const Icon(Icons.verified_outlined, size: 16, color: AppColors.gold),
                        label: const Text('Test All'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'MT5 Expert Advisor Bridge Token',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 6),
                Text(
                  'Status: ${s.mt5.status} (${s.mt5.accountMode})',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceAlt,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          s.mt5.eaToken,
                          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.copy, size: 18, color: AppColors.gold),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: s.mt5.eaToken));
                          widget.onMessage('EA API Token copied');
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            title: Text(s.user.fullName, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(s.user.email, style: const TextStyle(color: AppColors.textSecondary)),
            trailing: TextButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout, color: AppColors.sellRed),
              label: const Text('Logout', style: TextStyle(color: AppColors.sellRed)),
            ),
          ),
        ),
      ],
    );
  }
}
