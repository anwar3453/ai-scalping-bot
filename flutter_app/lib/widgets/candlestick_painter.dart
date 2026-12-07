import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/trading_models.dart';
import '../theme/app_theme.dart';

class CandlestickChartWidget extends StatelessWidget {
  final List<CandleData> candles;
  final List<TradeRecord> openPositions;
  final double currentPrice;
  final int digits;
  final bool showEma;
  final bool showTradeLines;

  const CandlestickChartWidget({
    super.key,
    required this.candles,
    required this.openPositions,
    required this.currentPrice,
    this.digits = 2,
    this.showEma = true,
    this.showTradeLines = true,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _CandlestickPainter(
        candles: candles,
        openPositions: openPositions,
        currentPrice: currentPrice,
        digits: digits,
        showEma: showEma,
        showTradeLines: showTradeLines,
      ),
      size: Size.infinite,
    );
  }
}

class _CandlestickPainter extends CustomPainter {
  final List<CandleData> candles;
  final List<TradeRecord> openPositions;
  final double currentPrice;
  final int digits;
  final bool showEma;
  final bool showTradeLines;

  _CandlestickPainter({
    required this.candles,
    required this.openPositions,
    required this.currentPrice,
    required this.digits,
    required this.showEma,
    required this.showTradeLines,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (candles.isEmpty) return;

    const rightGutter = 66.0;
    const topPad = 14.0;
    const bottomPad = 16.0;
    final chartWidth = math.max(10.0, size.width - rightGutter);
    final chartHeight = math.max(10.0, size.height - topPad - bottomPad);

    double minP = double.infinity;
    double maxP = -double.infinity;

    for (final c in candles) {
      if (c.low < minP) minP = c.low;
      if (c.high > maxP) maxP = c.high;
      if (showEma) {
        if (c.ema9 != null) {
          minP = math.min(minP, c.ema9!);
          maxP = math.max(maxP, c.ema9!);
        }
        if (c.ema21 != null) {
          minP = math.min(minP, c.ema21!);
          maxP = math.max(maxP, c.ema21!);
        }
        if (c.ema50 != null) {
          minP = math.min(minP, c.ema50!);
          maxP = math.max(maxP, c.ema50!);
        }
      }
    }

    if (showTradeLines) {
      for (final p in openPositions) {
        minP = math.min(minP, math.min(p.entryPrice, p.stopLoss));
        maxP = math.max(maxP, math.max(p.entryPrice, p.takeProfit));
      }
    }

    final span = math.max(math.pow(10, -digits).toDouble() * 5, maxP - minP);
    final pad = span * 0.08;
    minP -= pad;
    maxP += pad;
    final range = maxP - minP;

    double yOf(double price) {
      return topPad + chartHeight - ((price - minP) / range) * chartHeight;
    }

    final gridPaint = Paint()
      ..color = AppColors.border.withOpacity(0.5)
      ..strokeWidth = 0.8;

    for (var i = 0; i <= 4; i++) {
      final y = topPad + (chartHeight / 4) * i;
      canvas.drawLine(Offset(0, y), Offset(chartWidth, y), gridPaint);
      final priceLabel = (maxP - (range / 4) * i).toStringAsFixed(digits);
      _drawText(
        canvas,
        priceLabel,
        Offset(chartWidth + 4, y - 6),
        const TextStyle(color: AppColors.textMuted, fontSize: 10),
      );
    }

    final step = chartWidth / candles.length;
    final bodyWidth = math.max(2.0, step * 0.62);

    for (var i = 0; i < candles.length; i++) {
      final c = candles[i];
      final x = i * step + step / 2;
      final isBull = c.close >= c.open;
      final color = isBull ? AppColors.buyGreen : AppColors.sellRed;

      final wickPaint = Paint()
        ..color = color
        ..strokeWidth = 1.2;
      canvas.drawLine(Offset(x, yOf(c.high)), Offset(x, yOf(c.low)), wickPaint);

      final topY = yOf(isBull ? c.close : c.open);
      final botY = yOf(isBull ? c.open : c.close);
      final rect = Rect.fromLTRB(
        x - bodyWidth / 2,
        topY,
        x + bodyWidth / 2,
        math.max(topY + 1.5, botY),
      );
      canvas.drawRect(rect, Paint()..color = color);

      if (c.signal == 'BUY' || c.signal == 'SELL') {
        final sigColor = c.signal == 'BUY' ? AppColors.buyGreen : AppColors.sellRed;
        final markerY = c.signal == 'BUY' ? yOf(c.low) + 8 : yOf(c.high) - 8;
        canvas.drawCircle(Offset(x, markerY), 3.0, Paint()..color = sigColor);
      }
    }

    if (showEma) {
      _drawLineSeries(canvas, candles, step, yOf, (c) => c.ema9, AppColors.goldBright, 1.4);
      _drawLineSeries(canvas, candles, step, yOf, (c) => c.ema21, const Color(0xFF38BDF8), 1.4);
      _drawLineSeries(canvas, candles, step, yOf, (c) => c.ema50, const Color(0xFFA855F7), 1.4);
    }

    if (showTradeLines) {
      for (final pos in openPositions) {
        _drawDashedLine(
          canvas,
          yOf(pos.entryPrice),
          chartWidth,
          AppColors.gold,
          '${pos.symbol} ${pos.type} ${pos.entryPrice.toStringAsFixed(digits)}',
        );
        _drawDashedLine(
          canvas,
          yOf(pos.stopLoss),
          chartWidth,
          AppColors.sellRed,
          'SL ${pos.stopLoss.toStringAsFixed(digits)}',
        );
        _drawDashedLine(
          canvas,
          yOf(pos.takeProfit),
          chartWidth,
          AppColors.buyGreen,
          'TP ${pos.takeProfit.toStringAsFixed(digits)}',
        );
      }
    }

    final liveY = yOf(currentPrice).clamp(topPad, topPad + chartHeight);
    canvas.drawLine(
      Offset(0, liveY),
      Offset(chartWidth, liveY),
      Paint()
        ..color = AppColors.gold
        ..strokeWidth = 1.2,
    );
    final badgeRect = Rect.fromLTWH(chartWidth + 2, liveY - 9, rightGutter - 4, 18);
    canvas.drawRRect(
      RRect.fromRectAndRadius(badgeRect, const Radius.circular(4)),
      Paint()..color = AppColors.gold,
    );
    _drawText(
      canvas,
      currentPrice.toStringAsFixed(digits),
      Offset(chartWidth + 5, liveY - 6),
      const TextStyle(
        color: AppColors.background,
        fontSize: 9.5,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  void _drawLineSeries(
    Canvas canvas,
    List<CandleData> candles,
    double step,
    double Function(double) yOf,
    double? Function(CandleData) selector,
    Color color,
    double width,
  ) {
    final path = Path();
    var started = false;
    for (var i = 0; i < candles.length; i++) {
      final v = selector(candles[i]);
      if (v == null) continue;
      final x = i * step + step / 2;
      final y = yOf(v);
      if (!started) {
        path.moveTo(x, y);
        started = true;
      } else {
        path.lineTo(x, y);
      }
    }
    if (started) {
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width,
      );
    }
  }

  void _drawDashedLine(
    Canvas canvas,
    double y,
    double width,
    Color color,
    String label,
  ) {
    final paint = Paint()
      ..color = color.withOpacity(0.8)
      ..strokeWidth = 1.0;
    const dash = 5.0;
    const gap = 4.0;
    double x = 0;
    while (x < width) {
      canvas.drawLine(Offset(x, y), Offset(math.min(x + dash, width), y), paint);
      x += dash + gap;
    }
    _drawText(
      canvas,
      label,
      Offset(6, y - 12),
      TextStyle(color: color, fontSize: 9.5, fontWeight: FontWeight.w600),
    );
  }

  void _drawText(Canvas canvas, String text, Offset offset, TextStyle style) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _CandlestickPainter oldDelegate) => true;
}
