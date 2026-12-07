import 'package:flutter/material.dart';
import '../models/trading_models.dart';
import '../theme/app_theme.dart';
import '../widgets/candlestick_painter.dart';

class ChartsScreen extends StatefulWidget {
  final DashboardSnapshot snapshot;
  final Future<void> Function(String tf) onTimeframeChange;
  final Future<void> Function(String symbol) onSelectSymbol;
  final VoidCallback onOpenSymbolPicker;

  const ChartsScreen({
    super.key,
    required this.snapshot,
    required this.onTimeframeChange,
    required this.onSelectSymbol,
    required this.onOpenSymbolPicker,
  });

  @override
  State<ChartsScreen> createState() => _ChartsScreenState();
}

class _ChartsScreenState extends State<ChartsScreen> {
  bool _showEma = true;
  bool _showLines = true;
  int _zoomCount = 55;

  @override
  Widget build(BuildContext context) {
    final s = widget.snapshot;
    final visible = s.candles.length <= _zoomCount
        ? s.candles
        : s.candles.sublist(s.candles.length - _zoomCount);
    final digits = s.analysis.digits;
    final monitored = s.monitoredAnalyses.keys.toList();
    final symOpenPositions =
        s.openPositions.where((p) => p.symbol == s.activeSymbol).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                ...monitored.map((sym) {
                  final active = sym == s.activeSymbol;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(sym, style: const TextStyle(fontSize: 11)),
                      selected: active,
                      selectedColor: AppColors.gold,
                      labelStyle: TextStyle(
                        color: active ? AppColors.background : AppColors.textPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                      onSelected: (_) => widget.onSelectSymbol(sym),
                    ),
                  );
                }),
                ActionChip(
                  label: const Text('+ All Symbols', style: TextStyle(fontSize: 11)),
                  onPressed: widget.onOpenSymbolPicker,
                  backgroundColor: AppColors.surfaceAlt,
                ),
              ],
            ),
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            itemCount: allTimeframes.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (_, idx) {
              final tf = allTimeframes[idx];
              final active = s.timeframe == tf;
              return ChoiceChip(
                label: Text(tf, style: const TextStyle(fontSize: 11)),
                selected: active,
                selectedColor: AppColors.gold,
                labelStyle: TextStyle(
                  color: active ? AppColors.background : AppColors.textSecondary,
                  fontWeight: FontWeight.bold,
                ),
                onSelected: (_) => widget.onTimeframeChange(tf),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: [
              FilterChip(
                label: const Text('EMA 9/21/50', style: TextStyle(fontSize: 11)),
                selected: _showEma,
                onSelected: (v) => setState(() => _showEma = v),
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: const Text('Entry/SL/TP', style: TextStyle(fontSize: 11)),
                selected: _showLines,
                onSelected: (v) => setState(() => _showLines = v),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.zoom_in, size: 20),
                onPressed: () => setState(() => _zoomCount = (_zoomCount - 12).clamp(25, 110)),
              ),
              IconButton(
                icon: const Icon(Icons.zoom_out, size: 20),
                onPressed: () => setState(() => _zoomCount = (_zoomCount + 12).clamp(25, 110)),
              ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: CandlestickChartWidget(
              candles: visible,
              openPositions: symOpenPositions,
              currentPrice: s.analysis.bid,
              digits: digits,
              showEma: _showEma,
              showTradeLines: _showLines,
            ),
          ),
        ),
      ],
    );
  }
}
