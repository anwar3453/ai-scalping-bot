import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../models/trading_models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'ai_trading_screen.dart';
import 'charts_screen.dart';
import 'dashboard_screen.dart';
import 'history_screen.dart';
import 'settings_screen.dart';

class HomeShell extends StatefulWidget {
  final ApiService api;
  final DashboardSnapshot initialSnapshot;
  final VoidCallback onLoggedOut;

  const HomeShell({
    super.key,
    required this.api,
    required this.initialSnapshot,
    required this.onLoggedOut,
  });

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late DashboardSnapshot _snapshot;
  int _tabIndex = 0;
  WebSocketChannel? _channel;
  StreamSubscription? _sub;
  Timer? _reconnectTimer;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _snapshot = widget.initialSnapshot;
    _connectSocket();
  }

  @override
  void dispose() {
    _reconnectTimer?.cancel();
    _sub?.cancel();
    _channel?.sink.close();
    super.dispose();
  }

  void _connectSocket() {
    _reconnectTimer?.cancel();
    _sub?.cancel();
    _channel?.sink.close();
    if (widget.api.useLocalDemo) {
      _sub = widget.api.localSnapshots.listen((snap) {
        if (mounted) {
          setState(() => _snapshot = snap);
        }
      });
      return;
    }
    try {
      _channel = widget.api.connectWebSocket(_snapshot.timeframe, _snapshot.activeSymbol);
      _sub = _channel!.stream.listen(
        (event) {
          try {
            final parsed = jsonDecode(event.toString()) as Map<String, dynamic>;
            if (parsed['type'] == 'snapshot' && parsed['data'] is Map<String, dynamic>) {
              if (mounted) {
                setState(() {
                  _snapshot = DashboardSnapshot.fromJson(parsed['data'] as Map<String, dynamic>);
                });
              }
            }
          } catch (_) {}
        },
        onError: (_) => _scheduleReconnect(),
        onDone: () => _scheduleReconnect(),
      );
    } catch (_) {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) _connectSocket();
    });
  }

  void _applySnapshot(DashboardSnapshot snap, [String? msg]) {
    if (!mounted) return;
    setState(() {
      _snapshot = snap;
      if (msg != null) _statusMessage = msg;
    });
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.sellRed : AppColors.surfaceAlt,
      ),
    );
  }

  Future<void> _selectSymbol(String symbol) async {
    try {
      final snap = await widget.api.setActiveSymbol(symbol);
      _applySnapshot(snap, 'Active instrument: $symbol');
      _channel?.sink.add(jsonEncode({'type': 'SET_SYMBOL', 'symbol': symbol}));
    } catch (e) {
      _showSnack(e.toString(), isError: true);
    }
  }

  Future<void> _changeTimeframe(String tf) async {
    try {
      await widget.api.updateSymbolSettings(_snapshot.activeSymbol, {'timeframe': tf});
      final snap = await widget.api.getDashboard(timeframe: tf, symbol: _snapshot.activeSymbol);
      _applySnapshot(snap);
      _channel?.sink.add(jsonEncode({'type': 'SET_TIMEFRAME', 'timeframe': tf}));
    } catch (e) {
      _showSnack(e.toString(), isError: true);
    }
  }

  Future<void> _openSymbolPicker() async {
    String selectedCat = 'ALL';
    String searchQuery = '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final filtered = _snapshot.availableSymbols.where((s) {
              if (!s.available) return false;
              if (selectedCat != 'ALL' && s.category != selectedCat) return false;
              if (searchQuery.trim().isNotEmpty) {
                final q = searchQuery.trim().toLowerCase();
                if (!s.symbol.toLowerCase().contains(q) &&
                    !s.description.toLowerCase().contains(q) &&
                    !s.category.toLowerCase().contains(q)) {
                  return false;
                }
              }
              return true;
            }).toList();

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.78,
              maxChildSize: 0.92,
              minChildSize: 0.5,
              builder: (_, scrollCtrl) {
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'MT5 Market Watch · Select Symbol',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () async {
                              try {
                                final snap = await widget.api.refreshSymbols();
                                _applySnapshot(snap);
                                setModalState(() {});
                              } catch (e) {
                                _showSnack(e.toString(), isError: true);
                              }
                            },
                            icon: const Icon(Icons.sync, size: 16, color: AppColors.gold),
                            label: const Text('Sync', style: TextStyle(color: AppColors.gold)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        decoration: const InputDecoration(
                          hintText: 'Search XAUUSD, EURUSD, BTCUSD, USOIL, US30...',
                          prefixIcon: Icon(Icons.search, size: 18),
                        ),
                        onChanged: (v) => setModalState(() => searchQuery = v),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 36,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: allAssetCategories.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 6),
                          itemBuilder: (_, idx) {
                            final cat = allAssetCategories[idx];
                            final active = selectedCat == cat;
                            return ChoiceChip(
                              label: Text(cat, style: const TextStyle(fontSize: 11)),
                              selected: active,
                              selectedColor: AppColors.gold,
                              labelStyle: TextStyle(
                                color: active ? AppColors.background : AppColors.textSecondary,
                                fontWeight: FontWeight.bold,
                              ),
                              onSelected: (_) => setModalState(() => selectedCat = cat),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: ListView.separated(
                          controller: scrollCtrl,
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const Divider(color: AppColors.border, height: 1),
                          itemBuilder: (_, idx) {
                            final sym = filtered[idx];
                            final cfg = _snapshot.symbolSettings[sym.symbol];
                            final monitored = cfg?.monitored == true;
                            final isCurrent = sym.symbol == _snapshot.activeSymbol;
                            return ListTile(
                              dense: true,
                              selected: isCurrent,
                              selectedTileColor: AppColors.gold.withOpacity(0.1),
                              title: Row(
                                children: [
                                  Text(
                                    sym.symbol,
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceAlt,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: AppColors.border),
                                    ),
                                    child: Text(
                                      sym.category,
                                      style: const TextStyle(fontSize: 9.5, color: AppColors.textMuted),
                                    ),
                                  ),
                                ],
                              ),
                              subtitle: Text(
                                '${sym.description} · Lot ${sym.minLot.toStringAsFixed(2)}-${sym.maxLot.toStringAsFixed(2)}',
                                style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                              ),
                              trailing: IconButton(
                                icon: Icon(
                                  monitored ? Icons.visibility : Icons.visibility_off_outlined,
                                  color: monitored ? AppColors.gold : AppColors.textMuted,
                                  size: 20,
                                ),
                                onPressed: () async {
                                  try {
                                    final snap = await widget.api.updateSymbolSettings(
                                      sym.symbol,
                                      {'monitored': !monitored},
                                    );
                                    _applySnapshot(snap);
                                    setModalState(() {});
                                  } catch (e) {
                                    _showSnack(e.toString(), isError: true);
                                  }
                                },
                              ),
                              onTap: () {
                                Navigator.of(ctx).pop();
                                _selectSymbol(sym.symbol);
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Future<void> _runAllSymbolTest() async {
    try {
      final res = await widget.api.testAllDemoSymbols();
      if (res['snapshot'] is Map<String, dynamic>) {
        _applySnapshot(DashboardSnapshot.fromJson(res['snapshot'] as Map<String, dynamic>));
      }
      final report = res['report'] as Map<String, dynamic>? ?? {};
      final total = (report['totalTested'] as num?)?.toInt() ?? 0;
      final passed = (report['passedCount'] as num?)?.toInt() ?? 0;
      final results = (report['results'] as List<dynamic>? ?? []);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text('Exness DEMO Verification ($passed/$total PASS)'),
          content: SizedBox(
            width: double.maxFinite,
            height: 340,
            child: ListView.separated(
              itemCount: results.length,
              separatorBuilder: (_, __) => const Divider(color: AppColors.border, height: 8),
              itemBuilder: (_, i) {
                final item = results[i] as Map<String, dynamic>;
                final status = (item['status'] ?? 'PASS').toString();
                final color = status == 'PASS'
                    ? AppColors.buyGreen
                    : status == 'WARN'
                        ? AppColors.gold
                        : AppColors.sellRed;
                return Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${item['symbol']} · ${item['category']}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                          Text(
                            (item['message'] ?? '').toString(),
                            style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      status,
                      style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 11),
                    ),
                  ],
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      _showSnack(e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDemo = _snapshot.mt5.accountMode == 'DEMO';
    final eaConnected = _snapshot.mt5.status == 'EA_CONNECTED';

    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: _openSymbolPicker,
          child: Row(
            children: [
              const Icon(Icons.bolt_rounded, color: AppColors.gold, size: 22),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        _snapshot.activeSymbol,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.keyboard_arrow_down, size: 16, color: AppColors.gold),
                    ],
                  ),
                  Text(
                    '${_snapshot.analysis.bid.toStringAsFixed(_snapshot.analysis.digits)} · ${isDemo ? 'EXNESS DEMO' : 'REAL'}',
                    style: const TextStyle(fontSize: 11, color: AppColors.gold),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Select MT5 Symbol',
            icon: const Icon(Icons.tune_rounded, color: AppColors.gold),
            onPressed: _openSymbolPicker,
          ),
          Container(
            margin: const EdgeInsets.only(right: 12),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: eaConnected
                  ? AppColors.buyGreen.withOpacity(0.15)
                  : AppColors.gold.withOpacity(0.12),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: eaConnected
                    ? AppColors.buyGreen.withOpacity(0.5)
                    : AppColors.gold.withOpacity(0.45),
              ),
            ),
            child: Text(
              eaConnected ? 'MT5 LIVE' : (isDemo ? 'DEMO' : 'OFFLINE'),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: eaConnected ? AppColors.buyGreen : AppColors.gold,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_statusMessage != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              color: AppColors.surfaceAlt,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _statusMessage!,
                      style: const TextStyle(fontSize: 11.5, color: AppColors.goldBright),
                    ),
                  ),
                  InkWell(
                    onTap: () => setState(() => _statusMessage = null),
                    child: const Icon(Icons.close, size: 16, color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
          Expanded(
            child: IndexedStack(
              index: _tabIndex,
              children: [
                DashboardScreen(
                  snapshot: _snapshot,
                  api: widget.api,
                  onSnapshot: _applySnapshot,
                  onSelectSymbol: _selectSymbol,
                  onOpenSymbolPicker: _openSymbolPicker,
                  onError: (msg) => _showSnack(msg, isError: true),
                ),
                AiTradingScreen(
                  snapshot: _snapshot,
                  api: widget.api,
                  onSnapshot: _applySnapshot,
                  onSelectSymbol: _selectSymbol,
                  onOpenSymbolPicker: _openSymbolPicker,
                  onRunAllSymbolTest: _runAllSymbolTest,
                  onError: (msg) => _showSnack(msg, isError: true),
                ),
                ChartsScreen(
                  snapshot: _snapshot,
                  onTimeframeChange: _changeTimeframe,
                  onSelectSymbol: _selectSymbol,
                  onOpenSymbolPicker: _openSymbolPicker,
                ),
                HistoryScreen(
                  api: widget.api,
                  activeSymbol: _snapshot.activeSymbol,
                  availableSymbols: _snapshot.availableSymbols,
                  onError: (msg) => _showSnack(msg, isError: true),
                ),
                SettingsScreen(
                  snapshot: _snapshot,
                  api: widget.api,
                  onSnapshot: _applySnapshot,
                  onRunAllSymbolTest: _runAllSymbolTest,
                  onLoggedOut: widget.onLoggedOut,
                  onMessage: (msg) => _showSnack(msg),
                  onError: (msg) => _showSnack(msg, isError: true),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tabIndex,
        onTap: (idx) => setState(() => _tabIndex = idx),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.dashboard_rounded), label: 'Dashboard'),
          BottomNavigationBarItem(icon: Icon(Icons.smart_toy_rounded), label: 'AI Bot'),
          BottomNavigationBarItem(icon: Icon(Icons.candlestick_chart_rounded), label: 'Charts'),
          BottomNavigationBarItem(icon: Icon(Icons.history_rounded), label: 'History'),
          BottomNavigationBarItem(icon: Icon(Icons.settings_rounded), label: 'Settings'),
        ],
      ),
    );
  }
}
