import 'package:flutter/material.dart';
import 'models/trading_models.dart';
import 'screens/auth_screen.dart';
import 'screens/home_shell.dart';
import 'services/api_service.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AiScalpingBotApp());
}

class AiScalpingBotApp extends StatefulWidget {
  const AiScalpingBotApp({super.key});

  @override
  State<AiScalpingBotApp> createState() => _AiScalpingBotAppState();
}

class _AiScalpingBotAppState extends State<AiScalpingBotApp> {
  final ApiService _api = ApiService();
  bool _initializing = true;
  DashboardSnapshot? _snapshot;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await _api.init();
    if (_api.token != null && _api.token!.isNotEmpty) {
      try {
        final snap = await _api.getDashboard();
        if (mounted) {
          setState(() {
            _snapshot = snap;
            _initializing = false;
          });
          return;
        }
      } catch (_) {
        await _api.logout();
      }
    }
    if (mounted) setState(() => _initializing = false);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AI SCALPING BOT',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildTheme(),
      home: _initializing
          ? const Scaffold(
              body: Center(child: CircularProgressIndicator(color: AppColors.gold)),
            )
          : _snapshot == null
              ? AuthScreen(
                  api: _api,
                  onAuthenticated: (snap) => setState(() => _snapshot = snap),
                )
              : HomeShell(
                  api: _api,
                  initialSnapshot: _snapshot!,
                  onLoggedOut: () => setState(() => _snapshot = null),
                ),
    );
  }
}
