import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/trading_models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class HistoryScreen extends StatefulWidget {
  final ApiService api;
  final String activeSymbol;
  final List<BrokerSymbol> availableSymbols;
  final void Function(String msg) onError;

  const HistoryScreen({
    super.key,
    required this.api,
    required this.activeSymbol,
    required this.availableSymbols,
    required this.onError,
  });

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String _filter = 'ALL';
  String _period = 'ALL';
  String _symbolFilter = 'ALL';
  String _search = '';
  bool _loading = true;
  HistoryResponse? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await widget.api.getHistory(
        filter: _filter,
        period: _period,
        symbol: _symbolFilter,
        search: _search,
      );
      if (mounted) setState(() => _data = res);
    } catch (e) {
      widget.onError(e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _exportCsv() async {
    try {
      final csv = await widget.api.downloadHistoryCsv(symbol: _symbolFilter);
      final dir = await getTemporaryDirectory();
      final suffix = _symbolFilter == 'ALL' ? 'all' : _symbolFilter.toLowerCase();
      final file = File('${dir.path}/ai_scalping_bot_$suffix.csv');
      await file.writeAsString(csv);
      await Share.shareXFiles([XFile(file.path)], text: 'AI SCALPING BOT Trade History');
    } catch (e) {
      widget.onError(e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('MM-dd HH:mm');
    final symbolChips = <String>{
      'ALL',
      widget.activeSymbol,
      ...widget.availableSymbols.take(8).map((s) => s.symbol),
    }.toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search symbol, ticket, reason...',
                    prefixIcon: Icon(Icons.search, size: 18),
                    isDense: true,
                  ),
                  onSubmitted: (v) {
                    _search = v;
                    _load();
                  },
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                onPressed: _exportCsv,
                icon: const Icon(Icons.download_rounded, color: AppColors.gold),
                tooltip: 'Export CSV',
              ),
              const SizedBox(width: 4),
              IconButton.filledTonal(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded, color: AppColors.gold),
                tooltip: 'Refresh',
              ),
            ],
          ),
        ),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: symbolChips.map((sym) {
              final active = _symbolFilter == sym;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(sym, style: const TextStyle(fontSize: 11)),
                  selected: active,
                  selectedColor: AppColors.gold,
                  labelStyle: TextStyle(
                    color: active ? AppColors.background : AppColors.textSecondary,
                    fontWeight: FontWeight.bold,
                  ),
                  onSelected: (_) {
                    _symbolFilter = sym;
                    _load();
                  },
                ),
              );
            }).toList(),
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            children: [
              for (final f in ['ALL', 'BUY', 'SELL', 'OPEN', 'CLOSED'])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(f, style: const TextStyle(fontSize: 11)),
                    selected: _filter == f,
                    onSelected: (_) {
                      _filter = f;
                      _load();
                    },
                  ),
                ),
              for (final p in ['DAILY', 'WEEKLY', 'MONTHLY'])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(p, style: const TextStyle(fontSize: 11)),
                    selected: _period == p,
                    onSelected: (_) {
                      _period = _period == p ? 'ALL' : p;
                      _load();
                    },
                  ),
                ),
            ],
          ),
        ),
        if (_data != null) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Trades: ${_data!.totalCount} · Win ${_data!.winRate.toStringAsFixed(1)}%',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                Text(
                  'Net: \$${(_data!.totalProfit - _data!.totalLoss).toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: _data!.totalProfit >= _data!.totalLoss
                        ? AppColors.buyGreen
                        : AppColors.sellRed,
                  ),
                ),
              ],
            ),
          ),
          if (_data!.symbolStats.isNotEmpty)
            SizedBox(
              height: 58,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                itemCount: _data!.symbolStats.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, idx) {
                  final st = _data!.symbolStats[idx];
                  final netPos = st.netProfit >= 0;
                  return InkWell(
                    onTap: () {
                      _symbolFilter = st.symbol;
                      _load();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _symbolFilter == st.symbol ? AppColors.gold : AppColors.border,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '${st.symbol} (${st.totalTrades})',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            '${netPos ? '+' : ''}\$${st.netProfit.toStringAsFixed(2)} · ${st.winRate.toStringAsFixed(0)}%',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: netPos ? AppColors.buyGreen : AppColors.sellRed,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: AppColors.gold))
              : _data == null || _data!.trades.isEmpty
                  ? const Center(
                      child: Text('No trade records found.', style: TextStyle(color: AppColors.textMuted)),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: _data!.trades.length,
                      itemBuilder: (_, i) {
                        final t = _data!.trades[i];
                        final symMeta =
                            widget.availableSymbols.where((m) => m.symbol == t.symbol).firstOrNull;
                        final digits = symMeta?.digits ?? 2;
                        final pos = t.profitLoss >= 0;
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            title: Text(
                              '${t.symbol} · ${t.type} ${t.lotSize.toStringAsFixed(2)} · ${t.status}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: t.type == 'BUY' ? AppColors.buyGreen : AppColors.sellRed,
                              ),
                            ),
                            subtitle: Text(
                              '${df.format(DateTime.fromMillisecondsSinceEpoch(t.openTime))} · Entry ${t.entryPrice.toStringAsFixed(digits)} · ${t.reason}',
                              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                            ),
                            trailing: Text(
                              '${pos ? '+' : ''}\$${t.profitLoss.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: pos ? AppColors.buyGreen : AppColors.sellRed,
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
