import 'package:flutter/material.dart';
import '../models/trading_models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class DashboardScreen extends StatefulWidget {
  final DashboardSnapshot snapshot;
  final ApiService api;
  final void Function(DashboardSnapshot snapshot, [String? msg]) onSnapshot;
  final Future<void> Function(String symbol) onSelectSymbol;
  final VoidCallback onOpenSymbolPicker;
  final void Function(String msg) onError;

  const DashboardScreen({
    super.key,
    required this.snapshot,
    required this.api,
    required this.onSnapshot,
    required this.onSelectSymbol,
    required this.onOpenSymbolPicker,
    required this.onError,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _busy = false;

  Future<void> _exec(Future<DashboardSnapshot> Function() fn, String msg) async {
    setState(() => _busy = true);
    try {
      final snap = await fn();
      widget.onSnapshot(snap, msg);
    } catch (e) {
      widget.onError(e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.snapshot;
    final stats = s.stats;
    final activeCfg = s.symbolSettings[s.activeSymbol];
    final lotSize = activeCfg?.lotSize ?? s.risk.lotSize;
    final digits = s.analysis.digits;
    final monitored = s.monitoredAnalyses.values.toList();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: s.risk.autoTrading
                            ? AppColors.buyGreen.withOpacity(0.18)
                            : AppColors.surfaceAlt,
                        border: Border.all(
                          color: s.risk.autoTrading ? AppColors.buyGreen : AppColors.border,
                          width: 2,
                        ),
                      ),
                      child: Icon(
                        Icons.power_settings_new_rounded,
                        color: s.risk.autoTrading ? AppColors.buyGreen : AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.risk.autoTrading ? 'BOT RUNNING' : 'BOT STOPPED',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: s.risk.autoTrading
                                  ? AppColors.buyGreen
                                  : AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            'MT5 #${s.mt5.login} · ${s.mt5.brokerName}',
                            style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: _busy || s.risk.autoTrading
                            ? null
                            : () => _exec(
                                  () => widget.api.updateRisk({'autoTrading': true}),
                                  'AI Bot Started (${s.activeSymbol})',
                                ),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.buyGreen,
                          foregroundColor: AppColors.background,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text('Start bot', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: _busy || !s.risk.autoTrading
                            ? null
                            : () => _exec(
                                  () => widget.api.updateRisk({'autoTrading': false}),
                                  'AI Bot Stopped',
                                ),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.sellRed,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text('Stop bot', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: 'Account Balance',
                value: '\$${stats.balance.toStringAsFixed(2)}',
                sub: 'Win Rate ${stats.winRate.toStringAsFixed(1)}%',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatCard(
                label: 'Live Equity',
                value: '\$${stats.equity.toStringAsFixed(2)}',
                sub: 'Open ${stats.openPositionsCount}/${s.risk.maxPositions}',
                valueColor: stats.equity >= stats.balance ? AppColors.buyGreen : AppColors.sellRed,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: 'Daily P/L',
                value: '\$${(stats.dailyProfit - stats.dailyLoss).toStringAsFixed(2)}',
                sub: 'Drawdown ${stats.drawdownPercent.toStringAsFixed(2)}%',
                valueColor: stats.dailyProfit >= stats.dailyLoss ? AppColors.buyGreen : AppColors.sellRed,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatCard(
                label: '${s.activeSymbol} Bid / Ask',
                value: s.analysis.bid.toStringAsFixed(digits),
                sub: 'Ask ${s.analysis.ask.toStringAsFixed(digits)} · ${s.analysis.spreadPoints} pts',
                valueColor: AppColors.goldBright,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (monitored.isNotEmpty)
          SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: monitored.length + 1,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                if (idx == monitored.length) {
                  return ActionChip(
                    label: const Text('+ Symbols'),
                    onPressed: widget.onOpenSymbolPicker,
                    backgroundColor: AppColors.surfaceAlt,
                  );
                }
                final item = monitored[idx];
                final isSelected = item.symbol == s.activeSymbol;
                final isBuySig = item.m1Signal.contains('BUY');
                final isSellSig = item.m1Signal.contains('SELL');
                return InkWell(
                  onTap: () => widget.onSelectSymbol(item.symbol),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 148,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.gold.withOpacity(0.12) : AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected ? AppColors.gold : AppColors.border,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              item.symbol,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                            ),
                            Text(
                              item.category,
                              style: const TextStyle(fontSize: 9.5, color: AppColors.textMuted),
                            ),
                          ],
                        ),
                        Text(
                          item.bid.toStringAsFixed(item.digits),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppColors.goldBright,
                          ),
                        ),
                        Text(
                          item.m1Signal,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: isBuySig
                                ? AppColors.buyGreen
                                : isSellSig
                                    ? AppColors.sellRed
                                    : AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${s.activeSymbol} AI Scalping Signal',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      s.analysis.m1Signal,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: s.analysis.m1Signal.contains('BUY')
                            ? AppColors.buyGreen
                            : s.analysis.m1Signal.contains('SELL')
                                ? AppColors.sellRed
                                : AppColors.gold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Direction: ${s.analysis.direction} · M5: ${s.analysis.m5Trend} · RSI(14): ${s.analysis.rsi14.toStringAsFixed(1)}',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 4),
                Text(
                  'Pattern: ${s.analysis.candlestickPattern} · ATR(14): ${s.analysis.atr14.toStringAsFixed(digits)}',
                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: _busy
                            ? null
                            : () => _exec(
                                  () => widget.api.openManualTrade(
                                    side: 'BUY',
                                    lotSize: lotSize,
                                    symbol: s.activeSymbol,
                                  ),
                                  'Opened BUY ${lotSize.toStringAsFixed(2)} ${s.activeSymbol}',
                                ),
                        style: FilledButton.styleFrom(backgroundColor: AppColors.buyGreen),
                        child: Text('BUY ${lotSize.toStringAsFixed(2)}'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: _busy
                            ? null
                            : () => _exec(
                                  () => widget.api.openManualTrade(
                                    side: 'SELL',
                                    lotSize: lotSize,
                                    symbol: s.activeSymbol,
                                  ),
                                  'Opened SELL ${lotSize.toStringAsFixed(2)} ${s.activeSymbol}',
                                ),
                        style: FilledButton.styleFrom(backgroundColor: AppColors.sellRed),
                        child: Text('SELL ${lotSize.toStringAsFixed(2)}'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _busy
                            ? null
                            : () => _exec(widget.api.closeAllTrades, 'Closed all open positions'),
                        child: const Text('Close All'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _busy
                            ? null
                            : () => _exec(
                                  s.risk.emergencyStopTriggered
                                      ? widget.api.resetEmergencyStop
                                      : widget.api.emergencyStop,
                                  s.risk.emergencyStopTriggered
                                      ? 'Emergency Stop reset'
                                      : 'Emergency Stop activated',
                                ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: s.risk.emergencyStopTriggered
                              ? AppColors.gold
                              : AppColors.sellRed,
                          side: BorderSide(
                            color: s.risk.emergencyStopTriggered
                                ? AppColors.gold
                                : AppColors.sellRed,
                          ),
                        ),
                        child: Text(
                          s.risk.emergencyStopTriggered ? 'Reset Stop' : 'Emergency Stop',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Open Positions (${s.openPositions.length}/${s.risk.maxPositions})',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                if (s.openPositions.isEmpty)
                  const Text(
                    'No active open trades.',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                  )
                else
                  ...s.openPositions.map((pos) {
                    final symMeta = s.availableSymbols.where((m) => m.symbol == pos.symbol).firstOrNull;
                    final posDigits = symMeta?.digits ?? 2;
                    final isProfit = pos.profitLoss >= 0;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceAlt,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${pos.symbol} · ${pos.type} ${pos.lotSize.toStringAsFixed(2)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: pos.type == 'BUY'
                                        ? AppColors.buyGreen
                                        : AppColors.sellRed,
                                  ),
                                ),
                                Text(
                                  'Entry ${pos.entryPrice.toStringAsFixed(posDigits)} · SL ${pos.stopLoss.toStringAsFixed(posDigits)} · TP ${pos.takeProfit.toStringAsFixed(posDigits)}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${isProfit ? '+' : ''}\$${pos.profitLoss.toStringAsFixed(2)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: isProfit ? AppColors.buyGreen : AppColors.sellRed,
                                ),
                              ),
                              TextButton(
                                onPressed: _busy
                                    ? null
                                    : () => _exec(
                                          () => widget.api.closeTrade(pos.id),
                                          'Closed ${pos.symbol} ${pos.ticket}',
                                        ),
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: const Size(44, 24),
                                ),
                                child: const Text('Close', style: TextStyle(fontSize: 11)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final String sub;
  final Color? valueColor;

  const _StatCard({
    required this.label,
    required this.value,
    required this.sub,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: valueColor ?? AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(sub, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          ],
        ),
      ),
    );
  }
}
