import { useEffect, useMemo, useRef, useState } from 'react';
import { ChevronDown, Minus, Plus, RotateCcw } from 'lucide-react';
import type { Candle, MarketAnalysis, Timeframe, TradeRecord } from '../types/trading.ts';
import { ALL_TIMEFRAMES } from '../types/trading.ts';

interface CandlestickChartProps {
  candles: Candle[];
  analysis: MarketAnalysis;
  openPositions: TradeRecord[];
  timeframe: Timeframe;
  onTimeframeChange: (tf: Timeframe) => void;
  onOpenSymbolPicker?: () => void;
  compact?: boolean;
}

export function CandlestickChart({
  candles,
  analysis,
  openPositions,
  timeframe,
  onTimeframeChange,
  onOpenSymbolPicker,
  compact = false,
}: CandlestickChartProps) {
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const containerRef = useRef<HTMLDivElement | null>(null);
  const [visibleCount, setVisibleCount] = useState(compact ? 45 : 65);
  const [panOffset, setPanOffset] = useState(0);
  const [showEmas, setShowEmas] = useState(true);
  const [showRsi, setShowRsi] = useState(!compact);
  const [showTradeLines, setShowTradeLines] = useState(true);
  const [hoverIdx, setHoverIdx] = useState<number | null>(null);
  const dragStartRef = useRef<{ x: number; startOffset: number } | null>(null);

  const digits = analysis.digits ?? 2;
  const symbolOpenPositions = useMemo(
    () => openPositions.filter((p) => p.symbol === analysis.symbol),
    [openPositions, analysis.symbol]
  );

  const slicedCandles = useMemo(() => {
    const total = candles.length;
    if (total === 0) return [];
    const end = Math.max(10, total - panOffset);
    const start = Math.max(0, end - visibleCount);
    return candles.slice(start, end);
  }, [candles, visibleCount, panOffset]);

  const hoveredCandle =
    hoverIdx !== null && slicedCandles[hoverIdx]
      ? slicedCandles[hoverIdx]
      : slicedCandles[slicedCandles.length - 1];

  useEffect(() => {
    const canvas = canvasRef.current;
    const container = containerRef.current;
    if (!canvas || !container) return;

    const dpr = window.devicePixelRatio || 1;
    const width = container.clientWidth;
    const height = compact ? 240 : showRsi ? 410 : 340;
    canvas.width = Math.floor(width * dpr);
    canvas.height = Math.floor(height * dpr);
    canvas.style.width = `${width}px`;
    canvas.style.height = `${height}px`;

    const ctx = canvas.getContext('2d');
    if (!ctx) return;
    ctx.scale(dpr, dpr);

    ctx.fillStyle = '#0B0B0F';
    ctx.fillRect(0, 0, width, height);

    if (slicedCandles.length === 0) return;

    const rightAxisW = digits >= 4 ? 76 : 68;
    const padLeft = 10;
    const padTop = 14;
    const rsiHeight = showRsi ? 74 : 0;
    const timeAxisH = 22;
    const chartW = Math.max(100, width - padLeft - rightAxisW);
    const chartH = Math.max(100, height - padTop - rsiHeight - timeAxisH - (showRsi ? 12 : 0));

    let minPrice = Infinity;
    let maxPrice = -Infinity;
    for (const c of slicedCandles) {
      if (c.low < minPrice) minPrice = c.low;
      if (c.high > maxPrice) maxPrice = c.high;
    }

    if (showTradeLines) {
      for (const p of symbolOpenPositions) {
        if (p.entryPrice > 0) {
          minPrice = Math.min(minPrice, p.entryPrice);
          maxPrice = Math.max(maxPrice, p.entryPrice);
        }
        if (p.stopLoss > 0 && Math.abs(p.stopLoss - analysis.bid) < analysis.bid * 0.08) {
          minPrice = Math.min(minPrice, p.stopLoss);
          maxPrice = Math.max(maxPrice, p.stopLoss);
        }
        if (p.takeProfit > 0 && Math.abs(p.takeProfit - analysis.bid) < analysis.bid * 0.08) {
          minPrice = Math.min(minPrice, p.takeProfit);
          maxPrice = Math.max(maxPrice, p.takeProfit);
        }
      }
    }

    const pricePadding = Math.max(Math.pow(10, -digits) * 15, (maxPrice - minPrice) * 0.1);
    minPrice -= pricePadding;
    maxPrice += pricePadding;
    const priceRange = Math.max(Math.pow(10, -digits) * 5, maxPrice - minPrice);

    const yForPrice = (price: number) =>
      padTop + chartH - ((price - minPrice) / priceRange) * chartH;

    // Grid lines
    ctx.strokeStyle = '#1B1B23';
    ctx.lineWidth = 1;
    ctx.font = '10.5px "JetBrains Mono", monospace';
    ctx.fillStyle = '#71717A';
    const gridRows = 5;
    for (let i = 0; i <= gridRows; i++) {
      const y = padTop + (chartH / gridRows) * i;
      ctx.beginPath();
      ctx.moveTo(padLeft, y);
      ctx.lineTo(padLeft + chartW, y);
      ctx.stroke();

      const priceLabel = (maxPrice - (priceRange / gridRows) * i).toFixed(digits);
      ctx.fillText(priceLabel, padLeft + chartW + 6, y + 4);
    }

    const stepX = chartW / slicedCandles.length;
    const bodyW = Math.max(3, Math.min(14, stepX * 0.64));

    slicedCandles.forEach((c, idx) => {
      const xCenter = padLeft + idx * stepX + stepX / 2;
      const isBull = c.close >= c.open;
      const color = isBull ? '#22C55E' : '#EF4444';

      const yHigh = yForPrice(c.high);
      const yLow = yForPrice(c.low);
      const yOpen = yForPrice(c.open);
      const yClose = yForPrice(c.close);

      ctx.strokeStyle = color;
      ctx.lineWidth = 1.2;
      ctx.beginPath();
      ctx.moveTo(xCenter, yHigh);
      ctx.lineTo(xCenter, yLow);
      ctx.stroke();

      const top = Math.min(yOpen, yClose);
      const bodyH = Math.max(1.5, Math.abs(yClose - yOpen));
      ctx.fillStyle = color;
      ctx.fillRect(xCenter - bodyW / 2, top, bodyW, bodyH);

      if (c.signal === 'BUY') {
        ctx.fillStyle = '#22C55E';
        ctx.beginPath();
        ctx.moveTo(xCenter, yLow + 5);
        ctx.lineTo(xCenter - 4, yLow + 12);
        ctx.lineTo(xCenter + 4, yLow + 12);
        ctx.closePath();
        ctx.fill();
      } else if (c.signal === 'SELL') {
        ctx.fillStyle = '#EF4444';
        ctx.beginPath();
        ctx.moveTo(xCenter, yHigh - 5);
        ctx.lineTo(xCenter - 4, yHigh - 12);
        ctx.lineTo(xCenter + 4, yHigh - 12);
        ctx.closePath();
        ctx.fill();
      }
    });

    if (showEmas) {
      const drawEma = (key: 'ema9' | 'ema21' | 'ema50', stroke: string) => {
        ctx.strokeStyle = stroke;
        ctx.lineWidth = 1.4;
        ctx.beginPath();
        let started = false;
        slicedCandles.forEach((c, idx) => {
          const val = c[key];
          if (typeof val !== 'number') return;
          const x = padLeft + idx * stepX + stepX / 2;
          const y = yForPrice(val);
          if (!started) {
            ctx.moveTo(x, y);
            started = true;
          } else {
            ctx.lineTo(x, y);
          }
        });
        ctx.stroke();
      };
      drawEma('ema9', '#D4AF37');
      drawEma('ema21', '#38BDF8');
      drawEma('ema50', '#A855F7');
    }

    if (showTradeLines) {
      symbolOpenPositions.forEach((pos) => {
        const drawLine = (price: number, color: string, label: string, dashed: boolean) => {
          if (price < minPrice || price > maxPrice) return;
          const y = yForPrice(price);
          ctx.save();
          ctx.strokeStyle = color;
          ctx.lineWidth = 1;
          if (dashed) ctx.setLineDash([4, 3]);
          ctx.beginPath();
          ctx.moveTo(padLeft, y);
          ctx.lineTo(padLeft + chartW, y);
          ctx.stroke();
          ctx.restore();

          ctx.fillStyle = color;
          ctx.font = '10px "JetBrains Mono", monospace';
          ctx.fillText(label, padLeft + 6, y - 3);
        };

        drawLine(
          pos.entryPrice,
          pos.type === 'BUY' ? '#22C55E' : '#EF4444',
          `${pos.type} ${pos.lotSize.toFixed(2)} @ ${pos.entryPrice.toFixed(digits)}`,
          false
        );
        if (pos.stopLoss > 0) {
          drawLine(pos.stopLoss, '#F87171', `SL ${pos.stopLoss.toFixed(digits)}`, true);
        }
        if (pos.takeProfit > 0) {
          drawLine(pos.takeProfit, '#4ADE80', `TP ${pos.takeProfit.toFixed(digits)}`, true);
        }
      });
    }

    const bidY = yForPrice(analysis.bid);
    if (bidY >= padTop && bidY <= padTop + chartH) {
      ctx.save();
      ctx.strokeStyle = '#D4AF37';
      ctx.lineWidth = 1.2;
      ctx.setLineDash([3, 3]);
      ctx.beginPath();
      ctx.moveTo(padLeft, bidY);
      ctx.lineTo(padLeft + chartW, bidY);
      ctx.stroke();
      ctx.restore();

      ctx.fillStyle = '#D4AF37';
      ctx.fillRect(padLeft + chartW + 2, bidY - 9, rightAxisW - 4, 18);
      ctx.fillStyle = '#09090B';
      ctx.font = 'bold 10px "JetBrains Mono", monospace';
      ctx.fillText(analysis.bid.toFixed(digits), padLeft + chartW + 5, bidY + 3.5);
    }

    if (showRsi) {
      const rsiTop = padTop + chartH + 12;
      ctx.strokeStyle = '#1F1F28';
      ctx.lineWidth = 1;
      ctx.strokeRect(padLeft, rsiTop, chartW, rsiHeight);

      const yRsi = (v: number) => rsiTop + rsiHeight - (v / 100) * rsiHeight;
      ctx.save();
      ctx.setLineDash([3, 3]);
      ctx.strokeStyle = '#3F3F46';
      [70, 30].forEach((lvl) => {
        const y = yRsi(lvl);
        ctx.beginPath();
        ctx.moveTo(padLeft, y);
        ctx.lineTo(padLeft + chartW, y);
        ctx.stroke();
      });
      ctx.restore();

      ctx.strokeStyle = '#D4AF37';
      ctx.lineWidth = 1.4;
      ctx.beginPath();
      slicedCandles.forEach((c, idx) => {
        const x = padLeft + idx * stepX + stepX / 2;
        const y = yRsi(c.rsi ?? 50);
        if (idx === 0) ctx.moveTo(x, y);
        else ctx.lineTo(x, y);
      });
      ctx.stroke();

      ctx.fillStyle = '#A1A1AA';
      ctx.font = '10px "JetBrains Mono", monospace';
      ctx.fillText(`RSI(14): ${analysis.rsi14.toFixed(1)}`, padLeft + 6, rsiTop + 12);
    }

    const timeY = height - 6;
    ctx.fillStyle = '#71717A';
    ctx.font = '10px "JetBrains Mono", monospace';
    const labelStep = Math.max(1, Math.floor(slicedCandles.length / 5));
    for (let i = 0; i < slicedCandles.length; i += labelStep) {
      const c = slicedCandles[i];
      const d = new Date(c.time * 1000);
      const label =
        timeframe === 'D1' || timeframe === 'W1' || timeframe === 'MN1'
          ? `${d.getUTCMonth() + 1}/${d.getUTCDate()}`
          : `${String(d.getUTCHours()).padStart(2, '0')}:${String(d.getUTCMinutes()).padStart(2, '0')}`;
      const x = padLeft + i * stepX;
      ctx.fillText(label, x, timeY);
    }

    if (hoverIdx !== null && hoverIdx >= 0 && hoverIdx < slicedCandles.length) {
      const x = padLeft + hoverIdx * stepX + stepX / 2;
      ctx.save();
      ctx.strokeStyle = 'rgba(212, 175, 55, 0.45)';
      ctx.setLineDash([2, 2]);
      ctx.beginPath();
      ctx.moveTo(x, padTop);
      ctx.lineTo(x, padTop + chartH);
      ctx.stroke();
      ctx.restore();
    }
  }, [
    slicedCandles,
    analysis,
    symbolOpenPositions,
    showEmas,
    showRsi,
    showTradeLines,
    hoverIdx,
    compact,
    timeframe,
    digits,
  ]);

  return (
    <div className="rounded-2xl bg-[#101014] border border-[#23232C] overflow-hidden">
      <div className="px-4 py-3 border-b border-[#1E1E26] flex flex-wrap items-center justify-between gap-3">
        <div className="flex items-center gap-2.5 flex-wrap">
          {onOpenSymbolPicker ? (
            <button
              type="button"
              onClick={onOpenSymbolPicker}
              className="min-h-[34px] px-3 rounded-lg bg-[#17171F] border border-[#D4AF37]/40 text-xs font-bold text-[#F5F2EB] flex items-center gap-1.5 hover:border-[#D4AF37]"
            >
              <span>{analysis.symbol}</span>
              <ChevronDown className="w-3.5 h-3.5 text-[#D4AF37]" />
            </button>
          ) : (
            <span className="font-['Outfit'] text-sm font-semibold text-[#F5F2EB]">
              {analysis.symbol}
            </span>
          )}
          <span className="text-xs text-[#71717A]" aria-hidden="true">·</span>
          <span className="font-mono text-xs text-[#D4AF37] tabular-nums">
            Bid {analysis.bid.toFixed(digits)} / Ask {analysis.ask.toFixed(digits)}
          </span>
          <span className="text-xs text-[#71717A]" aria-hidden="true">·</span>
          <span
            className={`text-xs font-semibold ${
              analysis.direction === 'BULLISH'
                ? 'text-[#22C55E]'
                : analysis.direction === 'BEARISH'
                  ? 'text-[#EF4444]'
                  : 'text-[#D4AF37]'
            }`}
          >
            {analysis.direction}
          </span>
        </div>

        <div className="flex items-center gap-1.5">
          <button
            type="button"
            onClick={() => setShowEmas((v) => !v)}
            className={`min-h-[34px] px-2.5 py-1 rounded-lg text-[11px] font-medium border transition-colors ${
              showEmas
                ? 'bg-[#D4AF37]/15 border-[#D4AF37]/50 text-[#D4AF37]'
                : 'bg-[#16161C] border-[#262630] text-[#8E8E98]'
            }`}
          >
            EMA 9/21/50
          </button>
          {!compact && (
            <button
              type="button"
              onClick={() => setShowRsi((v) => !v)}
              className={`min-h-[34px] px-2.5 py-1 rounded-lg text-[11px] font-medium border transition-colors ${
                showRsi
                  ? 'bg-[#D4AF37]/15 border-[#D4AF37]/50 text-[#D4AF37]'
                  : 'bg-[#16161C] border-[#262630] text-[#8E8E98]'
              }`}
            >
              RSI(14)
            </button>
          )}
          <button
            type="button"
            onClick={() => setShowTradeLines((v) => !v)}
            className={`min-h-[34px] px-2.5 py-1 rounded-lg text-[11px] font-medium border transition-colors ${
              showTradeLines
                ? 'bg-[#D4AF37]/15 border-[#D4AF37]/50 text-[#D4AF37]'
                : 'bg-[#16161C] border-[#262630] text-[#8E8E98]'
            }`}
          >
            SL/TP Lines
          </button>
          <button
            type="button"
            aria-label="Zoom In"
            onClick={() => setVisibleCount((c) => Math.max(18, c - 12))}
            className="min-h-[34px] min-w-[34px] flex items-center justify-center rounded-lg bg-[#16161C] border border-[#262630] text-[#C8C8D0] hover:border-[#D4AF37]"
          >
            <Plus className="w-3.5 h-3.5" />
          </button>
          <button
            type="button"
            aria-label="Zoom Out"
            onClick={() => setVisibleCount((c) => Math.min(140, c + 12))}
            className="min-h-[34px] min-w-[34px] flex items-center justify-center rounded-lg bg-[#16161C] border border-[#262630] text-[#C8C8D0] hover:border-[#D4AF37]"
          >
            <Minus className="w-3.5 h-3.5" />
          </button>
          {panOffset > 0 && (
            <button
              type="button"
              aria-label="Reset pan to live"
              onClick={() => setPanOffset(0)}
              className="min-h-[34px] min-w-[34px] flex items-center justify-center rounded-lg bg-[#16161C] border border-[#262630] text-[#D4AF37]"
            >
              <RotateCcw className="w-3.5 h-3.5" />
            </button>
          )}
        </div>
      </div>

      <div className="px-3 py-2 border-b border-[#1E1E26] flex items-center gap-1 overflow-x-auto bg-[#0D0D11]">
        {ALL_TIMEFRAMES.map((tf) => (
          <button
            key={tf}
            type="button"
            onClick={() => onTimeframeChange(tf)}
            className={`min-h-[34px] px-2.5 py-1 rounded-lg font-mono text-xs font-semibold transition-colors whitespace-nowrap shrink-0 ${
              timeframe === tf
                ? 'bg-[#D4AF37] text-[#09090B]'
                : 'text-[#8E8E98] hover:text-[#F5F2EB] hover:bg-[#191920]'
            }`}
          >
            {tf}
          </button>
        ))}
      </div>

      {hoveredCandle && (
        <div className="px-4 py-1.5 bg-[#0B0B0F] border-b border-[#191920] flex flex-wrap items-center gap-x-4 gap-y-1 font-mono text-[11px] text-[#A1A1AA] tabular-nums">
          <span>O {hoveredCandle.open.toFixed(digits)}</span>
          <span>H {hoveredCandle.high.toFixed(digits)}</span>
          <span>L {hoveredCandle.low.toFixed(digits)}</span>
          <span className={hoveredCandle.close >= hoveredCandle.open ? 'text-[#22C55E]' : 'text-[#EF4444]'}>
            C {hoveredCandle.close.toFixed(digits)}
          </span>
          <span>ATR {analysis.atr14.toFixed(Math.min(digits + 1, 5))}</span>
          <span className="text-[#D4AF37]">{hoveredCandle.pattern ?? analysis.candlestickPattern}</span>
        </div>
      )}

      <div
        ref={containerRef}
        className="w-full relative select-none cursor-crosshair touch-pan-y"
        onMouseDown={(e) => {
          dragStartRef.current = { x: e.clientX, startOffset: panOffset };
        }}
        onMouseMove={(e) => {
          const rect = e.currentTarget.getBoundingClientRect();
          const relX = e.clientX - rect.left - 10;
          const chartW = Math.max(100, rect.width - (digits >= 4 ? 86 : 78));
          const idx = Math.floor((relX / chartW) * slicedCandles.length);
          if (idx >= 0 && idx < slicedCandles.length) setHoverIdx(idx);
          if (dragStartRef.current) {
            const dx = e.clientX - dragStartRef.current.x;
            const candleStep = chartW / Math.max(1, slicedCandles.length);
            const deltaCandles = Math.round(dx / Math.max(4, candleStep));
            setPanOffset(Math.max(0, Math.min(candles.length - 15, dragStartRef.current.startOffset + deltaCandles)));
          }
        }}
        onMouseUp={() => {
          dragStartRef.current = null;
        }}
        onMouseLeave={() => {
          dragStartRef.current = null;
          setHoverIdx(null);
        }}
        onWheel={(e) => {
          if (Math.abs(e.deltaY) > 4) {
            setVisibleCount((c) => Math.max(18, Math.min(140, c + (e.deltaY > 0 ? 6 : -6))));
          }
        }}
      >
        <canvas ref={canvasRef} className="block w-full" />
      </div>
    </div>
  );
}
