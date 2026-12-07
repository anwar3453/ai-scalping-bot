import 'package:flutter/material.dart';
import '../models/trading_models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class AiTradingScreen extends StatefulWidget {
  final DashboardSnapshot snapshot;
  final ApiService api;
  final void Function(DashboardSnapshot snapshot, [String? msg]) onSnapshot;
  final Future<void> Function(String symbol) onSelectSymbol;
  final VoidCallback onOpenSymbolPicker;
  final Future<void> Function() onRunAllSymbolTest;
  final void Function(String msg) onError;

  const AiTradingScreen({
    super.key,
    required this.snapshot,
    required this.api,
    required this.onSnapshot,
    required this.onSelectSymbol,
    required this.onOpenSymbolPicker,
    required this.onRunAllSymbolTest,
    required this.onError,
  });

  @override
  State<AiTradingScreen> createState() => _AiTradingScreenState();
}

class _AiTradingScreenState extends State<AiTradingScreen> {
  bool _saving = false;
  late TextEditingController _fixedSlCtrl;
  late TextEditingController _fixedTpCtrl;
  late TextEditingController _beTriggerCtrl;
  late TextEditingController _trailingCtrl;
  late TextEditingController _maxSpreadCtrl;
  String? _syncedSymbol;

  @override
  void initState() {
    super.initState();
    _fixedSlCtrl = TextEditingController();
    _fixedTpCtrl = TextEditingController();
    _beTriggerCtrl = TextEditingController();
    _trailingCtrl = TextEditingController();
    _maxSpreadCtrl = TextEditingController();
    _syncControllers();
  }

