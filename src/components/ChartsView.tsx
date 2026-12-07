import { ArrowDownRight, ArrowUpRight, Search } from 'lucide-react';
import type { DashboardSnapshot, Timeframe, TradeSide } from '../types/trading.ts';
import { CandlestickChart } from './CandlestickChart.tsx';

interface ChartsViewProps {
  snapshot: DashboardSnapshot;
  busyAction: string | null;
  onTimeframeChange: (tf: Timeframe) => void;
  onManualTrade: (side: TradeSide) => void;
  onCloseAll: () => void;
  onOpenSymbolPicker: () => void;
  onSelectSymbol: (symbol: string) => void;
}

export function ChartsView({
  snapshot,
  busyAction,
  onTimeframeChange,
  onManualTrade,
  onCloseAll,
  onOpenSymbolPicker,
  onSelectSymbol,
}: ChartsViewProps) {
  const {
    candles,
    analysis,
    openPositions,
    timeframe,
    activeSymbol,
    symbolSettings,
    availableSymbols,
  } = snapshot;

  const digits = analysis.digits ?? 2;
  const symCfg = symbolSettings[activeSymbol];
  const activeLot = symCfg?.lotSize ?? snapshot.risk.lotSize;
  const recentBullCount = candles.slice(-20).filter((c) => c.close >= c.open).length;
  const recentBearCount = candles.slice(-20).length - recentBullCount;
  const quickSymbols = availableSymbols.filter((s) => symbolSettings[s.symbol]?.monitored).slice(0, 8);

  return (
    <div className="space-y-5">
      {/* Multi-Symbol Quick Switcher + Search Trigger */}
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div className="flex items-center gap-1.5 overflow-x-auto pb-1">
          {quickSymbols.map((sym) => (
            <button
              key={sym.symbol}
              type="button"
              onClick={() => onSelectSymbol(sym.symbol)}
              className={`min-h-[36px] px-3 rounded-lg font-mono text-xs font-semibold whitespace-nowrap transition-colors ${
                sym.symbol === activeSymbol
                  ? 'bg-[#D4AF37] text-[#09090B]'
                  : 'bg-[#101014] border border-[#22222B] text-[#A1A1AA] hover:text-[#F5F2EB]'
              }`}
            >
              {sym.symbol}
            </button>
          ))}
        </div>

        <button
          type="button"
          onClick={onOpenSymbolPicker}
          className="min-h-[36px] px-3.5 rounded-xl bg-[#101014] border border-[#D4AF37]/40 text-xs font-semibold text-[#D4AF37] flex items-center gap-1.5"
        >
          <Search className="w-3.5 h-3.5" />
          All {availableSymbols.length} Symbols
        </button>
      </div>

      <div className="grid grid-cols-2 sm:grid-cols-4 gap-3">
        <div className="rounded-xl bg-[#101014] border border-[#22222B] p-3.5">
          <p className="text-[11px] text-[#8E8E98]">{activeSymbol} Bid / Ask</p>
          <p className="font-mono text-sm font-semibold text-[#D4AF37] mt-1 tabular-nums">
            {analysis.bid.toFixed(digits)} / {analysis.ask.toFixed(digits)}
          </p>
        </div>
        <div className="rounded-xl bg-[#101014] border border-[#22222B] p-3.5">
          <p className="text-[11px] text-[#8E8E98]">Market Direction</p>
          <p
            className={`font-mono text-sm font-semibold mt-1 ${
              analysis.direction === 'BULLISH'
                ? 'text-[#22C55E]'
                : analysis.direction === 'BEARISH'
                  ? 'text-[#EF4444]'
                  : 'text-[#D4AF37]'
            }`}
          >
            {analysis.direction}
          </p>
        </div>
        <div className="rounded-xl bg-[#101014] border border-[#22222B] p-3.5">
          <p className="text-[11px] text-[#8E8E98]">Last 20 Candles</p>
          <p className="font-mono text-sm font-semibold mt-1 tabular-nums">
            <span className="text-[#22C55E]">{recentBullCount} Bull</span>
            <span className="text-[#71717A] mx-1.5">/</span>
            <span className="text-[#EF4444]">{recentBearCount} Bear</span>
          </p>
        </div>
        <div className="rounded-xl bg-[#101014] border border-[#22222B] p-3.5">
          <p className="text-[11px] text-[#8E8E98]">ATR(14) · RSI(14)</p>
          <p className="font-mono text-sm font-semibold text-[#F5F2EB] mt-1 tabular-nums">
            {analysis.atr14.toFixed(Math.min(digits + 1, 5))} · {analysis.rsi14.toFixed(1)}
          </p>
        </div>
      </div>

      <CandlestickChart
        candles={candles}
        analysis={analysis}
        openPositions={openPositions}
        timeframe={timeframe}
        onTimeframeChange={onTimeframeChange}
        onOpenSymbolPicker={onOpenSymbolPicker}
      />

      <div className="rounded-2xl bg-[#101014] border border-[#22222B] p-4 flex flex-wrap items-center justify-between gap-3">
        <div className="text-xs text-[#A1A1AA]">
          {activeSymbol} Order Size: <span className="font-mono text-[#D4AF37] font-semibold">{activeLot.toFixed(2)} lot</span> ·{' '}
          {symCfg?.useDynamicAtr !== false
            ? `Dynamic ATR SL (${symCfg?.atrSlMultiplier ?? 1.5}x) / TP (${symCfg?.atrTpMultiplier ?? 2.4}x)`
            : `Fixed SL ${symCfg?.fixedSlPoints ?? 250} / TP ${symCfg?.fixedTpPoints ?? 400} pts`}
        </div>

        <div className="flex items-center gap-2.5 w-full sm:w-auto">
          <button
            type="button"
            disabled={busyAction !== null}
            onClick={() => onManualTrade('BUY')}
            className="flex-1 sm:flex-initial min-h-[44px] px-5 py-2.5 rounded-xl bg-[#16A34A] hover:bg-[#22C55E] text-white text-xs font-semibold flex items-center justify-center gap-1.5"
          >
            <ArrowUpRight className="w-4 h-4" />
            BUY {analysis.ask.toFixed(digits)}
          </button>
          <button
            type="button"
            disabled={busyAction !== null}
            onClick={() => onManualTrade('SELL')}
            className="flex-1 sm:flex-initial min-h-[44px] px-5 py-2.5 rounded-xl bg-[#DC2626] hover:bg-[#EF4444] text-white text-xs font-semibold flex items-center justify-center gap-1.5"
          >
            <ArrowDownRight className="w-4 h-4" />
            SELL {analysis.bid.toFixed(digits)}
          </button>
          <button
            type="button"
            disabled={busyAction !== null || openPositions.length === 0}
            onClick={onCloseAll}
            className="min-h-[44px] px-4 py-2.5 rounded-xl bg-[#191920] border border-[#2C2C38] text-xs font-semibold text-[#F5F2EB] disabled:opacity-45"
          >
            CLOSE ALL
          </button>
        </div>
      </div>
    </div>
  );
}
