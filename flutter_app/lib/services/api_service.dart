import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';
import '../models/trading_models.dart';

class ApiService {
  static const String defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://ais-dev-5njlp6t4wnvosp5i4vuiiw-90540889652.europe-west3.run.app',
  );

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  String _baseUrl = defaultBaseUrl;
  String? _token;

  String get baseUrl => _baseUrl;
  String? get token => _token;

  Future<void> init() async {
    final savedUrl = await _secureStorage.read(key: 'api_base_url');
    if (savedUrl != null && savedUrl.isNotEmpty) {
      _baseUrl = savedUrl;
    }
    _token = await _secureStorage.read(key: 'auth_token');
  }

  Future<void> setBaseUrl(String url) async {
    _baseUrl = url.trim().replaceAll(RegExp(r'/+$'), '');
    await _secureStorage.write(key: 'api_base_url', value: _baseUrl);
  }

  Future<void> _saveToken(String? token) async {
    _token = token;
    if (token == null) {
      await _secureStorage.delete(key: 'auth_token');
    } else {
      await _secureStorage.write(key: 'auth_token', value: token);
    }
  }

  Map<String, String> _headers() {
    final map = <String, String>{'Content-Type': 'application/json'};
    if (_token != null && _token!.isNotEmpty) {
      map['Authorization'] = 'Bearer $_token';
    }
    return map;
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse('$_baseUrl$path');
    late http.Response res;
    if (method == 'GET') {
      res = await http.get(uri, headers: _headers());
    } else if (method == 'POST') {
      res = await http.post(uri, headers: _headers(), body: jsonEncode(body ?? {}));
    } else if (method == 'PUT') {
      res = await http.put(uri, headers: _headers(), body: jsonEncode(body ?? {}));
    } else {
      throw Exception('Unsupported method $method');
    }

    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(decoded['error']?.toString() ?? 'Request failed (${res.statusCode})');
    }
    return decoded;
  }

  Future<DashboardSnapshot> login(String email, String password) async {
    final data = await _request('POST', '/api/auth/login', body: {
      'email': email,
      'password': password,
    });
    await _saveToken(data['token'] as String);
    return DashboardSnapshot.fromJson(data['snapshot'] as Map<String, dynamic>);
  }

  Future<DashboardSnapshot> register(
    String fullName,
    String email,
    String password,
    String recoveryCode,
  ) async {
    final data = await _request('POST', '/api/auth/register', body: {
      'fullName': fullName,
      'email': email,
      'password': password,
      'recoveryCode': recoveryCode,
    });
    await _saveToken(data['token'] as String);
    return DashboardSnapshot.fromJson(data['snapshot'] as Map<String, dynamic>);
  }

  Future<String> forgotPassword(String email, String recoveryCode, String newPassword) async {
    final data = await _request('POST', '/api/auth/forgot-password', body: {
      'email': email,
      'recoveryCode': recoveryCode,
      'newPassword': newPassword,
    });
    return (data['message'] ?? 'Password updated').toString();
  }

  Future<void> logout() async {
    try {
      await _request('POST', '/api/auth/logout');
    } finally {
      await _saveToken(null);
    }
  }

  Future<DashboardSnapshot> getDashboard({String? timeframe, String? symbol}) async {
    final params = <String, String>{};
    if (timeframe != null) params['timeframe'] = timeframe;
    if (symbol != null) params['symbol'] = symbol;
    final q = params.isNotEmpty ? '?${Uri(queryParameters: params).query}' : '';
    final data = await _request('GET', '/api/dashboard$q');
    return DashboardSnapshot.fromJson(data);
  }

  Future<DashboardSnapshot> setActiveSymbol(String symbol) async {
    final data = await _request('PUT', '/api/symbols/active', body: {'symbol': symbol});
    return DashboardSnapshot.fromJson(data['snapshot'] as Map<String, dynamic>);
  }

  Future<DashboardSnapshot> updateSymbolSettings(String symbol, Map<String, dynamic> patch) async {
    final data = await _request('PUT', '/api/symbols/${Uri.encodeComponent(symbol)}/settings', body: patch);
    return DashboardSnapshot.fromJson(data['snapshot'] as Map<String, dynamic>);
  }

  Future<DashboardSnapshot> refreshMt5Symbols() async {
    final data = await _request('POST', '/api/mt5/refresh-symbols');
    return DashboardSnapshot.fromJson(data['snapshot'] as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> testAllDemoSymbols() async {
    return _request('POST', '/api/mt5/test-all-symbols');
  }

  Future<DashboardSnapshot> manualTrade(String side, double lotSize, {String? symbol}) async {
    final data = await _request('POST', '/api/trade/manual', body: {
      'side': side,
      'lotSize': lotSize,
      if (symbol != null) 'symbol': symbol,
    });
    return DashboardSnapshot.fromJson(data['snapshot'] as Map<String, dynamic>);
  }

  Future<DashboardSnapshot> closeTrade(String tradeId) async {
    final data = await _request('POST', '/api/trade/close', body: {'tradeId': tradeId});
    return DashboardSnapshot.fromJson(data['snapshot'] as Map<String, dynamic>);
  }

  Future<DashboardSnapshot> closeAll() async {
    final data = await _request('POST', '/api/trade/close-all');
    return DashboardSnapshot.fromJson(data['snapshot'] as Map<String, dynamic>);
  }

  Future<DashboardSnapshot> emergencyStop() async {
    final data = await _request('POST', '/api/trade/emergency-stop');
    return DashboardSnapshot.fromJson(data['snapshot'] as Map<String, dynamic>);
  }

  Future<DashboardSnapshot> resetEmergency() async {
    final data = await _request('POST', '/api/trade/reset-emergency');
    return DashboardSnapshot.fromJson(data['snapshot'] as Map<String, dynamic>);
  }

  Future<DashboardSnapshot> updateRisk(Map<String, dynamic> patch) async {
    final data = await _request('PUT', '/api/risk', body: patch);
    return DashboardSnapshot.fromJson(data['snapshot'] as Map<String, dynamic>);
  }

  Future<DashboardSnapshot> updateMt5Config({
    required String brokerName,
    required String server,
    required String login,
    String? password,
    required String accountMode,
    bool confirmRealTrading = false,
  }) async {
    final data = await _request('PUT', '/api/mt5/config', body: {
      'brokerName': brokerName,
      'server': server,
      'login': login,
      if (password != null && password.isNotEmpty) 'password': password,
      'accountMode': accountMode,
      'confirmRealTrading': confirmRealTrading,
    });
    return DashboardSnapshot.fromJson(data['snapshot'] as Map<String, dynamic>);
  }

  Future<List<TradeRecord>> getHistory({
    String symbol = 'ALL',
    String filter = 'ALL',
    String period = 'ALL',
    String search = '',
    String sortBy = 'openTime',
    String sortDir = 'desc',
  }) async {
    final query = Uri(queryParameters: {
      'symbol': symbol,
      'filter': filter,
      'period': period,
      'search': search,
      'sortBy': sortBy,
      'sortDir': sortDir,
    }).query;
    final data = await _request('GET', '/api/history?$query');
    return (data['trades'] as List<dynamic>)
        .map((e) => TradeRecord.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  WebSocketChannel connectWebSocket(String timeframe, String symbol) {
    final uri = Uri.parse(_baseUrl);
    final wsScheme = uri.scheme == 'https' ? 'wss' : 'ws';
    final wsUri = Uri(
      scheme: wsScheme,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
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
