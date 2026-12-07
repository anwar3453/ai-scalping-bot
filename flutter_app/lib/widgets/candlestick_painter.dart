import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/trading_models.dart';
import '../theme/app_theme.dart';

class CandlestickChartPainter extends CustomPainter {
  final List<CandleData> candles;
  final List<TradeRecord> openPositions;
  final double bidPrice;
  final int digits;
  final bool showEmas;
  final bool showTradeLines;

  const CandlestickChartPainter({
    required this.candles,
    required this.openPositions,
    required this.bidPrice,
    this.digits = 2,
    this.showEmas = true,
    this.showTradeLines = true,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = const Color(0xFF0B0B0F);
    canvas.drawRect(Offset.zero & size, bgPaint);

    if (candles.isEmpty) return;

    final double rightAxisW = digits >= 4 ? 64 : 58;
    const double padLeft = 8;
    const double padTop = 12;
    const double padBottom = 18;
    final double chartW = math.max(80, size.width - padLeft - rightAxisW);
    final double chartH = math.max(80, size.height - padTop - padBottom);

    double minP = double.infinity;
    double maxP = double.negativeInfinity;
    for (final c in candles) {
      if (c.low < minP) minP = c.low;
      if (c.high > maxP) maxP = c.high;
    }

    final baseSpan = math.max(math.pow(10, -digits).toDouble() * 10, maxP - minP);
    final lineBound = math.max(baseSpan * 2.5, bidPrice * 0.03);

    if (showTradeLines) {
      for (final p in openPositions) {
        if (p.entryPrice > 0 && (p.entryPrice - bidPrice).abs() < lineBound) {
          minP = math.min(minP, p.entryPrice);
          maxP = math.max(maxP, p.entryPrice);
        }
        if (p.stopLoss > 0 && (p.stopLoss - bidPrice).abs() < lineBound) {
          minP = math.min(minP, p.stopLoss);
          maxP = math.max(maxP, p.stopLoss);
        }
        if (p.takeProfit > 0 && (p.takeProfit - bidPrice).abs() < lineBound) {
          minP = math.min(minP, p.takeProfit);
          maxP = math.max(maxP, p.takeProfit);
        }
      }
    }

    final minTick = math.pow(10, -digits).toDouble();
    final padRange = math.max(minTick * 5, (maxP - minP) * 0.1);
    minP -= padRange;
    maxP += padRange;
    final range = math.max(minTick * 10, maxP - minP);

    double yFor(double price) => padTop + chartH - ((price - minP) / range) * chartH;

    // Grid lines & axis labels
    final gridPaint = Paint()
      ..color = const Color(0xFF1C1C24)
      ..strokeWidth = 1;

    for (int i = 0; i <= 4; i++) {
      final y = padTop + (chartH / 4) * i;
      canvas.drawLine(Offset(padLeft, y), Offset(padLeft + chartW, y), gridPaint);
      final price = maxP - (range / 4) * i;
      final tp = TextPainter(
        text: TextSpan(
          text: price.toStringAsFixed(digits),
          style: const TextStyle(color: AppColors.textMuted, fontSize: 9.0),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(padLeft + chartW + 4, y - 5));
    }

    final stepX = chartW / candles.length;
    final bodyW = math.max(2.5, math.min(12.0, stepX * 0.62));

    for (int i = 0; i < candles.length; i++) {
      final c = candles[i];
      final xCenter = padLeft + i * stepX + stepX / 2;
      final isBull = c.close >= c.open;
      final color = isBull ? AppColors.buyGreen : AppColors.sellRed;
      final paint = Paint()
        ..color = color
        ..strokeWidth = 1.2;

      canvas.drawLine(Offset(xCenter, yFor(c.high)), Offset(xCenter, yFor(c.low)), paint);

      final yOpen = yFor(c.open);
      final yClose = yFor(c.close);
      final top = math.min(yOpen, yClose);
      final h = math.max(1.5, (yClose - yOpen).abs());
      canvas.drawRect(Rect.fromLTWH(xCenter - bodyW / 2, top, bodyW, h), paint);
    }

    if (showEmas) {
      void drawEma(double? Function(CandleData) pick, Color color) {
        final path = Path();
        bool started = false;
        for (int i = 0; i < candles.length; i++) {
          final v = pick(candles[i]);
          if (v == null) continue;
          final x = padLeft + i * stepX + stepX / 2;
          final y = yFor(v);
          if (!started) {
            path.moveTo(x, y);
            started = true;
          } else {
            path.lineTo(x, y);
          }
        }
        canvas.drawPath(
          path,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3,
        );
      }

      drawEma((c) => c.ema9, AppColors.gold);
      drawEma((c) => c.ema21, const Color(0xFF38BDF8));
    }

    if (showTradeLines) {
      for (final p in openPositions) {
        if (p.entryPrice >= minP && p.entryPrice <= maxP) {
          final y = yFor(p.entryPrice);
          canvas.drawLine(
            Offset(padLeft, y),
            Offset(padLeft + chartW, y),
            Paint()
              ..color = p.type == 'BUY' ? AppColors.buyGreen : AppColors.sellRed
              ..strokeWidth = 1,
          );
        }
        if (p.stopLoss >= minP && p.stopLoss <= maxP) {
          final y = yFor(p.stopLoss);
          canvas.drawLine(
            Offset(padLeft, y),
            Offset(padLeft + chartW, y),
            Paint()
              ..color = AppColors.sellRed.withOpacity(0.75)
              ..strokeWidth = 0.9,
          );
        }
        if (p.takeProfit >= minP && p.takeProfit <= maxP) {
          final y = yFor(p.takeProfit);
          canvas.drawLine(
            Offset(padLeft, y),
            Offset(padLeft + chartW, y),
            Paint()
              ..color = AppColors.buyGreen.withOpacity(0.75)
              ..strokeWidth = 0.9,
          );
        }
      }
    }

    // Current bid line
    final bidY = yFor(bidPrice);
    if (bidY >= padTop && bidY <= padTop + chartH) {
      canvas.drawLine(
        Offset(padLeft, bidY),
        Offset(padLeft + chartW, bidY),
        Paint()
          ..color = AppColors.gold
          ..strokeWidth = 1.2,
      );
      canvas.drawRect(
        Rect.fromLTWH(padLeft + chartW + 2, bidY - 8, rightAxisW - 4, 16),
        Paint()..color = AppColors.gold,
      );
      final bidPainter = TextPainter(
        text: TextSpan(
          text: bidPrice.toStringAsFixed(digits),
          style: const TextStyle(
            color: AppColors.background,
            fontSize: 9.0,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      bidPainter.paint(canvas, Offset(padLeft + chartW + 5, bidY - 5.5));
    }
  }

  @override
  bool shouldRepaint(covariant CandlestickChartPainter oldDelegate) => true;
}
