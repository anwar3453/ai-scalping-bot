import 'package:flutter/material.dart';
import '../models/trading_models.dart';
import '../theme/app_theme.dart';

class AiTradingScreen extends StatelessWidget {
  final DashboardSnapshot snapshot;
  final Future<void> Function(Map<String, dynamic> patch) onUpdateRisk;
  final Future<void> Function(String symbol, Map<String, dynamic> patch) onUpdateSymbolSettings;
  final Future<void> Function(String side, String symbol) onManualTrade;
  final Future<void> Function() onCloseAll;
  final Future<void> Function() onEmergencyStop;
  final Future<void> Function(String mode, bool confirmed) onSwitchMode;
  final Future<void> Function() onTestAllSymbols;
  final Future<void> Function(String symbol) onSelectSymbol;
  final VoidCallback onOpenSymbolPicker;

  const AiTradingScreen({
    super.key,
    required this.snapshot,
    required this.onUpdateRisk,
    required this.onUpdateSymbolSettings,
    required this.onManualTrade,
    required this.onCloseAll,
    required this.onEmergencyStop,
    required this.onSwitchMode,
    required this.onTestAllSymbols,
    required this.onSelectSymbol,
    required this.onOpenSymbolPicker,
  });

  Future<void> _confirmReal(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Confirm REAL Trading Mode'),
        content: const Text(
          'REAL mode executes orders on live broker funds through your connected Windows VPS MetaTrader 5 Expert Advisor. Continue?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.sellRedDark, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm REAL'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await onSwitchMode('REAL', true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = snapshot.risk;
    final a = snapshot.analysis;
    final symSettings = snapshot.symbolSettings[a.symbol] ??
        SymbolSettings(
          symbol: a.symbol,
          monitored: true,
          autoTrading: true,
          allowSimultaneousHedging: r.allowSimultaneousHedging,
          lotSize: r.lotSize,
          useDynamicAtr: r.useDynamicAtr,
          atrSlMultiplier: r.atrSlMultiplier,
          atrTpMultiplier: r.atrTpMultiplier,
          fixedSlPoints: r.fixedSlPoints,
          fixedTpPoints: r.fixedTpPoints,
          useBreakEven: r.useBreakEven,
          breakEvenTriggerPoints: r.breakEvenTriggerPoints,
          useTrailingStop: r.useTrailingStop,
          trailingStopPoints: r.trailingStopPoints,
          maxSpreadPoints: r.maxSpreadPoints,
          minAtrVolatility: r.minAtrVolatility,
          timeframe: r.timeframe,
        );
    final monitoredEntries = snapshot.monitoredAnalyses.values.toList();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: onOpenSymbolPicker,
                        child: Row(
                          children: [
                            Text('AI Hedging · ${a.symbol}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.gold)),
                            const SizedBox(width: 4),
                            const Icon(Icons.keyboard_arrow_down, color: AppColors.gold, size: 18),
                          ],
                        ),
                      ),
                    ),
                    Switch(
                      value: r.autoTrading,
                      activeColor: AppColors.gold,
                      onChanged: (v) => onUpdateRisk({'autoTrading': v}),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text('Category: ${a.category} · M1 Signal: ${a.m1Signal} · Direction: ${a.direction}',
                    style: const TextStyle(color: AppColors.gold, fontSize: 12)),
                Text('M5 Trend: ${a.m5Trend} · M15 Trend: ${a.m15Trend}',
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                Text('Pattern: ${a.candlestickPattern} · ATR: ${a.atr14.toStringAsFixed(a.digits)} · Spread: ${a.spreadPoints} pts',
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.fact_check_outlined, color: AppColors.gold, size: 18),
                    label: Text('Test All ${snapshot.availableSymbols.length} Symbols (EXNESS DEMO)',
                        style: const TextStyle(color: AppColors.gold)),
                    onPressed: onTestAllSymbols,
                  ),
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${a.symbol} Individual Settings', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    TextButton(
                      onPressed: onOpenSymbolPicker,
                      child: const Text('Switch Symbol', style: TextStyle(color: AppColors.gold)),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Monitor Simultaneously'),
                  value: symSettings.monitored,
                  activeColor: AppColors.gold,
                  onChanged: (v) => onUpdateSymbolSettings(a.symbol, {'monitored': v}),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Auto-Trade ${a.symbol}'),
                  value: symSettings.autoTrading,
                  activeColor: AppColors.gold,
                  onChanged: (v) => onUpdateSymbolSettings(a.symbol, {'autoTrading': v}),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Simultaneous Hedging (BUY + SELL)'),
                  value: symSettings.allowSimultaneousHedging,
                  activeColor: AppColors.gold,
                  onChanged: (v) => onUpdateSymbolSettings(a.symbol, {'allowSimultaneousHedging': v}),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Dynamic ATR SL & TP'),
                  value: symSettings.useDynamicAtr,
                  activeColor: AppColors.gold,
                  onChanged: (v) => onUpdateSymbolSettings(a.symbol, {'useDynamicAtr': v}),
                ),
                const SizedBox(height: 4),
                Text('${a.symbol} Lot Size: ${symSettings.lotSize.toStringAsFixed(2)} (0.01 – 5.00)'),
                Slider(
                  value: symSettings.lotSize,
                  min: 0.01,
                  max: 5.00,
                  divisions: 499,
                  activeColor: AppColors.gold,
                  onChanged: (v) => onUpdateSymbolSettings(a.symbol, {'lotSize': double.parse(v.toStringAsFixed(2))}),
                ),
                DropdownButtonFormField<String>(
                  value: symSettings.timeframe,
                  decoration: InputDecoration(labelText: '${a.symbol} Timeframe'),
                  items: allTimeframes.map((tf) => DropdownMenuItem(value: tf, child: Text(tf))).toList(),
                  onChanged: (tf) {
                    if (tf != null) onUpdateSymbolSettings(a.symbol, {'timeframe': tf});
                  },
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
                const Text('Global Account Controls', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Text('DEMO'),
                        selected: snapshot.mt5.accountMode == 'DEMO',
                        onSelected: (_) => onSwitchMode('DEMO', false),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: const Text('REAL'),
                        selected: snapshot.mt5.accountMode == 'REAL',
                        onSelected: (_) => _confirmReal(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text('Max Open Positions (Entire Account): ${r.maxPositions} (1 – 10)'),
                Slider(
                  value: r.maxPositions.toDouble(),
                  min: 1,
                  max: 10,
                  divisions: 9,
                  activeColor: AppColors.gold,
                  onChanged: (v) => onUpdateRisk({'maxPositions': v.round()}),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.buyGreenDark, foregroundColor: Colors.white),
                        onPressed: () => onManualTrade('BUY', a.symbol),
                        child: Text('BUY ${a.symbol}'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.sellRedDark, foregroundColor: Colors.white),
                        onPressed: () => onManualTrade('SELL', a.symbol),
                        child: Text('SELL ${a.symbol}'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: OutlinedButton(onPressed: onCloseAll, child: const Text('CLOSE ALL'))),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(foregroundColor: AppColors.sellRed),
                        onPressed: onEmergencyStop,
                        child: const Text('GLOBAL EMERGENCY STOP'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Anti-Martingale Discipline: Lot size never scales up automatically after losses.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                ),
              ],
            ),
          ),
        ),
        if (monitoredEntries.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text('Simultaneously Monitored Watchlist', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(height: 6),
          ...monitoredEntries.map((m) {
            final cfg = snapshot.symbolSettings[m.symbol];
            return Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                onTap: () => onSelectSymbol(m.symbol),
                title: Text('${m.symbol} (${m.category})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                subtitle: Text('Signal: ${m.m1Signal} · Lot ${cfg?.lotSize.toStringAsFixed(2) ?? '0.01'} · ${cfg?.timeframe ?? 'M1'}'),
                trailing: Text(m.bid.toStringAsFixed(m.digits), style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.bold)),
              ),
            );
          }),
        ],
      ],
    );
  }
}
