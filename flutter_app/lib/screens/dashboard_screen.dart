import 'package:flutter/material.dart';
import '../models/trading_models.dart';
import '../theme/app_theme.dart';

class DashboardScreen extends StatelessWidget {
  final DashboardSnapshot snapshot;
  final Future<void> Function(bool enabled) onToggleAuto;
  final Future<void> Function(String side, String symbol) onManualTrade;
  final Future<void> Function(String tradeId) onCloseTrade;
  final Future<void> Function() onCloseAll;
  final Future<void> Function() onEmergencyStop;
  final Future<void> Function() onResetEmergency;
  final Future<void> Function(String symbol) onSelectSymbol;
  final VoidCallback onOpenSymbolPicker;

  const DashboardScreen({
    super.key,
    required this.snapshot,
    required this.onToggleAuto,
    required this.onManualTrade,
    required this.onCloseTrade,
    required this.onCloseAll,
    required this.onEmergencyStop,
    required this.onResetEmergency,
    required this.onSelectSymbol,
    required this.onOpenSymbolPicker,
  });

  Widget _metricCard(String label, String value, Color valueColor) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: valueColor),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  int _digitsFor(String symbol) {
    for (final s in snapshot.availableSymbols) {
      if (s.symbol == symbol) return s.digits;
    }
    return symbol == snapshot.activeSymbol ? snapshot.analysis.digits : 2;
  }

  @override
  Widget build(BuildContext context) {
    final s = snapshot.stats;
    final mt5 = snapshot.mt5;
    final risk = snapshot.risk;
    final a = snapshot.analysis;
    final isLive = s.dataSource == 'MT5_LIVE_BROKER' && mt5.status == 'EA_CONNECTED';
    final monitoredList = snapshot.monitoredAnalyses.values.toList();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: (isLive ? AppColors.buyGreen : AppColors.gold).withOpacity(0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isLive ? AppColors.buyGreen : AppColors.gold),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  isLive
                      ? 'LIVE MT5 BROKER · ${mt5.brokerName} (${mt5.totalAvailableSymbols} Symbols)'
                      : 'SIMULATED DEMO ENGINE · ${mt5.brokerName} (${mt5.totalAvailableSymbols} Symbols)',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                ),
              ),
              TextButton(
                onPressed: onOpenSymbolPicker,
                child: const Text('Symbols', style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
        if (risk.emergencyStopTriggered || risk.autoPausedReason != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.sellRedDark.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.sellRed),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    risk.autoPausedReason ?? 'Emergency Stop Active',
                    style: const TextStyle(fontSize: 12, color: Colors.white),
                  ),
                ),
                TextButton(
                  onPressed: onResetEmergency,
                  child: const Text('Reset', style: TextStyle(color: AppColors.gold)),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 2.1,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [
            _metricCard('Account Balance', '\$${s.balance.toStringAsFixed(2)}', AppColors.textPrimary),
            _metricCard('Equity', '\$${s.equity.toStringAsFixed(2)}', AppColors.gold),
            _metricCard('Daily Profit', '+\$${s.dailyProfit.toStringAsFixed(2)}', AppColors.buyGreen),
            _metricCard('Daily Loss', '-\$${s.dailyLoss.toStringAsFixed(2)}', AppColors.sellRed),
            _metricCard('Total Profit', '\$${s.netProfit.toStringAsFixed(2)}', s.netProfit >= 0 ? AppColors.buyGreen : AppColors.sellRed),
            _metricCard('Total Trades', '${s.totalTrades}', AppColors.textPrimary),
            _metricCard('Winning Trades', '${s.winningTrades}', AppColors.buyGreen),
            _metricCard('Losing Trades', '${s.losingTrades}', AppColors.sellRed),
            _metricCard('Win Rate', '${s.winRate.toStringAsFixed(1)}%', AppColors.gold),
            _metricCard('Open Positions', '${s.openPositionsCount} / ${risk.maxPositions} MAX', AppColors.textPrimary),
            _metricCard('MT5 Status', mt5.status, mt5.status == 'EA_CONNECTED' ? AppColors.buyGreen : AppColors.gold),
            _metricCard('Account Mode', mt5.accountMode, mt5.accountMode == 'REAL' ? AppColors.sellRed : AppColors.gold),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Simultaneous Monitor', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            TextButton.icon(
              icon: const Icon(Icons.search, size: 16, color: AppColors.gold),
              label: const Text('All Broker Instruments', style: TextStyle(color: AppColors.gold, fontSize: 12)),
              onPressed: onOpenSymbolPicker,
            ),
          ],
        ),
        if (monitoredList.isNotEmpty)
          SizedBox(
            height: 86,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: monitoredList.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final m = monitoredList[idx];
                final isActive = m.symbol == snapshot.activeSymbol;
                final symCfg = snapshot.symbolSettings[m.symbol];
                return InkWell(
                  onTap: () => onSelectSymbol(m.symbol),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 150,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isActive ? AppColors.gold.withOpacity(0.14) : AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: isActive ? AppColors.gold : AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(m.symbol, style: TextStyle(fontWeight: FontWeight.bold, color: isActive ? AppColors.gold : AppColors.textPrimary, fontSize: 12)),
                            Text(m.category, style: const TextStyle(color: AppColors.textMuted, fontSize: 9)),
                          ],
                        ),
                        Text(m.bid.toStringAsFixed(m.digits), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        Text(
                          '${m.m1Signal} · ${symCfg?.lotSize.toStringAsFixed(2) ?? risk.lotSize.toStringAsFixed(2)} lot',
                          style: TextStyle(
                            fontSize: 10,
                            color: m.m1Signal == 'BUY'
                                ? AppColors.buyGreen
                                : m.m1Signal == 'SELL'
                                    ? AppColors.sellRed
                                    : AppColors.textMuted,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      '${a.symbol} ${a.bid.toStringAsFixed(a.digits)} · ${a.m1Signal}',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.gold),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: risk.autoTrading ? AppColors.gold : AppColors.surfaceAlt,
                      foregroundColor: risk.autoTrading ? AppColors.background : AppColors.textPrimary,
                    ),
                    onPressed: () => onToggleAuto(!risk.autoTrading),
                    child: Text(risk.autoTrading ? 'AUTO ON' : 'AUTO OFF'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.buyGreenDark, foregroundColor: Colors.white),
                        onPressed: () => onManualTrade('BUY', a.symbol),
                        child: Text('BUY ${a.ask.toStringAsFixed(a.digits)}'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.sellRedDark, foregroundColor: Colors.white),
                        onPressed: () => onManualTrade('SELL', a.symbol),
                        child: Text('SELL ${a.bid.toStringAsFixed(a.digits)}'),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: snapshot.openPositions.isEmpty ? null : onCloseAll,
                      child: Text('CLOSE ALL (${snapshot.openPositions.length})'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(foregroundColor: AppColors.sellRed),
                      onPressed: onEmergencyStop,
                      child: const Text('EMERGENCY STOP'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text('Open Positions (All Symbols)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 8),
        if (snapshot.openPositions.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('No open positions.', style: TextStyle(color: AppColors.textMuted)),
          )
        else
          ...snapshot.openPositions.map((p) {
            final d = _digitsFor(p.symbol);
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(
                  '${p.symbol} ${p.type} ${p.lotSize.toStringAsFixed(2)} @ ${p.entryPrice.toStringAsFixed(d)}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: p.type == 'BUY' ? AppColors.buyGreen : AppColors.sellRed,
                  ),
                ),
                subtitle: Text('SL ${p.stopLoss.toStringAsFixed(d)} · TP ${p.takeProfit.toStringAsFixed(d)} · ${p.timeframe}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${p.profitLoss >= 0 ? '+' : ''}\$${p.profitLoss.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: p.profitLoss >= 0 ? AppColors.buyGreen : AppColors.sellRed,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => onCloseTrade(p.id),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}
