import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';
import '../models/trading_models.dart';
import 'local_demo_engine.dart';

class ApiException implements Exception {
  final String message;
  final int statusCode;
  final bool isHtmlRedirect;

  ApiException(this.message, [this.statusCode = 400, this.isHtmlRedirect = false]);

  @override
  String toString() => message;
}

class HistoryResponse {
  final List<TradeRecord> trades;
  final List<SymbolPerformanceStats> symbolStats;
  final int totalCount;
  final int closedCount;
  final double totalProfit;
  final double totalLoss;
  final double winRate;

  const HistoryResponse({
    required this.trades,
    required this.symbolStats,
    required this.totalCount,
    required this.closedCount,
    required this.totalProfit,
    required this.totalLoss,
    required this.winRate,
  });
}

class ApiService {
  static const String defaultBaseUrl =
      'https://ais-dev-5njlp6t4wnvosp5i4vuiiw-90540889652.europe-west3.run.app';
  static const String _tokenKey = 'ai_scalping_bot_jwt';
  static const String _baseUrlKey = 'ai_scalping_bot_base_url';
  static const String _localModeKey = 'ai_scalping_bot_local_demo';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  final LocalExnessDemoEngine _localEngine = LocalExnessDemoEngine();

  String _baseUrl = defaultBaseUrl;
  String? _token;
  bool _useLocalDemo = true;

  String get baseUrl => _baseUrl;
  String? get token => _token;
  bool get useLocalDemo => _useLocalDemo;
  Stream<DashboardSnapshot> get localSnapshots => _localEngine.snapshots;

  Future<void> init() async {
    _token = await _storage.read(key: _tokenKey);
    final savedUrl = await _storage.read(key: _baseUrlKey);
    if (savedUrl != null && savedUrl.trim().isNotEmpty) {
      _baseUrl = _normalizeBaseUrl(savedUrl);
    }
    final localFlag = await _storage.read(key: _localModeKey);
    if (localFlag == 'false') {
      _useLocalDemo = false;
    } else {
      _useLocalDemo = true;
    }
  }

  Future<void> setLocalDemoMode(bool enabled) async {
    _useLocalDemo = enabled;
    await _storage.write(key: _localModeKey, value: enabled ? 'true' : 'false');
    if (!enabled) {
      _localEngine.stopTicker();
    }
  }