  @override
  void didUpdateWidget(covariant AiTradingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.snapshot.activeSymbol != widget.snapshot.activeSymbol) {
      _syncControllers();
    }
  }

  void _syncControllers() {
    final sym = widget.snapshot.activeSymbol;
    final cfg = widget.snapshot.symbolSettings[sym];
    if (cfg == null) return;
    _syncedSymbol = sym;
    _fixedSlCtrl.text = cfg.fixedSlPoints.toString();
    _fixedTpCtrl.text = cfg.fixedTpPoints.toString();
    _beTriggerCtrl.text = cfg.breakEvenTriggerPoints.toString();
    _trailingCtrl.text = cfg.trailingStopPoints.toString();
    _maxSpreadCtrl.text = cfg.maxSpreadPoints.toString();
  }

  @override
  void dispose() {
    _fixedSlCtrl.dispose();
    _fixedTpCtrl.dispose();
    _beTriggerCtrl.dispose();
    _trailingCtrl.dispose();
    _maxSpreadCtrl.dispose();
    super.dispose();
  }

  Future<void> _updateRisk(Map<String, dynamic> patch, String msg) async {
    setState(() => _saving = true);
    try {
      final snap = await widget.api.updateRisk(patch);
      widget.onSnapshot(snap, msg);
    } catch (e) {
      widget.onError(e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _updateSymbol(String symbol, Map<String, dynamic> patch, String msg) async {
    setState(() => _saving = true);
    try {
      final snap = await widget.api.updateSymbolSettings(symbol, patch);
      widget.onSnapshot(snap, msg);
      if (_syncedSymbol == snap.activeSymbol) {
        final updated = snap.symbolSettings[snap.activeSymbol];
        if (updated != null) {
          _fixedSlCtrl.text = updated.fixedSlPoints.toString();
          _fixedTpCtrl.text = updated.fixedTpPoints.toString();
          _beTriggerCtrl.text = updated.breakEvenTriggerPoints.toString();
          _trailingCtrl.text = updated.trailingStopPoints.toString();
          _maxSpreadCtrl.text = updated.maxSpreadPoints.toString();
        }
      }
    } catch (e) {
      widget.onError(e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveNumericSlTp(String symbol, SymbolSettings cfg) async {
    final sl = int.tryParse(_fixedSlCtrl.text.trim()) ?? cfg.fixedSlPoints;
    final tp = int.tryParse(_fixedTpCtrl.text.trim()) ?? cfg.fixedTpPoints;
    final be = int.tryParse(_beTriggerCtrl.text.trim()) ?? cfg.breakEvenTriggerPoints;
    final ts = int.tryParse(_trailingCtrl.text.trim()) ?? cfg.trailingStopPoints;
    final sp = int.tryParse(_maxSpreadCtrl.text.trim()) ?? cfg.maxSpreadPoints;

    await _updateSymbol(
      symbol,
      {
        'fixedSlPoints': sl.clamp(20, 50000),
        'fixedTpPoints': tp.clamp(30, 100000),
        'breakEvenTriggerPoints': be.clamp(15, 20000),
        'trailingStopPoints': ts.clamp(15, 20000),
        'maxSpreadPoints': sp.clamp(3, 10000),
      },
      '$symbol SL/TP & Risk points saved',
    );
  }

  Future<void> _toggleAccountMode(bool enableReal) async {
    if (!enableReal) {
      setState(() => _saving = true);
      try {
        final snap = await widget.api.updateMt5Config(accountMode: 'DEMO');
        widget.onSnapshot(snap, 'Switched to EXNESS DEMO mode');
      } catch (e) {
        widget.onError(e.toString());
      } finally {
        if (mounted) setState(() => _saving = false);
      }
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Confirm REAL Trading Mode'),
        content: const Text(
          'REAL mode requires a connected Windows VPS MetaTrader 5 Expert Advisor and trades live capital with no simulated fallback. Confirm switching to REAL mode?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.sellRed),
            child: const Text('Confirm REAL'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() => _saving = true);
      try {
        final snap = await widget.api.updateMt5Config(
          accountMode: 'REAL',
          confirmRealTrading: true,
        );
        widget.onSnapshot(snap, 'Switched to REAL trading mode');
      } catch (e) {
        widget.onError(e.toString());
      } finally {
        if (mounted) setState(() => _saving = false);
      }
    }
  }

  Widget _buildStepperRow({
    required String label,
    required String valueText,
    required VoidCallback onMinus,
    required VoidCallback onPlus,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
          ),
          IconButton.outlined(
            onPressed: _saving ? null : onMinus,
            icon: const Icon(Icons.remove, size: 16),
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            padding: EdgeInsets.zero,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              valueText,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: AppColors.goldBright,
              ),
            ),
          ),
          IconButton.outlined(
            onPressed: _saving ? null : onPlus,
            icon: const Icon(Icons.add, size: 16),
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            padding: EdgeInsets.zero,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.snapshot;
    final risk = s.risk;
    final isReal = s.mt5.accountMode == 'REAL';
    final symMeta = s.availableSymbols.where((m) => m.symbol == s.activeSymbol).firstOrNull;
    final symCfg = s.symbolSettings[s.activeSymbol];
    final minLot = symMeta?.minLot ?? 0.01;
    final maxLot = (symMeta?.maxLot ?? 5.0) > minLot ? (symMeta?.maxLot ?? 5.0) : minLot + 0.01;
    final currentLot = (symCfg?.lotSize ?? risk.lotSize).clamp(minLot, maxLot);

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Global Multi-Symbol AI Engine',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Auto Trading (AI Engine)'),
                  subtitle: Text(
                    risk.autoPausedReason ??
                        'Scans all monitored MT5 symbols simultaneously',
                    style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                  value: risk.autoTrading,
                  activeColor: AppColors.buyGreen,
                  onChanged: _saving
                      ? null
                      : (v) => _updateRisk(
                            {'autoTrading': v},
                            v ? 'AI Auto Trading started' : 'AI Auto Trading paused',
                          ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(isReal ? 'Mode: REAL ACCOUNT' : 'Mode: EXNESS DEMO'),
                  subtitle: const Text(
                    'Default EXNESS DEMO · REAL requires confirmation & live MT5 EA',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                  value: isReal,
                  activeColor: AppColors.sellRed,
                  onChanged: _saving ? null : _toggleAccountMode,
                ),
                const Divider(color: AppColors.border),
                Text(
                  'Global Max Open Positions: ${risk.maxPositions} / 10',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                Slider(
                  min: 1,
                  max: 10,
                  divisions: 9,
                  value: risk.maxPositions.toDouble(),
                  activeColor: AppColors.gold,
                  inactiveColor: AppColors.border,
                  onChanged: _saving
                      ? null
                      : (v) => _updateRisk(
                            {'maxPositions': v.round()},
                            'Global max positions updated to ${v.round()}',
                          ),
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: widget.onRunAllSymbolTest,
                  icon: const Icon(Icons.verified_outlined, color: AppColors.gold),
                  label: Text(
                    'Verify All ${s.availableSymbols.length} Exness DEMO Symbols',
                    style: const TextStyle(color: AppColors.gold),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (symCfg != null)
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
                        '${s.activeSymbol} Per-Symbol Strategy',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      TextButton(
                        onPressed: widget.onOpenSymbolPicker,
                        child: const Text('Switch Symbol'),
                      ),
                    ],
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Monitor Simultaneously'),
                    value: symCfg.monitored,
                    activeColor: AppColors.gold,
                    onChanged: _saving
                        ? null
                        : (v) => _updateSymbol(
                              s.activeSymbol,
                              {'monitored': v},
                              '${s.activeSymbol} monitoring ${v ? 'enabled' : 'disabled'}',
                            ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Auto-Trade This Symbol'),
                    value: symCfg.autoTrading,
                    activeColor: AppColors.buyGreen,
                    onChanged: _saving
                        ? null
                        : (v) => _updateSymbol(
                              s.activeSymbol,
                              {'autoTrading': v},
                              '${s.activeSymbol} auto-trade ${v ? 'enabled' : 'disabled'}',
                            ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Simultaneous Hedging (BUY + SELL)'),
                    value: symCfg.allowSimultaneousHedging,
                    activeColor: AppColors.gold,
                    onChanged: _saving
                        ? null
                        : (v) => _updateSymbol(
                              s.activeSymbol,
                              {'allowSimultaneousHedging': v},
                              '${s.activeSymbol} hedging updated',
                            ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Dynamic ATR SL / TP'),
                    subtitle: Text(
                      symCfg.useDynamicAtr
                          ? 'Using ATR(${symCfg.atrSlMultiplier}x SL / ${symCfg.atrTpMultiplier}x TP)'
                          : 'Using Fixed SL (${symCfg.fixedSlPoints} pts) & TP (${symCfg.fixedTpPoints} pts)',
                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                    ),
                    value: symCfg.useDynamicAtr,
                    activeColor: AppColors.gold,
                    onChanged: _saving
                        ? null
                        : (v) => _updateSymbol(
                              s.activeSymbol,
                              {'useDynamicAtr': v},
                              '${s.activeSymbol} Dynamic ATR ${v ? 'ON' : 'OFF'}',
                            ),
                  ),
                  if (symCfg.useDynamicAtr) ...[
                    _buildStepperRow(
                      label: 'ATR SL Multiplier (0.5 - 6.0x)',
                      valueText: '${symCfg.atrSlMultiplier.toStringAsFixed(1)}x',
                      onMinus: () => _updateSymbol(
                        s.activeSymbol,
                        {
                          'atrSlMultiplier':
                              ((symCfg.atrSlMultiplier - 0.1).clamp(0.5, 6.0) * 10).round() / 10,
                        },
                        '${s.activeSymbol} ATR SL updated',
                      ),
                      onPlus: () => _updateSymbol(
                        s.activeSymbol,
                        {
                          'atrSlMultiplier':
                              ((symCfg.atrSlMultiplier + 0.1).clamp(0.5, 6.0) * 10).round() / 10,
                        },
                        '${s.activeSymbol} ATR SL updated',
                      ),
                    ),
                    _buildStepperRow(
                      label: 'ATR TP Multiplier (0.8 - 10.0x)',
                      valueText: '${symCfg.atrTpMultiplier.toStringAsFixed(1)}x',
                      onMinus: () => _updateSymbol(
                        s.activeSymbol,
                        {
                          'atrTpMultiplier':
                              ((symCfg.atrTpMultiplier - 0.1).clamp(0.8, 10.0) * 10).round() / 10,
                        },
                        '${s.activeSymbol} ATR TP updated',
                      ),
                      onPlus: () => _updateSymbol(
                        s.activeSymbol,
                        {
                          'atrTpMultiplier':
                              ((symCfg.atrTpMultiplier + 0.1).clamp(0.8, 10.0) * 10).round() / 10,
                        },
                        '${s.activeSymbol} ATR TP updated',
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _fixedSlCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Stop Loss (pts)',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _fixedTpCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Take Profit (pts)',
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    _buildStepperRow(
                      label: 'Quick SL (pts)',
                      valueText: '${symCfg.fixedSlPoints} pts',
                      onMinus: () => _updateSymbol(
                        s.activeSymbol,
                        {'fixedSlPoints': (symCfg.fixedSlPoints - 25).clamp(20, 50000)},
                        '${s.activeSymbol} SL updated',
                      ),
                      onPlus: () => _updateSymbol(
                        s.activeSymbol,
                        {'fixedSlPoints': (symCfg.fixedSlPoints + 25).clamp(20, 50000)},
                        '${s.activeSymbol} SL updated',
                      ),
                    ),
                    _buildStepperRow(
                      label: 'Quick TP (pts)',
                      valueText: '${symCfg.fixedTpPoints} pts',
                      onMinus: () => _updateSymbol(
                        s.activeSymbol,
                        {'fixedTpPoints': (symCfg.fixedTpPoints - 25).clamp(30, 100000)},
                        '${s.activeSymbol} TP updated',
                      ),
                      onPlus: () => _updateSymbol(
                        s.activeSymbol,
                        {'fixedTpPoints': (symCfg.fixedTpPoints + 25).clamp(30, 100000)},
                        '${s.activeSymbol} TP updated',
                      ),
                    ),
                  ],
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Break-Even (${symCfg.breakEvenTriggerPoints} pts)'),
                    value: symCfg.useBreakEven,
                    activeColor: AppColors.gold,
                    onChanged: _saving
                        ? null
                        : (v) => _updateSymbol(
                              s.activeSymbol,
                              {'useBreakEven': v},
                              '${s.activeSymbol} Break-Even ${v ? 'ON' : 'OFF'}',
                            ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Trailing Stop (${symCfg.trailingStopPoints} pts)'),
                    value: symCfg.useTrailingStop,
                    activeColor: AppColors.gold,
                    onChanged: _saving
                        ? null
                        : (v) => _updateSymbol(
                              s.activeSymbol,
                              {'useTrailingStop': v},
                              '${s.activeSymbol} Trailing Stop ${v ? 'ON' : 'OFF'}',
                            ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _beTriggerCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Break-Even (pts)',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _trailingCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Trailing (pts)',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _maxSpreadCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Spread (pts)',
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _saving ? null : () => _saveNumericSlTp(s.activeSymbol, symCfg),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.gold,
                        foregroundColor: AppColors.background,
                      ),
                      child: const Text(
                        'Save SL / TP & Risk Points',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const Divider(color: AppColors.border),
                  Text(
                    'Lot Size (${minLot.toStringAsFixed(2)} - ${maxLot.toStringAsFixed(2)}): ${currentLot.toStringAsFixed(2)}',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  Slider(
                    min: minLot,
                    max: maxLot,
                    value: currentLot,
                    activeColor: AppColors.gold,
                    inactiveColor: AppColors.border,
                    onChanged: _saving
                        ? null
                        : (v) => _updateSymbol(
                              s.activeSymbol,
                              {'lotSize': RiskSettings.clampLotSize(v)},
                              '${s.activeSymbol} lot set to ${RiskSettings.clampLotSize(v).toStringAsFixed(2)}',
                            ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final delta in [-0.10, -0.01, 0.01, 0.10])
                        OutlinedButton(
                          onPressed: _saving
                              ? null
                              : () {
                                  final nextLot =
                                      RiskSettings.clampLotSize(currentLot + delta)
                                          .clamp(minLot, maxLot);
                                  _updateSymbol(
                                    s.activeSymbol,
                                    {'lotSize': nextLot},
                                    '${s.activeSymbol} lot set to ${nextLot.toStringAsFixed(2)}',
                                  );
                                },
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            minimumSize: const Size(56, 34),
                          ),
                          child: Text(
                            '${delta > 0 ? '+' : ''}${delta.toStringAsFixed(2)}',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Strict Anti-Martingale: lot size never auto-increases after a loss.',
                    style: TextStyle(fontSize: 11, color: AppColors.textMuted),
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
                const Text(
                  'Simultaneous Monitored Watchlist',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 8),
                ...s.symbolSettings.values.where((c) => c.monitored).map((cfg) {
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${cfg.symbol} · ${cfg.timeframe} · ${cfg.lotSize.toStringAsFixed(2)} lot',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    subtitle: Text(
                      'Auto: ${cfg.autoTrading ? 'ON' : 'OFF'} · Hedge: ${cfg.allowSimultaneousHedging ? 'ON' : 'OFF'}',
                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                    ),
                    trailing: Switch(
                      value: cfg.autoTrading,
                      activeColor: AppColors.buyGreen,
                      onChanged: _saving
                          ? null
                          : (v) => _updateSymbol(
                                cfg.symbol,
                                {'autoTrading': v},
                                '${cfg.symbol} auto-trade ${v ? 'enabled' : 'disabled'}',
                              ),
                    ),
                    onTap: () => widget.onSelectSymbol(cfg.symbol),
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
