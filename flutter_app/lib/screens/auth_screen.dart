import 'package:flutter/material.dart';
import '../models/trading_models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

enum _AuthMode { login, register, forgot }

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

class _AuthScreenState extends State<AuthScreen> {
  _AuthMode _mode = _AuthMode.login;
  bool _loading = false;
  late bool _useLocalDemo;
  String? _error;
  bool _isHtmlRedirectError = false;
  String? _success;

  final _fullNameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _recoveryCtrl = TextEditingController();
  late final TextEditingController _serverUrlCtrl;

  @override
  void initState() {
    super.initState();
    _useLocalDemo = widget.api.useLocalDemo;
    _serverUrlCtrl = TextEditingController(text: widget.api.baseUrl);
  }

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _recoveryCtrl.dispose();
    _serverUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
      _isHtmlRedirectError = false;
      _success = null;
    });

    try {
      await widget.api.setLocalDemoMode(_useLocalDemo);
      if (!_useLocalDemo) {
        await widget.api.setBaseUrl(_serverUrlCtrl.text);
      }

      if (_mode == _AuthMode.login) {
        final email = _emailCtrl.text.trim().isEmpty && _useLocalDemo
            ? 'demo@exness.local'
            : _emailCtrl.text;
        final pass = _passwordCtrl.text.isEmpty && _useLocalDemo ? 'demo1234' : _passwordCtrl.text;
        final snap = await widget.api.login(email: email, password: pass);
        widget.onAuthenticated(snap);
      } else if (_mode == _AuthMode.register) {
        final snap = await widget.api.register(
          fullName: _fullNameCtrl.text.trim().isEmpty ? 'Trader' : _fullNameCtrl.text,
          email: _emailCtrl.text.trim().isEmpty ? 'demo@exness.local' : _emailCtrl.text,
          password: _passwordCtrl.text.isEmpty ? 'demo1234' : _passwordCtrl.text,
          recoveryCode: _recoveryCtrl.text.isEmpty ? '1234' : _recoveryCtrl.text,
        );
        widget.onAuthenticated(snap);
      } else {
        final msg = await widget.api.forgotPassword(
          email: _emailCtrl.text,
          recoveryCode: _recoveryCtrl.text,
          newPassword: _passwordCtrl.text,
        );
        setState(() {
          _success = msg;
          _mode = _AuthMode.login;
        });
      }
    } on ApiException catch (err) {
      setState(() {
        _error = err.message;
        _isHtmlRedirectError = err.isHtmlRedirect;
      });
    } catch (err) {
      setState(() => _error = err.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _buildModeTab(_AuthMode mode, String label) {
    final active = _mode == mode;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() {
          _mode = mode;
          _error = null;
          _isHtmlRedirectError = false;
          _success = null;
        }),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active ? AppColors.gold : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: active ? AppColors.background : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.bolt_rounded, color: AppColors.gold, size: 30),
                          SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'AI SCALPING BOT',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  'Dafee Bana – Dafee Cufa · Multi-Symbol MT5',
                                  style: TextStyle(fontSize: 11.5, color: AppColors.gold),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceAlt,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            _buildModeTab(_AuthMode.login, 'Login'),
                            _buildModeTab(_AuthMode.register, 'Register'),
                            _buildModeTab(_AuthMode.forgot, 'Reset'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceAlt,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _useLocalDemo
                                ? AppColors.gold.withOpacity(0.45)
                                : AppColors.border,
                          ),
                        ),
                        child: SwitchListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            _useLocalDemo
                                ? 'EXNESS DEMO (On-Device Engine)'
                                : 'Cloud / MT5 VPS Server',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            _useLocalDemo
                                ? 'Runs 24 symbols + AI Hedging directly on phone'
                                : 'Connect to deployed backend & Windows MT5 EA',
                            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                          ),
                          value: _useLocalDemo,
                          activeColor: AppColors.gold,
                          onChanged: (v) => setState(() {
                            _useLocalDemo = v;
                            _error = null;
                            _isHtmlRedirectError = false;
                          }),
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (_mode == _AuthMode.register) ...[
                        TextField(
                          controller: _fullNameCtrl,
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
                      TextField(
                        controller: _passwordCtrl,
                        obscureText: true,
                        decoration: InputDecoration(
                          labelText: _mode == _AuthMode.forgot
                              ? 'New Password (min 8)'
                              : 'Password',
                        ),
                      ),
                      if (_mode != _AuthMode.login) ...[
                        const SizedBox(height: 12),
                        TextField(
                          controller: _recoveryCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Security Recovery PIN / Phrase',
                          ),
                        ),
                      ],
                      if (!_useLocalDemo) ...[
                        const SizedBox(height: 12),
                        TextField(
                          controller: _serverUrlCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Public Backend API Server URL',
                          ),
                        ),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.sellRed.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.sellRed.withOpacity(0.5)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _error!,
                                style: const TextStyle(color: AppColors.sellRed, fontSize: 12),
                              ),
                              if (_isHtmlRedirectError && !_useLocalDemo) ...[
                                const SizedBox(height: 8),
                                OutlinedButton(
                                  onPressed: () {
                                    setState(() {
                                      _useLocalDemo = true;
                                      _error = null;
                                      _isHtmlRedirectError = false;
                                    });
                                    _submit();
                                  },
                                  child: const Text('Switch to On-Device EXNESS DEMO'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      if (_success != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.buyGreen.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.buyGreen.withOpacity(0.5)),
                          ),
                          child: Text(
                            _success!,
                            style: const TextStyle(color: AppColors.buyGreen, fontSize: 12),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _loading ? null : _submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.gold,
                          foregroundColor: AppColors.background,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: _loading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.background,
                                ),
                              )
                            : Text(
                                _mode == _AuthMode.login
                                    ? (_useLocalDemo ? 'Enter EXNESS DEMO' : 'Sign In')
                                    : _mode == _AuthMode.register
                                        ? 'Create Account'
                                        : 'Reset Password',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