  String _normalizeBaseUrl(String raw) {
    var trimmed = raw.trim();
    if (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  Future<void> setBaseUrl(String url) async {
    _baseUrl = _normalizeBaseUrl(url);
    await _storage.write(key: _baseUrlKey, value: _baseUrl);
  }

  Future<void> _saveToken(String token) async {
    _token = token;
    await _storage.write(key: _tokenKey, value: token);
  }

  Future<void> clearToken() async {
    _token = null;
    await _storage.delete(key: _tokenKey);
  }

  Map<String, String> _headers({bool jsonBody = true}) {
    final headers = <String, String>{};
    if (jsonBody) headers['Content-Type'] = 'application/json';
    if (_token != null && _token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_token';
    }
    return headers;
  }

  Map<String, dynamic> _decodeResponse(http.Response res) {
    final trimmed = res.body.trimLeft();
    if (trimmed.startsWith('<')) {
      throw ApiException(
        'Server URL returned an HTML login page instead of API JSON. Private AI Studio Dev URLs require browser login — use On-Device EXNESS DEMO or a public deployed backend URL.',
        res.statusCode,
        true,
      );
    }

    Map<String, dynamic> data = {};
    if (trimmed.isNotEmpty) {
      try {
        final parsed = jsonDecode(res.body);
        if (parsed is Map<String, dynamic>) {
          data = parsed;
        }
      } catch (_) {
        throw ApiException('Invalid server response (${res.statusCode}).', res.statusCode);
      }
    }
    if (res.statusCode >= 400) {
      final msg = (data['error'] ?? 'Request failed (${res.statusCode})').toString();
      throw ApiException(msg, res.statusCode);
    }
    return data;
  }

  Future<DashboardSnapshot> login({
    required String email,
    required String password,
  }) async {
    if (_useLocalDemo) {
      await _saveToken('local_demo_jwt');
      return _localEngine.login(email: email, password: password);
    }
    final res = await http
        .post(
          Uri.parse('$_baseUrl/api/auth/login'),
          headers: _headers(),
          body: jsonEncode({'email': email.trim(), 'password': password}),
        )
        .timeout(const Duration(seconds: 12));
    final data = _decodeResponse(res);
    final jwt = (data['token'] ?? '').toString();
    if (jwt.isEmpty) throw ApiException('Missing session token.');
    await _saveToken(jwt);
    return DashboardSnapshot.fromJson(data['snapshot'] as Map<String, dynamic>);
  }

  Future<DashboardSnapshot> register({
    required String fullName,
    required String email,
    required String password,
    required String recoveryCode,
  }) async {
    if (_useLocalDemo) {
      await _saveToken('local_demo_jwt');
      return _localEngine.register(
        fullName: fullName,
        email: email,
        password: password,
        recoveryCode: recoveryCode,
      );
    }
    final res = await http
        .post(
          Uri.parse('$_baseUrl/api/auth/register'),
          headers: _headers(),
          body: jsonEncode({
            'fullName': fullName.trim(),
            'email': email.trim(),
            'password': password,
            'recoveryCode': recoveryCode.trim(),
          }),
        )
        .timeout(const Duration(seconds: 12));
    final data = _decodeResponse(res);
    final jwt = (data['token'] ?? '').toString();
    if (jwt.isEmpty) throw ApiException('Missing session token.');
    await _saveToken(jwt);
    return DashboardSnapshot.fromJson(data['snapshot'] as Map<String, dynamic>);
  }

  Future<String> forgotPassword({
    required String email,
    required String recoveryCode,
    required String newPassword,
  }) async {
    if (_useLocalDemo) {
      return _localEngine.forgotPassword(
        email: email,
        recoveryCode: recoveryCode,
        newPassword: newPassword,
      );
    }
    final res = await http
        .post(
          Uri.parse('$_baseUrl/api/auth/forgot-password'),
          headers: _headers(),
          body: jsonEncode({
            'email': email.trim(),
            'recoveryCode': recoveryCode.trim(),
            'newPassword': newPassword,
          }),
        )
        .timeout(const Duration(seconds: 12));
    final data = _decodeResponse(res);
    return (data['message'] ?? 'Password reset completed.').toString();
  }

  Future<void> logout() async {
    _localEngine.stopTicker();
    try {
      if (!_useLocalDemo && _token != null) {
        await http.post(Uri.parse('$_baseUrl/api/auth/logout'), headers: _headers());
      }
    } catch (_) {
      // Clear local session regardless of network availability
    } finally {
      await clearToken();
    }
  }

  Future<DashboardSnapshot> getDashboard({String? timeframe, String? symbol}) async {
    if (_useLocalDemo) {
      if (symbol != null) _localEngine.setActiveSymbol(symbol);
      if (timeframe != null) _localEngine.updateRisk({'timeframe': timeframe});
      _localEngine.startTicker();
      return _localEngine.buildSnapshot();
    }
    final params = <String, String>{};
    if (timeframe != null) params['timeframe'] = timeframe;
    if (symbol != null) params['symbol'] = symbol;
    final uri =
        Uri.parse('$_baseUrl/api/dashboard').replace(queryParameters: params.isEmpty ? null : params);
    final res = await http.get(uri, headers: _headers(jsonBody: false));
    final data = _decodeResponse(res);
    return DashboardSnapshot.fromJson(data);
  }

  Future<DashboardSnapshot> setActiveSymbol(String symbol) async {
    if (_useLocalDemo) {
      return _localEngine.setActiveSymbol(symbol);
    }
    final res = await http.put(
      Uri.parse('$_baseUrl/api/symbols/active'),
      headers: _headers(),
      body: jsonEncode({'symbol': symbol}),
    );
    final data = _decodeResponse(res);
    return DashboardSnapshot.fromJson(data['snapshot'] as Map<String, dynamic>);
  }

  Future<DashboardSnapshot> updateSymbolSettings(
    String symbol,
    Map<String, dynamic> patch,
  ) async {
    if (_useLocalDemo) {
      return _localEngine.updateSymbolSettings(symbol, patch);
    }
    final res = await http.put(
      Uri.parse('$_baseUrl/api/symbols/${Uri.encodeComponent(symbol)}/settings'),
      headers: _headers(),
      body: jsonEncode(patch),
    );
    final data = _decodeResponse(res);
    return DashboardSnapshot.fromJson(data['snapshot'] as Map<String, dynamic>);
  }

  Future<DashboardSnapshot> refreshSymbols() async {
    if (_useLocalDemo) {
      return _localEngine.buildSnapshot();
    }
    final res = await http.post(
      Uri.parse('$_baseUrl/api/mt5/refresh-symbols'),
      headers: _headers(),
      body: jsonEncode({}),
    );
    final data = _decodeResponse(res);
    return DashboardSnapshot.fromJson(data['snapshot'] as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> testAllDemoSymbols() async {
    if (_useLocalDemo) {
      return _localEngine.testAllDemoSymbols();
    }
    final res = await http.post(
      Uri.parse('$_baseUrl/api/mt5/test-all-symbols'),
      headers: _headers(),
      body: jsonEncode({}),
    );
    return _decodeResponse(res);
  }

  Future<DashboardSnapshot> openManualTrade({
    required String side,
    double? lotSize,
    String? symbol,
  }) async {
    if (_useLocalDemo) {
      return _localEngine.openManualTrade(side: side, lotSize: lotSize, symbol: symbol);
    }
    final payload = <String, dynamic>{'side': side};
    if (lotSize != null) payload['lotSize'] = lotSize;
    if (symbol != null) payload['symbol'] = symbol;
    final res = await http.post(
      Uri.parse('$_baseUrl/api/trade/manual'),
      headers: _headers(),
      body: jsonEncode(payload),
    );
    final data = _decodeResponse(res);
    return DashboardSnapshot.fromJson(data['snapshot'] as Map<String, dynamic>);
  }

  Future<DashboardSnapshot> closeTrade(String tradeId) async {
    if (_useLocalDemo) {
      return _localEngine.closeTrade(tradeId);
    }
    final res = await http.post(
      Uri.parse('$_baseUrl/api/trade/close'),
      headers: _headers(),
      body: jsonEncode({'tradeId': tradeId}),
    );
    final data = _decodeResponse(res);
    return DashboardSnapshot.fromJson(data['snapshot'] as Map<String, dynamic>);
  }

  Future<DashboardSnapshot> closeAllTrades() async {
    if (_useLocalDemo) {
      return _localEngine.closeAllTrades();
    }
    final res = await http.post(
      Uri.parse('$_baseUrl/api/trade/close-all'),
      headers: _headers(),
      body: jsonEncode({}),
    );
    final data = _decodeResponse(res);
    return DashboardSnapshot.fromJson(data['snapshot'] as Map<String, dynamic>);
  }

  Future<DashboardSnapshot> emergencyStop() async {
    if (_useLocalDemo) {
      return _localEngine.emergencyStop();
    }
    final res = await http.post(
      Uri.parse('$_baseUrl/api/trade/emergency-stop'),
      headers: _headers(),
      body: jsonEncode({}),
    );
    final data = _decodeResponse(res);
    return DashboardSnapshot.fromJson(data['snapshot'] as Map<String, dynamic>);
  }

  Future<DashboardSnapshot> resetEmergencyStop() async {
    if (_useLocalDemo) {
      return _localEngine.resetEmergencyStop();
    }
    final res = await http.post(
      Uri.parse('$_baseUrl/api/trade/reset-emergency'),
      headers: _headers(),
      body: jsonEncode({}),
    );
    final data = _decodeResponse(res);
    return DashboardSnapshot.fromJson(data['snapshot'] as Map<String, dynamic>);
  }

  Future<DashboardSnapshot> updateRisk(Map<String, dynamic> patch) async {
    if (_useLocalDemo) {
      return _localEngine.updateRisk(patch);
    }
    final res = await http.put(
      Uri.parse('$_baseUrl/api/risk'),
      headers: _headers(),
      body: jsonEncode(patch),
    );
    final data = _decodeResponse(res);
    return DashboardSnapshot.fromJson(data['snapshot'] as Map<String, dynamic>);
  }

  Future<DashboardSnapshot> updateMt5Config({
    String? brokerName,
    String? server,
    String? login,
    String? password,
    String? accountMode,
    bool confirmRealTrading = false,
  }) async {
    if (_useLocalDemo) {
      return _localEngine.updateMt5Config(
        brokerName: brokerName,
        server: server,
        login: login,
        accountMode: accountMode,
      );
    }
    final res = await http.put(
      Uri.parse('$_baseUrl/api/mt5/config'),
      headers: _headers(),
      body: jsonEncode({
        if (brokerName != null) 'brokerName': brokerName,
        if (server != null) 'server': server,
        if (login != null) 'login': login,
        if (password != null && password.isNotEmpty) 'password': password,
        if (accountMode != null) 'accountMode': accountMode,
        'confirmRealTrading': confirmRealTrading,
      }),
    );
    final data = _decodeResponse(res);
    return DashboardSnapshot.fromJson(data['snapshot'] as Map<String, dynamic>);
  }

  Future<MT5ConnectionInfo> regenerateEaToken() async {
    if (_useLocalDemo) {
      return _localEngine.regenerateEaToken();
    }
    final res = await http.post(
      Uri.parse('$_baseUrl/api/mt5/regenerate-token'),
      headers: _headers(),
      body: jsonEncode({}),
    );
    final data = _decodeResponse(res);
    return MT5ConnectionInfo.fromJson(data['mt5'] as Map<String, dynamic>);
  }

  Future<HistoryResponse> getHistory({
    String filter = 'ALL',
    String period = 'ALL',
    String symbol = 'ALL',
    String search = '',
    String sortBy = 'openTime',
    String sortDir = 'desc',
  }) async {
    if (_useLocalDemo) {
      final trades = _localEngine.filterHistory(
        filter: filter,
        symbol: symbol,
        search: search,
      );
      final closed = trades.where((t) => t.status == 'CLOSED').toList();
      final totalProfit = closed
          .where((t) => t.profitLoss >= 0)
          .fold<double>(0.0, (s, t) => s + t.profitLoss);
      final totalLoss = closed
          .where((t) => t.profitLoss < 0)
          .fold<double>(0.0, (s, t) => s + t.profitLoss.abs());
      final wins = closed.where((t) => t.profitLoss >= 0).length;
      final snap = _localEngine.buildSnapshot();
      return HistoryResponse(
        trades: trades,
        symbolStats: snap.symbolStats,
        totalCount: trades.length,
        closedCount: closed.length,
        totalProfit: totalProfit,
        totalLoss: totalLoss,
        winRate: closed.isEmpty ? 0.0 : (wins / closed.length) * 100,
      );
    }

    final uri = Uri.parse('$_baseUrl/api/history').replace(queryParameters: {
      'filter': filter,
      'period': period,
      'symbol': symbol,
      'search': search,
      'sortBy': sortBy,
      'sortDir': sortDir,
    });
    final res = await http.get(uri, headers: _headers(jsonBody: false));
    final data = _decodeResponse(res);
    final summary = data['summary'] as Map<String, dynamic>? ?? {};
    final trades = (data['trades'] as List<dynamic>? ?? [])
        .map((e) => TradeRecord.fromJson(e as Map<String, dynamic>))
        .toList();
    final symStats = (data['symbolStats'] as List<dynamic>? ?? [])
        .map((e) => SymbolPerformanceStats.fromJson(e as Map<String, dynamic>))
        .toList();

    return HistoryResponse(
      trades: trades,
      symbolStats: symStats,
      totalCount: (summary['totalCount'] as num?)?.toInt() ?? trades.length,
      closedCount: (summary['closedCount'] as num?)?.toInt() ?? 0,
      totalProfit: (summary['totalProfit'] as num?)?.toDouble() ?? 0.0,
      totalLoss: (summary['totalLoss'] as num?)?.toDouble() ?? 0.0,
      winRate: (summary['winRate'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Future<String> downloadHistoryCsv({String symbol = 'ALL'}) async {
    if (_useLocalDemo) {
      return _localEngine.buildCsv(symbol: symbol);
    }
    final uri = Uri.parse('$_baseUrl/api/history/export').replace(
      queryParameters: {'symbol': symbol},
    );
    final res = await http.get(uri, headers: _headers(jsonBody: false));
    if (res.statusCode >= 400) {
      throw ApiException('Failed to export CSV (${res.statusCode})', res.statusCode);
    }
    return res.body;
  }

  WebSocketChannel connectWebSocket(String timeframe, String symbol) {
    final parsed = Uri.parse(_baseUrl);
    final wsScheme = parsed.scheme == 'https' ? 'wss' : 'ws';
    final wsUri = parsed.replace(
      scheme: wsScheme,
      path: '/ws',
      queryParameters: {
        'token': _token ?? '',
        'timeframe': timeframe,
        'symbol': symbol,
      },
    );
    return WebSocketChannel.connect(wsUri);
  }
}
