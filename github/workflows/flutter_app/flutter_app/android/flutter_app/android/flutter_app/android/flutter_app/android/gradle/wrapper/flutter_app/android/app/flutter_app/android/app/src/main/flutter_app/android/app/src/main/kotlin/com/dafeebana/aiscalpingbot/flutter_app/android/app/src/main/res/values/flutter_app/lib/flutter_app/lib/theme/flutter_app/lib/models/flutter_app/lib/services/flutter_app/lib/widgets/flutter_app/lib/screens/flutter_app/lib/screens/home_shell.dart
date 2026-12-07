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
  StreamSubscription<dynamic>? _wsSub;
  String _timeframe = 'M1';
  String _activeSymbol = 'XAUUSD';

  @override
  void initState() {
    super.initState();
    _snapshot = widget.initialSnapshot;
    _timeframe = _snapshot.timeframe;
    _activeSymbol = _snapshot.activeSymbol;
    _connectWs();
  }

  void _connectWs() {
    _wsSub?.cancel();
    _channel?.sink.close();
    _channel = widget.api.connectWebSocket(_timeframe, _activeSymbol);
    _wsSub = _channel!.stream.listen((raw) {
      try {
        final map = jsonDecode(raw.toString()) as Map<String, dynamic>;
        if (map['type'] == 'snapshot' && map['data'] != null && mounted) {
          final parsed = DashboardSnapshot.fromJson(map['data'] as Map<String, dynamic>);
          setState(() {
            _snapshot = parsed;
            _activeSymbol = parsed.activeSymbol;
          });
        }
      } catch (_) {}
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    _channel?.sink.close();
    super.dispose();
  }

  Future<void> _runAction(Future<DashboardSnapshot> Function() fn, {String? toast}) async {
    try {
      final next = await fn();
      if (mounted) {
        setState(() {
          _snapshot = next;
          _activeSymbol = next.activeSymbol;
          _timeframe = next.timeframe;
        });
        if (toast != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(toast)));
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _selectSymbol(String symbol) async {
    _activeSymbol = symbol;
    _channel?.sink.add(jsonEncode({'type': 'SET_SYMBOL', 'symbol': symbol}));
    await _runAction(() => widget.api.setActiveSymbol(symbol));
  }

  Future<void> _runDemoTests() async {
    try {
      final res = await widget.api.testAllDemoSymbols();
      if (res['snapshot'] != null && mounted) {
        setState(() {
          _snapshot = DashboardSnapshot.fromJson(res['snapshot'] as Map<String, dynamic>);
        });
      }
      final report = res['report'] as Map<String, dynamic>? ?? {};
      final passed = (report['passedCount'] as num?)?.toInt() ?? 0;
      final total = (report['totalTested'] as num?)?.toInt() ?? 0;
      final broker = (report['brokerName'] ?? 'EXNESS DEMO').toString();
      final allPassed = total > 0 && passed == total;
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text(allPassed ? 'EXNESS DEMO Verification Passed' : 'DEMO Verification Results'),
          content: Text(
            'Tested $total broker instruments across Forex, Metals, Crypto, Commodities, Indices & Other.\n\nPassed: $passed / $total\nBroker: $broker\n\n${allPassed ? 'All available instruments passed spread, ATR SL/TP, and execution checks.' : 'Review symbol spread/ATR settings before live trading.'}',
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: AppColors.background),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  void _openSymbolPicker() {
    String query = '';
    String category = 'ALL';

    showModalBottomSheet<void>(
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
              if (category != 'ALL' && s.category != category) return false;
              if (query.isNotEmpty) {
                final hay = '${s.symbol} ${s.description} ${s.category}'.toLowerCase();
                if (!hay.contains(query.toLowerCase())) return false;
              }
              return true;
            }).toList();

            return SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.78,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Broker Instruments (${_snapshot.availableSymbols.length})',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.gold),
                        ),
                        TextButton.icon(
                          icon: const Icon(Icons.sync, size: 16, color: AppColors.gold),
                          label: const Text('Sync MT5', style: TextStyle(color: AppColors.gold, fontSize: 12)),
                          onPressed: () async {
                            await _runAction(() => widget.api.refreshMt5Symbols(), toast: 'Symbols synced');
                            setModalState(() {});
                          },
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: TextField(
                      decoration: const InputDecoration(
                        hintText: 'Search XAUUSD, BTCUSD, EURUSD, US30...',
                        prefixIcon: Icon(Icons.search, size: 18),
                        isDense: true,
                      ),
                      onChanged: (v) => setModalState(() => query = v.trim()),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      itemCount: allAssetCategories.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (_, idx) {
                        final cat = allAssetCategories[idx];
                        final selected = cat == category;
                        return ChoiceChip(
                          label: Text(cat, style: const TextStyle(fontSize: 11)),
                          selected: selected,
                          selectedColor: AppColors.gold,
                          labelStyle: TextStyle(
                            color: selected ? AppColors.background : AppColors.textPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                          onSelected: (_) => setModalState(() => category = cat),
                        );
                      },
                    ),
                  ),
                  const Divider(height: 16),
                  Expanded(
                    child: ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (_, idx) {
                        final sym = filtered[idx];
                        final cfg = _snapshot.symbolSettings[sym.symbol];
                        final monitored = cfg?.monitored ?? false;
                        final active = sym.symbol == _snapshot.activeSymbol;
                        return ListTile(
                          selected: active,
                          selectedTileColor: AppColors.gold.withOpacity(0.1),
                          title: Text(
                            '${sym.symbol} · ${sym.category}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: active ? AppColors.gold : AppColors.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            '${sym.description} · Lot ${sym.minLot.toStringAsFixed(2)}-${sym.maxLot.toStringAsFixed(2)}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FilterChip(
                                label: const Text('Monitor', style: TextStyle(fontSize: 10)),
                                selected: monitored,
                                selectedColor: AppColors.gold.withOpacity(0.25),
                                onSelected: (val) async {
                                  await _runAction(
                                    () => widget.api.updateSymbolSettings(sym.symbol, {'monitored': val}),
                                  );
                                  setModalState(() {});
                                },
                              ),
                              const SizedBox(width: 4),
                              const Icon(Icons.chevron_right, size: 18),
                            ],
                          ),
                          onTap: () async {
                            Navigator.pop(ctx);
                            await _selectSymbol(sym.symbol);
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
  }

  double _lotFor(String symbol) {
    return _snapshot.symbolSettings[symbol]?.lotSize ?? _snapshot.risk.lotSize;
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['Dashboard', 'AI Trading', 'Charts', 'History', 'Settings'];
    final a = _snapshot.analysis;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titles[_tabIndex], style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            const Text('AI SCALPING BOT · Dafee Bana – Dafee Cufa', style: TextStyle(fontSize: 11, color: AppColors.gold)),
          ],
        ),
        actions: [
          InkWell(
            onTap: _openSymbolPicker,
            child: Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Center(
                child: Text(
                  '${a.symbol} ${a.bid.toStringAsFixed(a.digits)} · ${_snapshot.mt5.accountMode}',
                  style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: [
          DashboardScreen(
            snapshot: _snapshot,
            onToggleAuto: (v) => _runAction(() => widget.api.updateRisk({'autoTrading': v})),
            onManualTrade: (side, symbol) => _runAction(
              () => widget.api.manualTrade(side, _lotFor(symbol), symbol: symbol),
              toast: '$symbol $side order submitted',
            ),
            onCloseTrade: (id) => _runAction(() => widget.api.closeTrade(id)),
            onCloseAll: () => _runAction(() => widget.api.closeAll(), toast: 'Closed all positions'),
            onEmergencyStop: () => _runAction(() => widget.api.emergencyStop(), toast: 'Emergency Stop activated'),
            onResetEmergency: () => _runAction(() => widget.api.resetEmergency()),
            onSelectSymbol: _selectSymbol,
            onOpenSymbolPicker: _openSymbolPicker,
          ),
          AiTradingScreen(
            snapshot: _snapshot,
            onUpdateRisk: (patch) => _runAction(() => widget.api.updateRisk(patch)),
            onUpdateSymbolSettings: (symbol, patch) =>
                _runAction(() => widget.api.updateSymbolSettings(symbol, patch)),
            onManualTrade: (side, symbol) => _runAction(
              () => widget.api.manualTrade(side, _lotFor(symbol), symbol: symbol),
              toast: '$symbol $side order submitted',
            ),
            onCloseAll: () => _runAction(() => widget.api.closeAll()),
            onEmergencyStop: () => _runAction(() => widget.api.emergencyStop()),
            onSwitchMode: (mode, confirmed) => _runAction(() => widget.api.updateMt5Config(
                  brokerName: _snapshot.mt5.brokerName,
                  server: _snapshot.mt5.server,
                  login: _snapshot.mt5.login,
                  accountMode: mode,
                  confirmRealTrading: confirmed,
                )),
            onTestAllSymbols: _runDemoTests,
            onSelectSymbol: _selectSymbol,
            onOpenSymbolPicker: _openSymbolPicker,
          ),
          ChartsScreen(
            snapshot: _snapshot,
            onTimeframeChange: (tf) async {
              _timeframe = tf;
              _channel?.sink.add(jsonEncode({'type': 'SET_TIMEFRAME', 'timeframe': tf}));
              await _runAction(() => widget.api.getDashboard(timeframe: tf, symbol: _activeSymbol));
            },
            onSymbolChange: _selectSymbol,
            onManualTrade: (side, symbol) => _runAction(
              () => widget.api.manualTrade(side, _lotFor(symbol), symbol: symbol),
              toast: '$symbol $side order submitted',
            ),
            onOpenSymbolPicker: _openSymbolPicker,
          ),
          HistoryScreen(
            api: widget.api,
            availableSymbols: _snapshot.availableSymbols,
            symbolStats: _snapshot.symbolStats,
          ),
          SettingsScreen(
            api: widget.api,
            snapshot: _snapshot,
            onSnapshot: (next) => setState(() {
              _snapshot = next;
              _activeSymbol = next.activeSymbol;
            }),
            onLogout: () async {
              await widget.api.logout();
              widget.onLoggedOut();
            },
            onTestAllSymbols: _runDemoTests,
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tabIndex,
        onTap: (idx) => setState(() => _tabIndex = idx),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.dashboard_outlined), label: 'Dashboard'),
          BottomNavigationBarItem(icon: Icon(Icons.auto_graph), label: 'AI Trading'),
          BottomNavigationBarItem(icon: Icon(Icons.candlestick_chart), label: 'Charts'),
          BottomNavigationBarItem(icon: Icon(Icons.history), label: 'History'),
          BottomNavigationBarItem(icon: Icon(Icons.settings_outlined), label: 'Settings'),
        ],
      ),
    );
  }
}
