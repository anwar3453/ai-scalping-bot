import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/trading_models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  final ApiService api;
  final DashboardSnapshot snapshot;
  final void Function(DashboardSnapshot next) onSnapshot;
  final Future<void> Function() onLogout;
  final Future<void> Function() onTestAllSymbols;

  const SettingsScreen({
    super.key,
    required this.api,
    required this.snapshot,
    required this.onSnapshot,
    required this.onLogout,
    required this.onTestAllSymbols,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _brokerCtrl;
  late final TextEditingController _serverCtrl;
  late final TextEditingController _loginCtrl;
  final _mt5PassCtrl = TextEditingController();
  late final TextEditingController _apiUrlCtrl;
  late String _accountMode;
  bool _saving = false;
  bool _syncingSymbols = false;
  String? _statusMsg;

  @override
  void initState() {
    super.initState();
    _brokerCtrl = TextEditingController(text: widget.snapshot.mt5.brokerName);
    _serverCtrl = TextEditingController(text: widget.snapshot.mt5.server);
    _loginCtrl = TextEditingController(text: widget.snapshot.mt5.login);
    _apiUrlCtrl = TextEditingController(text: widget.api.baseUrl);
    _accountMode = widget.snapshot.mt5.accountMode;
  }

  @override
  void dispose() {
    _brokerCtrl.dispose();
    _serverCtrl.dispose();
    _loginCtrl.dispose();
    _mt5PassCtrl.dispose();
    _apiUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveMt5() async {
    bool confirmed = false;
    if (_accountMode == 'REAL' && widget.snapshot.mt5.accountMode != 'REAL') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Confirm REAL Account'),
          content: const Text('REAL mode trades live funds via your Windows VPS MT5 EA. Continue?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.sellRedDark),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm REAL'),
            ),
          ],
        ),
      );
      if (ok != true) return;
      confirmed = true;
    }

    setState(() {
      _saving = true;
      _statusMsg = null;
    });
    try {
      await widget.api.setBaseUrl(_apiUrlCtrl.text);
      final next = await widget.api.updateMt5Config(
        brokerName: _brokerCtrl.text.trim(),
        server: _serverCtrl.text.trim(),
        login: _loginCtrl.text.trim(),
        password: _mt5PassCtrl.text,
        accountMode: _accountMode,
        confirmRealTrading: confirmed,
      );
      _mt5PassCtrl.clear();
      widget.onSnapshot(next);
      setState(() => _statusMsg = 'Saved securely (MT5 password encrypted on server).');
    } catch (e) {
      setState(() => _statusMsg = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _refreshSymbols() async {
    setState(() {
      _syncingSymbols = true;
      _statusMsg = null;
    });
    try {
      final next = await widget.api.refreshMt5Symbols();
      widget.onSnapshot(next);
      setState(() => _statusMsg = 'Synced ${next.availableSymbols.length} broker instruments.');
    } catch (e) {
      setState(() => _statusMsg = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _syncingSymbols = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mt5 = widget.snapshot.mt5;
    final user = widget.snapshot.user;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('MT5 Connection (Defaults to EXNESS DEMO)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 10),
                TextField(controller: _apiUrlCtrl, decoration: const InputDecoration(labelText: 'Backend API URL')),
                const SizedBox(height: 10),
                TextField(controller: _brokerCtrl, decoration: const InputDecoration(labelText: 'Broker Name')),
                const SizedBox(height: 10),
                TextField(controller: _serverCtrl, decoration: const InputDecoration(labelText: 'Broker Server (e.g. Exness-MT5Trial)')),
                const SizedBox(height: 10),
                TextField(controller: _loginCtrl, decoration: const InputDecoration(labelText: 'MT5 Login ID')),
                const SizedBox(height: 10),
                TextField(
                  controller: _mt5PassCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: mt5.hasSavedPassword ? 'MT5 Password (Encrypted on server)' : 'MT5 Password',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Text('DEMO'),
                        selected: _accountMode == 'DEMO',
                        onSelected: (_) => setState(() => _accountMode = 'DEMO'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: const Text('REAL'),
                        selected: _accountMode == 'REAL',
                        onSelected: (_) => setState(() => _accountMode = 'REAL'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_statusMsg != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(_statusMsg!, style: const TextStyle(color: AppColors.gold, fontSize: 12)),
                  ),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: AppColors.background),
                    onPressed: _saving ? null : _saveMt5,
                    child: Text(_saving ? 'Saving...' : 'Save MT5 Settings'),
                  ),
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
                const Text('Broker Symbol Discovery & EXNESS DEMO Verification',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text(
                  'Catalog Source: ${mt5.symbolCatalogSource} · ${mt5.totalAvailableSymbols} Instruments Available',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.sync, size: 16, color: AppColors.gold),
                        label: Text(_syncingSymbols ? 'Syncing...' : 'Sync MT5 Symbols',
                            style: const TextStyle(color: AppColors.gold, fontSize: 12)),
                        onPressed: _syncingSymbols ? null : _refreshSymbols,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.verified_outlined, size: 16, color: AppColors.buyGreen),
                        label: const Text('Test All (DEMO)',
                            style: TextStyle(color: AppColors.buyGreen, fontSize: 12)),
                        onPressed: widget.onTestAllSymbols,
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
                const Text('Windows VPS Expert Advisor Token', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                const Text(
                  'Attach AI_Scalping_Bot.mq5 to MetaTrader 5 on Windows VPS and paste this EA Token:',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 8),
                SelectableText(mt5.eaToken, style: const TextStyle(color: AppColors.gold, fontSize: 12)),
                const SizedBox(height: 6),
                TextButton.icon(
                  icon: const Icon(Icons.copy, size: 16),
                  label: const Text('Copy EA Token'),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: mt5.eaToken));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('EA Token copied')),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            title: Text(user.fullName),
            subtitle: Text(user.email),
            trailing: TextButton.icon(
              icon: const Icon(Icons.logout, color: AppColors.sellRed),
              label: const Text('Logout', style: TextStyle(color: AppColors.sellRed)),
              onPressed: widget.onLogout,
            ),
          ),
        ),
      ],
    );
  }
}
