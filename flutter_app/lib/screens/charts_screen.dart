import 'package:flutter/material.dart';
import '../models/trading_models.dart';
import '../theme/app_theme.dart';
import '../widgets/candlestick_painter.dart';

class ChartsScreen extends StatefulWidget {
  final DashboardSnapshot snapshot;
  final Future<void> Function(String timeframe) onTimeframeChange;
  final Future<void> Function(String symbol) onSymbolChange;
  final Future<void> Function(String side, String symbol) onManualTrade;
  final VoidCallback onOpenSymbolPicker;

  const ChartsScreen({
    super.key,
    required this.snapshot,
    required this.onTimeframeChange,
    required this.onSymbolChange,
    required this.onManualTrade,
    required this.onOpenSymbolPicker,
  });

  @override
  State<ChartsScreen> createState() => _ChartsScreenState();
}

class _ChartsScreenState extends State<ChartsScreen> {
  int _visibleCount = 55;
  bool _showEmas = true;
  bool _showLines = true;

  @override
  Widget build(BuildContext context) {
    final allCandles = widget.snapshot.candles;
    final start = (allCandles.length - _visibleCount).clamp(0, allCandles.length);
    final sliced = allCandles.sublist(start);
    final a = widget.snapshot.analysis;
    final monitoredSymbols = widget.snapshot.monitoredAnalyses.keys.toList();
    if (!monitoredSymbols.contains(a.symbol)) {
      monitoredSymbols.insert(0, a.symbol);
    }
    final activeOpenPositions =
        widget.snapshot.openPositions.where((p) => p.symbol == a.symbol).toList();

    return Column(
      children: [
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            children: [
              ActionChip(
                avatar: const Icon(Icons.search, size: 15, color: AppColors.gold),
                label: const Text('All Symbols', style: TextStyle(color: AppColors.gold, fontSize: 12)),
                onPressed: widget.onOpenSymbolPicker,
              ),
              const SizedBox(width: 6),
              ...monitoredSymbols.map((sym) {
                final selected = sym == a.symbol;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(sym),
                    selected: selected,
                    selectedColor: AppColors.gold,
                    labelStyle: TextStyle(
                      color: selected ? AppColors.background : AppColors.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                    onSelected: (_) => widget.onSymbolChange(sym),
                  ),
                );
              }),
            ],
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            itemBuilder: (_, idx) {
              final tf = allTimeframes[idx];
              final active = tf == widget.snapshot.timeframe;
              return ChoiceChip(
                label: Text(tf),
                selected: active,
                selectedColor: AppColors.gold,
                labelStyle: TextStyle(
                  color: active ? AppColors.background : AppColors.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
                onSelected: (_) => widget.onTimeframeChange(tf),
              );
            },
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemCount: allTimeframes.length,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${a.symbol} ${a.bid.toStringAsFixed(a.digits)} · ${a.direction}',
                  style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.bold, fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.zoom_in, size: 20),
                onPressed: () => setState(() => _visibleCount = (_visibleCount - 12).clamp(20, 140)),
              ),
              IconButton(
                icon: const Icon(Icons.zoom_out, size: 20),
                onPressed: () => setState(() => _visibleCount = (_visibleCount + 12).clamp(20, 140)),
              ),
              IconButton(
                icon: Icon(Icons.show_chart, size: 20, color: _showEmas ? AppColors.gold : AppColors.textMuted),
                onPressed: () => setState(() => _showEmas = !_showEmas),
              ),
              IconButton(
                icon: Icon(Icons.horizontal_rule, size: 20, color: _showLines ? AppColors.gold : AppColors.textMuted),
                onPressed: () => setState(() => _showLines = !_showLines),
              ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: CustomPaint(
                painter: CandlestickChartPainter(
                  candles: sliced,
                  openPositions: activeOpenPositions,
                  bidPrice: a.bid,
                  digits: a.digits,
                  showEmas: _showEmas,
                  showTradeLines: _showLines,
                ),
                size: Size.infinite,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.buyGreenDark, foregroundColor: Colors.white),
                    onPressed: () => widget.onManualTrade('BUY', a.symbol),
                    child: Text('BUY ${a.ask.toStringAsFixed(a.digits)}'),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.sellRedDark, foregroundColor: Colors.white),
                    onPressed: () => widget.onManualTrade('SELL', a.symbol),
                    child: Text('SELL ${a.bid.toStringAsFixed(a.digits)}'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
