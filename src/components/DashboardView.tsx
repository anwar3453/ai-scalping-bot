import { AlertOctagon, ArrowDownRight, ArrowUpRight, PlusCircle, Power, XCircle } from 'lucide-react';
import type { DashboardSnapshot, Timeframe, TradeSide } from '../types/trading.ts';
import { CandlestickChart } from './CandlestickChart.tsx';

interface DashboardViewProps {
  snapshot: DashboardSnapshot;
  busyAction: string | null;
  onToggleAutoTrading: (next: boolean) => void;
  onManualTrade: (side: TradeSide) => void;
  onCloseTrade: (tradeId: string) => void;
  onCloseAll: () => void;
  onEmergencyStop: () => void;
  onResetEmergency: () => void;
  onLotChange: (lot: number) => void;
  onTimeframeChange: (tf: Timeframe) => void;
  onSelectSymbol: (symbol: string) => void;
  onOpenSymbolPicker: () => void;
  onNavigateCharts: () => void;
}

function formatMoney(v: number): string {
  const sign = v < 0 ? '-' : '';
  return `${sign}$${Math.abs(v).toLocaleString('en-US', {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  })}`;
}

export function DashboardView({
  snapshot,
  busyAction,
  onToggleAutoTrading,
  onManualTrade,
  onCloseTrade,
  onCloseAll,
  onEmergencyStop,
  onResetEmergency,
  onLotChange,
  onTimeframeChange,
  onSelectSymbol,
  onOpenSymbolPicker,
  onNavigateCharts,
}: DashboardViewProps) {
  const {
    stats,
    mt5,
    risk,
    analysis,
    monitoredAnalyses,
    openPositions,
    candles,
    timeframe,
    activeSymbol,
    symbolSettings,
    availableSymbols,
  } = snapshot;

  const isLiveBroker = stats.dataSource === 'MT5_LIVE_BROKER' && mt5.status === 'EA_CONNECTED';
  const isRealDisconnected = mt5.accountMode === 'REAL' && mt5.status !== 'EA_CONNECTED';
  const activeCfg = symbolSettings[activeSymbol];
  const activeLot = activeCfg?.lotSize ?? risk.lotSize;
  const digits = analysis.digits ?? 2;
  const monitoredList = Object.values(monitoredAnalyses);

  return (
    <div className="space-y-6">
      {/* Explicit Data Source & Account Mode Banner */}
      <div
        className={`rounded-2xl px-4 py-3 border flex flex-wrap items-center justify-between gap-3 ${
          isLiveBroker
            ? 'bg-[#16A34A]/10 border-[#16A34A]/40'
            : isRealDisconnected
              ? 'bg-[#DC2626]/10 border-[#DC2626]/40'
              : 'bg-[#D4AF37]/10 border-[#D4AF37]/30'
        }`}
      >
        <div className="text-xs leading-relaxed">
          <span className="font-semibold text-[#F5F2EB]">
            {isLiveBroker
              ? 'LIVE MT5 BROKER FEED'
              : isRealDisconnected
                ? 'REAL ACCOUNT DISCONNECTED'
                : 'SIMULATED DEMO ENGINE'}
          </span>
          <span className="mx-2 text-[#71717A]" aria-hidden="true">·</span>
          <span className="text-[#D4D4D8]">
            {mt5.brokerName} ({mt5.server}) · {mt5.totalAvailableSymbols} Symbols ({mt5.symbolCatalogSource === 'MT5_BROKER_LIVE' ? 'Live MT5' : 'EXNESS DEMO'})
          </span>
          {!isLiveBroker && !isRealDisconnected && (
            <span className="block sm:inline sm:ml-2 text-[#D4AF37]">
              Test all instruments on EXNESS DEMO before enabling live REAL trading.
            </span>
          )}
        </div>

        <div className="font-mono text-xs text-[#F5F2EB] tabular-nums whitespace-nowrap">
          MT5 Status: {mt5.status === 'EA_CONNECTED' ? 'EA Connected' : mt5.status === 'SIMULATED_DEMO' ? 'Demo Engine' : 'Disconnected'}
        </div>
      </div>

      {/* Global Emergency Stop / Auto-Paused Banner */}
      {(risk.emergencyStopTriggered || risk.autoPausedReason) && (
        <div className="rounded-2xl px-4 py-3 bg-[#DC2626]/15 border border-[#DC2626]/50 flex flex-wrap items-center justify-between gap-3">
          <div className="flex items-center gap-2.5 text-xs text-[#FCA5A5]">
            <AlertOctagon className="w-4 h-4 text-[#EF4444] shrink-0" />
            <span>
              <strong>Global Trading Paused:</strong> {risk.autoPausedReason ?? 'Global Emergency Stop Active'}
            </span>
          </div>
          <button
            type="button"
            onClick={onResetEmergency}
            className="min-h-[38px] px-3 py-1.5 rounded-lg bg-[#D4AF37] text-[#09090B] text-xs font-semibold"
          >
            Reset Guard & Resume
          </button>
        </div>
      )}

      {/* Instant Bot Start / Stop HUD Card */}
      <div className="rounded-2xl bg-[#101014] border border-[#24242D] p-5 flex flex-col sm:flex-row items-center justify-between gap-4">
        <div className="flex items-center gap-4">
          <div
            className={`w-14 h-14 rounded-full flex items-center justify-center border-2 transition-all ${
              risk.autoTrading
                ? 'border-[#22C55E] bg-[#22C55E]/15 shadow-[0_0_24px_rgba(34,197,94,0.35)] animate-pulse'
                : 'border-[#71717A]/50 bg-[#16161C]'
            }`}
          >
            <Power className={`w-6 h-6 ${risk.autoTrading ? 'text-[#22C55E]' : 'text-[#A1A1AA]'}`} />
          </div>
          <div>
            <p
              className={`text-lg font-bold tracking-wide ${
                risk.autoTrading ? 'text-[#22C55E]' : 'text-[#F5F2EB]'
              }`}
            >
              {risk.autoTrading ? 'BOT RUNNING' : 'BOT STOPPED'}
            </p>
            <p className="text-xs font-mono text-[#A1A1AA]">
              MT5 #{mt5.login} · {mt5.brokerName} · {activeSymbol} ({activeLot.toFixed(2)} lot)
            </p>
          </div>
        </div>

        <div className="flex items-center gap-3 w-full sm:w-auto">
          <button
            type="button"
            disabled={busyAction === 'risk' || risk.autoTrading}
            onClick={() => onToggleAutoTrading(true)}
            className="flex-1 sm:flex-initial min-h-[44px] px-5 py-2.5 rounded-xl bg-[#22C55E] hover:bg-[#16A34A] disabled:opacity-45 text-[#09090B] font-bold text-sm transition"
          >
            Start bot
          </button>
          <button
            type="button"
            disabled={busyAction === 'risk' || !risk.autoTrading}
            onClick={() => onToggleAutoTrading(false)}
            className="flex-1 sm:flex-initial min-h-[44px] px-5 py-2.5 rounded-xl bg-[#EF4444] hover:bg-[#DC2626] disabled:opacity-45 text-white font-bold text-sm transition"
          >
            Stop bot
          </button>
        </div>
      </div>

      {/* 12 Required Dashboard Metrics */}
      <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-4 gap-3">
        {[
          { label: 'Account Balance', value: formatMoney(stats.balance), tone: 'text-[#F5F2EB]' },
          { label: 'Equity', value: formatMoney(stats.equity), tone: 'text-[#D4AF37]' },
          { label: 'Daily Profit', value: formatMoney(stats.dailyProfit), tone: 'text-[#22C55E]' },
          { label: 'Daily Loss', value: formatMoney(stats.dailyLoss), tone: 'text-[#EF4444]' },
          {
            label: 'Total Net Profit',
            value: formatMoney(stats.netProfit),
            tone: stats.netProfit >= 0 ? 'text-[#22C55E]' : 'text-[#EF4444]',
          },
          { label: 'Total Trades', value: String(stats.totalTrades), tone: 'text-[#F5F2EB]' },
          { label: 'Winning Trades', value: String(stats.winningTrades), tone: 'text-[#22C55E]' },
          { label: 'Losing Trades', value: String(stats.losingTrades), tone: 'text-[#EF4444]' },
          { label: 'Win Rate', value: `${stats.winRate.toFixed(1)}%`, tone: 'text-[#D4AF37]' },
          {
            label: 'Open Positions (Global)',
            value: `${stats.openPositionsCount} / ${risk.maxPositions}`,
            tone: 'text-[#F5F2EB]',
          },
          {
            label: 'MT5 Connection',
            value:
              mt5.status === 'EA_CONNECTED'
                ? 'Connected (VPS)'
                : mt5.status === 'SIMULATED_DEMO'
                  ? 'Demo Simulator'
                  : 'Disconnected',
            tone: mt5.status === 'EA_CONNECTED' ? 'text-[#22C55E]' : 'text-[#D4AF37]',
          },
          {
            label: 'Account Mode',
            value: `${mt5.accountMode} · ${mt5.brokerName}`,
            tone: mt5.accountMode === 'REAL' ? 'text-[#EF4444]' : 'text-[#D4AF37]',
          },
        ].map((metric) => (
          <div key={metric.label} className="rounded-xl bg-[#101014] border border-[#22222B] p-4">
            <p className="text-xs text-[#8E8E98] truncate">{metric.label}</p>
            <p className={`font-mono text-base sm:text-lg font-semibold mt-1 tabular-nums truncate ${metric.tone}`}>
              {metric.value}
            </p>
          </div>
        ))}
      </div>

      {/* Simultaneous Multi-Symbol Watchlist */}
      <div className="rounded-2xl bg-[#101014] border border-[#22222B] p-4 space-y-3">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <div>
            <h2 className="font-['Outfit'] text-sm font-semibold text-[#F5F2EB]">
              Simultaneous Multi-Symbol Monitor ({monitoredList.length} Active)
            </h2>
            <p className="text-xs text-[#8E8E98]">
              Click any monitored instrument to inspect chart & settings, or browse all {availableSymbols.length} MT5 symbols.
            </p>
          </div>
          <button
            type="button"
            onClick={onOpenSymbolPicker}
            className="min-h-[38px] px-3.5 py-2 rounded-xl bg-[#17171F] border border-[#D4AF37]/40 text-xs font-semibold text-[#D4AF37] flex items-center gap-1.5 hover:border-[#D4AF37]"
          >
            <PlusCircle className="w-3.5 h-3.5" />
            Search All Symbols ({availableSymbols.length})
          </button>
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3">
          {monitoredList.map((m) => {
            const isSelected = m.symbol === activeSymbol;
            const symPosCount = openPositions.filter((p) => p.symbol === m.symbol).length;
            const symCfg = symbolSettings[m.symbol];

            return (
              <button
                key={m.symbol}
                type="button"
                onClick={() => onSelectSymbol(m.symbol)}
                className={`text-left p-3.5 rounded-xl border transition-colors ${
                  isSelected
                    ? 'bg-[#17171F] border-[#D4AF37]'
                    : 'bg-[#131318] border-[#22222B] hover:border-[#343442]'
                }`}
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="font-mono text-sm font-bold text-[#F5F2EB]">{m.symbol}</span>
                  <span className="text-[10px] font-medium text-[#8E8E98]">{m.category}</span>
                </div>
                <div className="font-mono text-sm font-semibold text-[#D4AF37] mt-1 tabular-nums">
                  {m.bid.toFixed(m.digits)} / {m.ask.toFixed(m.digits)}
                </div>
                <div className="mt-1.5 flex items-center justify-between text-[11px]">
                  <span
                    className={`font-semibold ${
                      m.m1Signal.includes('BUY')
                        ? 'text-[#22C55E]'
                        : m.m1Signal.includes('SELL')
                          ? 'text-[#EF4444]'
                          : 'text-[#A1A1AA]'
                    }`}
                  >
                    {m.m1Signal}
                  </span>
                  <span className="text-[#8E8E98] font-mono tabular-nums">
                    {symCfg?.autoTrading ? 'AI ON' : 'AI OFF'} · {symPosCount} pos
                  </span>
                </div>
              </button>
            );
          })}
        </div>
      </div>

      {/* Quick Execution & Global AI Control Strip */}
      <div className="rounded-2xl bg-[#101014] border border-[#22222B] p-4 space-y-4">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h2 className="font-['Outfit'] text-base font-semibold text-[#F5F2EB]">
              {activeSymbol} Quick Execution
            </h2>
            <p className="text-xs text-[#8E8E98] mt-0.5">
              Signal: <span className="text-[#D4AF37] font-semibold">{analysis.m1Signal}</span> · M5{' '}
              {analysis.m5Trend} · M15 {analysis.m15Trend} · Spread {analysis.spreadPoints} pts · ATR {analysis.atr14.toFixed(Math.min(digits + 1, 5))}
            </p>
          </div>

          <div className="flex items-center gap-2">
            <label className="text-xs text-[#A1A1AA]" htmlFor="quick-lot">
              {activeSymbol} Lot
            </label>
            <input
              id="quick-lot"
              type="number"
              min={0.01}
              max={5.0}
              step={0.01}
              value={activeLot}
              onChange={(e) => {
                const v = parseFloat(e.target.value);
                if (!Number.isNaN(v)) onLotChange(v);
              }}
              className="w-20 min-h-[40px] px-2.5 rounded-lg bg-[#17171E] border border-[#2A2A35] font-mono text-xs text-[#F5F2EB] tabular-nums text-center focus:outline-none focus:border-[#D4AF37]"
            />
            <button
              type="button"
              onClick={() => onToggleAutoTrading(!risk.autoTrading)}
              disabled={busyAction !== null}
              className={`min-h-[44px] px-4 py-2 rounded-xl text-xs font-semibold flex items-center gap-2 transition-colors whitespace-nowrap shrink-0 ${
                risk.autoTrading
                  ? 'bg-[#D4AF37] text-[#09090B]'
                  : 'bg-[#181820] border border-[#2E2E3A] text-[#F5F2EB] hover:border-[#D4AF37]'
              }`}
            >
              <Power className="w-4 h-4" />
              {risk.autoTrading ? 'GLOBAL AI: ON' : 'GLOBAL AI: OFF'}
            </button>
          </div>
        </div>

        <div className="grid grid-cols-2 sm:grid-cols-4 gap-3">
          <button
            type="button"
            disabled={busyAction !== null}
            onClick={() => onManualTrade('BUY')}
            className="min-h-[48px] px-4 py-3 rounded-xl bg-[#16A34A] hover:bg-[#22C55E] active:scale-[0.99] text-white font-semibold text-sm flex items-center justify-center gap-1.5 transition-all"
          >
            <ArrowUpRight className="w-4 h-4 shrink-0" />
            <span className="truncate">BUY {analysis.ask.toFixed(digits)}</span>
          </button>

          <button
            type="button"
            disabled={busyAction !== null}
            onClick={() => onManualTrade('SELL')}
            className="min-h-[48px] px-4 py-3 rounded-xl bg-[#DC2626] hover:bg-[#EF4444] active:scale-[0.99] text-white font-semibold text-sm flex items-center justify-center gap-1.5 transition-all"
          >
            <ArrowDownRight className="w-4 h-4 shrink-0" />
            <span className="truncate">SELL {analysis.bid.toFixed(digits)}</span>
          </button>

          <button
            type="button"
            disabled={busyAction !== null || openPositions.length === 0}
            onClick={onCloseAll}
            className="min-h-[48px] px-4 py-3 rounded-xl bg-[#1A1A22] hover:bg-[#252530] border border-[#2D2D3A] text-[#F5F2EB] font-semibold text-sm disabled:opacity-45 transition-colors"
          >
            CLOSE ALL ({openPositions.length})
          </button>

          <button
            type="button"
            disabled={busyAction !== null}
            onClick={onEmergencyStop}
            className="min-h-[48px] px-4 py-3 rounded-xl bg-[#7F1D1D]/40 hover:bg-[#991B1B]/60 border border-[#DC2626]/50 text-[#FCA5A5] font-semibold text-sm transition-colors"
          >
            EMERGENCY STOP
          </button>
        </div>
      </div>

      {/* Chart + Open Positions 2-Column Split */}
      <div className="grid grid-cols-1 xl:grid-cols-12 gap-6 items-start">
        <div className="xl:col-span-7 space-y-2">
          <div className="flex items-center justify-between">
            <h3 className="font-['Outfit'] text-sm font-semibold text-[#F5F2EB]">
              Live {activeSymbol} Chart ({timeframe})
            </h3>
            <button
              type="button"
              onClick={onNavigateCharts}
              className="text-xs font-medium text-[#D4AF37] hover:underline"
            >
              Open Full Chart
            </button>
          </div>
          <CandlestickChart
            candles={candles}
            analysis={analysis}
            openPositions={openPositions}
            timeframe={timeframe}
            onTimeframeChange={onTimeframeChange}
            onOpenSymbolPicker={onOpenSymbolPicker}
            compact
          />
        </div>

        <div className="xl:col-span-5 rounded-2xl bg-[#101014] border border-[#22222B] overflow-hidden">
          <div className="px-4 py-3 border-b border-[#1E1E26] flex items-center justify-between">
            <h3 className="font-['Outfit'] text-sm font-semibold text-[#F5F2EB]">
              Active Open Positions (All Symbols)
            </h3>
            <span className="font-mono text-xs text-[#8E8E98] tabular-nums">
              {openPositions.length} / {risk.maxPositions}
            </span>
          </div>

          {openPositions.length === 0 ? (
            <div className="p-8 text-center text-xs text-[#8E8E98]">
              No open positions across any symbol. Enable Global AI or execute a manual trade above.
            </div>
          ) : (
            <div className="divide-y divide-[#1C1C24] max-h-[340px] overflow-y-auto">
              {openPositions.map((pos) => {
                const symMeta = availableSymbols.find((s) => s.symbol === pos.symbol);
                const d = symMeta?.digits ?? 2;
                return (
                  <div key={pos.id} className="px-4 py-3 flex items-center justify-between gap-3">
                    <div className="min-w-0">
                      <div className="flex items-center gap-2 text-xs">
                        <span className="font-mono font-bold text-[#D4AF37]">{pos.symbol}</span>
                        <span
                          className={`font-bold ${
                            pos.type === 'BUY' ? 'text-[#22C55E]' : 'text-[#EF4444]'
                          }`}
                        >
                          {pos.type}
                        </span>
                        <span className="font-mono text-[#F5F2EB] tabular-nums">
                          {pos.lotSize.toFixed(2)}
                        </span>
                        <span className="font-mono text-[#A1A1AA] tabular-nums">
                          @{pos.entryPrice.toFixed(d)}
                        </span>
                      </div>
                      <p className="text-[11px] text-[#71717A] mt-0.5 truncate">
                        SL {pos.stopLoss.toFixed(d)} · TP {pos.takeProfit.toFixed(d)}
                        {pos.breakEvenApplied ? ' · BE' : ''}
                        {pos.trailingStopActive ? ' · Trail' : ''}
                      </p>
                    </div>

                    <div className="flex items-center gap-3 shrink-0">
                      <span
                        className={`font-mono text-sm font-semibold tabular-nums ${
                          pos.profitLoss >= 0 ? 'text-[#22C55E]' : 'text-[#EF4444]'
                        }`}
                      >
                        {pos.profitLoss >= 0 ? '+' : ''}
                        {pos.profitLoss.toFixed(2)}
                      </span>
                      <button
                        type="button"
                        onClick={() => onCloseTrade(pos.id)}
                        aria-label={`Close ${pos.symbol} ${pos.type} ticket ${pos.ticket}`}
                        className="min-h-[36px] min-w-[36px] flex items-center justify-center rounded-lg text-[#A1A1AA] hover:text-[#EF4444] hover:bg-[#1A1A22]"
                      >
                        <XCircle className="w-4 h-4" />
                      </button>
                    </div>
                  </div>
                );
              })}
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
