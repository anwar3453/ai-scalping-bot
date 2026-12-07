import 'package:flutter/material.dart';
import '../models/trading_models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class AuthScreen extends StatefulWidget {
  final ApiService api;
  final void Function(DashboardSnapshot snapshot) onAuthenticated;

  const AuthScreen({
    super.key,
    required this.api,
    required this.onAuthenticated,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

enum _AuthTab { login, register, forgot }

class _AuthScreenState extends State<AuthScreen> {
  _AuthTab _tab = _AuthTab.login;
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _recoveryCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  bool _loading = false;
  String? _error;
  String? _notice;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _recoveryCtrl.dispose();
    _newPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
      _notice = null;
    });
    try {
      if (_tab == _AuthTab.login) {
        final snap = await widget.api.login(_emailCtrl.text.trim(), _passCtrl.text);
        widget.onAuthenticated(snap);
      } else if (_tab == _AuthTab.register) {
        final snap = await widget.api.register(
          _nameCtrl.text.trim(),
          _emailCtrl.text.trim(),
          _passCtrl.text,
          _recoveryCtrl.text.trim(),
        );
        widget.onAuthenticated(snap);
      } else {
        final msg = await widget.api.forgotPassword(
          _emailCtrl.text.trim(),
          _recoveryCtrl.text.trim(),
          _newPassCtrl.text,
        );
        setState(() {
          _notice = msg;
          _tab = _AuthTab.login;
        });
      }
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              const Text(
                'AI SCALPING BOT',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Dafee Bana – Dafee Cufa · XAUUSD MT5 Terminal',
                style: TextStyle(color: AppColors.gold, fontSize: 13),
              ),
              const SizedBox(height: 24),
              SegmentedButton<_AuthTab>(
                segments: const [
                  ButtonSegment(value: _AuthTab.login, label: Text('Login')),
                  ButtonSegment(value: _AuthTab.register, label: Text('Register')),
                  ButtonSegment(value: _AuthTab.forgot, label: Text('Reset')),
                ],
                selected: {_tab},
                onSelectionChanged: (val) => setState(() {
                  _tab = val.first;
                  _error = null;
                  _notice = null;
                }),
              ),
              const SizedBox(height: 20),
              if (_error != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: AppColors.sellRedDark.withOpacity(0.18),
                    border: Border.all(color: AppColors.sellRed),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(_error!, style: const TextStyle(color: Colors.white, fontSize: 12)),
                ),
              if (_notice != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: AppColors.buyGreenDark.withOpacity(0.18),
                    border: Border.all(color: AppColors.buyGreen),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(_notice!, style: const TextStyle(color: Colors.white, fontSize: 12)),
                ),
              if (_tab == _AuthTab.register) ...[
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Full Name'),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email Address'),
              ),
              const SizedBox(height: 12),
              if (_tab != _AuthTab.forgot) ...[
                TextField(
                  controller: _passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password (min 8 chars)'),
                ),
                const SizedBox(height: 12),
              ],
              if (_tab == _AuthTab.register || _tab == _AuthTab.forgot) ...[
                TextField(
                  controller: _recoveryCtrl,
                  decoration: const InputDecoration(labelText: 'Recovery PIN / Phrase'),
                ),
                const SizedBox(height: 12),
              ],
              if (_tab == _AuthTab.forgot) ...[
                TextField(
                  controller: _newPassCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'New Password (min 8 chars)'),
                ),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 8),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.gold,
                    foregroundColor: AppColors.background,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: _loading ? null : _submit,
                  child: Text(
                    _loading
                        ? 'Please wait...'
                        : _tab == _AuthTab.login
                            ? 'Sign In'
                            : _tab == _AuthTab.register
                                ? 'Create Account (EXNESS DEMO)'
                                : 'Reset Password',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
