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
  String? _error;
  String? _success;

  final _fullNameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _recoveryCtrl = TextEditingController();
  late final TextEditingController _serverUrlCtrl;

  @override
  void initState() {
    super.initState();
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
      _success = null;
    });

    try {
      await widget.api.setBaseUrl(_serverUrlCtrl.text);
      if (_mode == _AuthMode.login) {
        final snap = await widget.api.login(
          email: _emailCtrl.text,
          password: _passwordCtrl.text,
        );
        widget.onAuthenticated(snap);
      } else if (_mode == _AuthMode.register) {
        final snap = await widget.api.register(
          fullName: _fullNameCtrl.text,
          email: _emailCtrl.text,
          password: _passwordCtrl.text,
          recoveryCode: _recoveryCtrl.text,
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
    } catch (err) {
      setState(() => _error = err.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.bolt_rounded, color: AppColors.gold, size: 32),
                          SizedBox(width: 10),
                          Column(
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
                                style: TextStyle(fontSize: 12, color: AppColors.gold),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      SegmentedButton<_AuthMode>(
                        segments: const [
                          ButtonSegment(value: _AuthMode.login, label: Text('Login')),
                          ButtonSegment(value: _AuthMode.register, label: Text('Register')),
                          ButtonSegment(value: _AuthMode.forgot, label: Text('Reset')),
                        ],
                        selected: {_mode},
                        onSelectionChanged: (val) => setState(() {
                          _mode = val.first;
                          _error = null;
                          _success = null;
                        }),
                      ),
                      const SizedBox(height: 16),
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
                          labelText: _mode == _AuthMode.forgot ? 'New Password (min 8)' : 'Password',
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
                      const SizedBox(height: 12),
                      TextField(
                        controller: _serverUrlCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Backend API Server URL',
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.sellRed.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.sellRed.withOpacity(0.5)),
                          ),
                          child: Text(
                            _error!,
                            style: const TextStyle(color: AppColors.sellRed, fontSize: 12),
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
                                    ? 'Sign In'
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
