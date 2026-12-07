import 'dart:io';
import 'package:csv/csv.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/trading_models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class HistoryScreen extends StatefulWidget {
  final ApiService api;
  final List<BrokerSymbol> availableSymbols;
  final List<SymbolPerformanceStats> symbolStats;

  const HistoryScreen({
    super.key,
    required this.api,
    required this.availableSymbols,
    required this.symbolStats,
  });

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String _symbolFilter = 'ALL';
  String _filter = 'ALL';
  String _period = 'ALL';
  String _search = '';
  String _sortBy = 'openTime';
  String _sortDir = 'desc';
  List<TradeRecord> _trades = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  int _digitsFor(String symbol) {
    for (final s in widget.availableSymbols) {
      if (s.symbol == symbol) return s.digits;
    }
    return 2;
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await widget.api.getHistory(
        symbol: _symbolFilter,
        filter: _filter,
        period: _period,
        search: _search,
        sortBy: _sortBy,
        sortDir: _sortDir,
      );
      if (mounted) setState(() => _trades = res);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _exportCsv() async {
    final rows = <List<dynamic>>[
      [
        'Ticket',
        'Symbol',
        'Category',
        'Type',
        'Status',
        'LotSize',
        'EntryPrice',
        'ExitPrice',
        'StopLoss',
        'TakeProfit',
        'OpenTime',
        'CloseTime',
        'ProfitLoss',
        'Reason',
      ],
      ..._trades.map((t) {
        final d = _digitsFor(t.symbol);
        return [
          t.ticket,
          t.symbol,
          t.category,
          t.type,
          t.status,
          t.lotSize.toStringAsFixed(2),
          t.entryPrice.toStringAsFixed(d),
          t.exitPrice?.toStringAsFixed(d) ?? '',
          t.stopLoss.toStringAsFixed(d),
          t.takeProfit.toStringAsFixed(d),
          DateTime.fromMillisecondsSinceEpoch(t.openTime).toIso8601String(),
          t.closeTime != null
              ? DateTime.fromMillisecondsSinceEpoch(t.closeTime!).toIso8601String()
              : '',
          t.profitLoss.toStringAsFixed(2),
          t.reason,
        ];
      }),
    ];

    final csvData = const ListToCsvConverter().convert(rows);
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/ai_scalping_bot_history_${_symbolFilter.toLowerCase()}.csv');
    await file.writeAsString(csvData);
    await Share.shareXFiles([XFile(file.path)], text: 'AI SCALPING BOT Trade History ($_symbolFilter)');
  }

  @override
  Widget build(BuildContext context) {
    final closed = _trades.where((t) => t.status == 'CLOSED').toList();
    final totalProfit = closed.where((t) => t.profitLoss >= 0).fold(0.0, (s, t) => s + t.profitLoss);
    final totalLoss = closed.where((t) => t.profitLoss < 0).fold(0.0, (s, t) => s + t.profitLoss.abs());
    final wins = closed.where((t) => t.profitLoss >= 0).length;
    final winRate = closed.isEmpty ? 0.0 : (wins / closed.length) * 100;
    final fmt = DateFormat('MM/dd HH:mm');

    final symbolOptions = ['ALL', ...widget.availableSymbols.map((s) => s.symbol)];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Profit: +\$${totalProfit.toStringAsFixed(2)}', style: const TextStyle(color: AppColors.buyGreen, fontSize: 12, fontWeight: FontWeight.bold)),
                  Text('Loss: -\$${totalLoss.toStringAsFixed(2)}', style: const TextStyle(color: AppColors.sellRed, fontSize: 12, fontWeight: FontWeight.bold)),
                  Text('Win: ${winRate.toStringAsFixed(1)}%', style: const TextStyle(color: AppColors.gold, fontSize: 12, fontWeight: FontWeight.bold)),
                ],
              ),
              if (widget.symbolStats.isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 54,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: widget.symbolStats.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (_, idx) {
                      final st = widget.symbolStats[idx];
                      final selected = _symbolFilter == st.symbol;
                      return InkWell(
                        onTap: () {
                          _symbolFilter = selected ? 'ALL' : st.symbol;
                          _load();
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: selected ? AppColors.gold.withOpacity(0.18) : AppColors.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: selected ? AppColors.gold : AppColors.border),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${st.symbol} · ${st.totalTrades}T', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                              Text(
                                '${st.winRate.toStringAsFixed(0)}% · ${st.netProfit >= 0 ? '+' : ''}\$${st.netProfit.toStringAsFixed(2)}',
                                style: TextStyle(fontSize: 10, color: st.netProfit >= 0 ? AppColors.buyGreen : AppColors.sellRed),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: ['ALL', 'BUY', 'SELL', 'OPEN', 'CLOSED'].map((f) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(f),
                        selected: _filter == f,
                        selectedColor: AppColors.gold,
                        onSelected: (_) {
                          _filter = f;
                          _load();
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      decoration: const InputDecoration(hintText: 'Search ticket, symbol, reason...', isDense: true),
                      onChanged: (v) {
                        _search = v;
                        _load();
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                  DropdownButton<String>(
                    value: symbolOptions.contains(_symbolFilter) ? _symbolFilter : 'ALL',
                    items: symbolOptions
                        .map((sym) => DropdownMenuItem(value: sym, child: Text(sym, style: const TextStyle(fontSize: 11))))
                        .toList(),
                    onChanged: (sym) {
                      if (sym != null) {
                        _symbolFilter = sym;
                        _load();
                      }
                    },
                  ),
                  const SizedBox(width: 4),
                  DropdownButton<String>(
                    value: _period,
                    items: ['ALL', 'DAILY', 'WEEKLY', 'MONTHLY']
                        .map((p) => DropdownMenuItem(value: p, child: Text(p, style: const TextStyle(fontSize: 11))))
                        .toList(),
                    onChanged: (p) {
                      if (p != null) {
                        _period = p;
                        _load();
                      }
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.download, color: AppColors.gold),
                    onPressed: _trades.isEmpty ? null : _exportCsv,
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: AppColors.gold))
              : _trades.isEmpty
                  ? const Center(child: Text('No trade history yet.', style: TextStyle(color: AppColors.textMuted)))
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: _trades.length,
                      itemBuilder: (_, idx) {
                        final t = _trades[idx];
                        final d = _digitsFor(t.symbol);
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            title: Text(
                              '${t.symbol} · ${t.type} ${t.lotSize.toStringAsFixed(2)} · #${t.ticket}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: t.type == 'BUY' ? AppColors.buyGreen : AppColors.sellRed,
                              ),
                            ),
                            subtitle: Text(
                              'Entry ${t.entryPrice.toStringAsFixed(d)} -> ${t.exitPrice?.toStringAsFixed(d) ?? t.currentPrice.toStringAsFixed(d)} · ${fmt.format(DateTime.fromMillisecondsSinceEpoch(t.openTime))}\n${t.reason}',
                              style: const TextStyle(fontSize: 11),
                            ),
                            trailing: Text(
                              '${t.profitLoss >= 0 ? '+' : ''}\$${t.profitLoss.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: t.profitLoss >= 0 ? AppColors.buyGreen : AppColors.sellRed,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}
