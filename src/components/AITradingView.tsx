import { useState } from 'react';
import {
  Activity,
  AlertOctagon,
  ArrowDownRight,
  ArrowUpRight,
  CheckCircle2,
  ChevronDown,
  FlaskConical,
  Power,
  ShieldAlert,
  ShieldCheck,
} from 'lucide-react';
import type {
  AccountMode,
  DashboardSnapshot,
  RiskSettings,
  SymbolSettings,
  Timeframe,
  TradeSide,
} from '../types/trading.ts';
import { ALL_TIMEFRAMES } from '../types/trading.ts';
import { RealModeConfirmModal } from './RealModeConfirmModal.tsx';

interface AITradingViewProps {
  snapshot: DashboardSnapshot;
  busyAction: string | null;
  onUpdateRisk: (patch: Partial<RiskSettings>) => Promise<void>;
  onUpdateSymbolSettings: (symbol: string, patch: Partial<SymbolSettings>) => Promise<void>;
  onManualTrade: (side: TradeSide) => void;
  onCloseAll: () => void;
  onEmergencyStop: () => void;
  onResetEmergency: () => void;
  onSwitchAccountMode: (mode: AccountMode, confirmed: boolean) => Promise<void>;
  onOpenSymbolPicker: () => void;
  onSelectSymbol: (symbol: string) => void;
  onRunExnessDemoTests: () => Promise<void>;
}

export function AITradingView({
  snapshot,
  busyAction,
  onUpdateRisk,
  onUpdateSymbolSettings,
  onManualTrade,
  onCloseAll,
  onEmergencyStop,
  onResetEmergency,
  onSwitchAccountMode,
  onOpenSymbolPicker,
  onSelectSymbol,
  onRunExnessDemoTests,
}: AITradingViewProps) {
  const {
    risk,
    analysis,
    mt5,
    openPositions,
    activeSymbol,
    symbolSettings,
    availableSymbols,
    demoTestReport,
  } = snapshot;

  const [confirmRealOpen, setConfirmRealOpen] = useState(false);
  const [testingDemo, setTestingDemo] = useState(false);

  const symMeta = availableSymbols.find((s) => s.symbol === activeSymbol);
  const symCfg = symbolSettings[activeSymbol];
  const digits = symMeta?.digits ?? 2;

  const buyCount = openPositions.filter((p) => p.symbol === activeSymbol && p.type === 'BUY').length;
  const sellCount = openPositions.filter((p) => p.symbol === activeSymbol && p.type === 'SELL').length;
  const monitoredSymbols = availableSymbols.filter((s) => symbolSettings[s.symbol]?.monitored);

  return (
    <div className="space-y-6">
      {/* Global Master AI & Active Symbol Telemetry */}
      <div className="rounded-2xl bg-[#101014] border border-[#22222B] p-5">
        <div className="flex flex-wrap items-center justify-between gap-4 pb-4 border-b border-[#1E1E26]">
          <div className="flex items-center gap-3">
            <div className="w-10 h-10 rounded-xl bg-[#D4AF37]/15 border border-[#D4AF37]/40 flex items-center justify-center">
              <Activity className="w-5 h-5 text-[#D4AF37]" />
            </div>
            <div>
              <div className="flex items-center gap-2 flex-wrap">
                <h2 className="font-['Outfit'] text-lg font-semibold text-[#F5F2EB]">
                  AI Hedging Scalping Engine
                </h2>
                <button
                  type="button"
                  onClick={onOpenSymbolPicker}
                  className="min-h-[32px] px-3 rounded-lg bg-[#17171F] border border-[#D4AF37]/40 text-xs font-mono font-bold text-[#D4AF37] flex items-center gap-1"
                >
                  {activeSymbol}
                  <ChevronDown className="w-3.5 h-3.5" />
                </button>
              </div>
              <p className="text-xs text-[#8E8E98]">
                Monitoring {monitoredSymbols.length} symbols simultaneously · Max {risk.maxPositions} open positions across entire account
              </p>
            </div>
          </div>

          <button
            type="button"
            disabled={busyAction !== null}
            onClick={() => onUpdateRisk({ autoTrading: !risk.autoTrading })}
            className={`min-h-[44px] px-5 py-2.5 rounded-xl font-semibold text-xs flex items-center gap-2 transition-colors ${
              risk.autoTrading
                ? 'bg-[#D4AF37] text-[#09090B]'
                : 'bg-[#17171F] border border-[#2C2C38] text-[#F5F2EB] hover:border-[#D4AF37]'
            }`}
          >
            <Power className="w-4 h-4" />
            {risk.autoTrading ? 'GLOBAL AUTO AI: ON' : 'GLOBAL AUTO AI: OFF'}
          </button>
        </div>

        <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-4 pt-4">
          <div>
            <p className="text-[11px] text-[#8E8E98]">{activeSymbol} M1 Signal</p>
            <p
              className={`font-mono text-sm font-bold mt-1 ${
                analysis.m1Signal.includes('BUY')
                  ? 'text-[#22C55E]'
                  : analysis.m1Signal.includes('SELL')
                    ? 'text-[#EF4444]'
                    : 'text-[#D4AF37]'
              }`}
            >
              {analysis.m1Signal}
            </p>
          </div>
          <div>
            <p className="text-[11px] text-[#8E8E98]">Market Direction</p>
            <p className="font-mono text-sm font-semibold text-[#F5F2EB] mt-1">
              {analysis.direction}
            </p>
          </div>
          <div>
            <p className="text-[11px] text-[#8E8E98]">M5 / M15 Trend</p>
            <p className="font-mono text-xs font-semibold text-[#D4D4D8] mt-1">
              {analysis.m5Trend} / {analysis.m15Trend}
            </p>
          </div>
          <div>
            <p className="text-[11px] text-[#8E8E98]">Candlestick Pattern</p>
            <p className="text-xs font-medium text-[#D4AF37] mt-1 truncate">
              {analysis.candlestickPattern}
            </p>
          </div>
          <div>
            <p className="text-[11px] text-[#8E8E98]">Spread Filter</p>
            <p
              className={`font-mono text-xs font-semibold mt-1 tabular-nums ${
                analysis.spreadPoints <= (symCfg?.maxSpreadPoints ?? 35)
                  ? 'text-[#22C55E]'
                  : 'text-[#EF4444]'
              }`}
            >
              {analysis.spreadPoints} / {symCfg?.maxSpreadPoints ?? 35} pts (
              {analysis.spreadPoints <= (symCfg?.maxSpreadPoints ?? 35) ? 'PASS' : 'BLOCKED'})
            </p>
          </div>
          <div>
            <p className="text-[11px] text-[#8E8E98]">Volatility ATR(14)</p>
            <p
              className={`font-mono text-xs font-semibold mt-1 tabular-nums ${
                analysis.atr14 >= (symCfg?.minAtrVolatility ?? 0.0001)
                  ? 'text-[#22C55E]'
                  : 'text-[#EF4444]'
              }`}
            >
              {analysis.atr14.toFixed(Math.min(digits + 1, 5))} (
              {analysis.atr14 >= (symCfg?.minAtrVolatility ?? 0.0001) ? 'PASS' : 'LOW'})
            </p>
          </div>
        </div>

        <div className="mt-4 pt-4 border-t border-[#1E1E26] flex flex-wrap items-center justify-between gap-3 text-xs text-[#A1A1AA]">
          <div>
            {activeSymbol} Hedge Exposure: <span className="font-mono text-[#22C55E]">{buyCount} BUY</span> ·{' '}
            <span className="font-mono text-[#EF4444]">{sellCount} SELL</span> · Global Account Open:{' '}
            <span className="font-mono text-[#F5F2EB]">
              {openPositions.length} / {risk.maxPositions}
            </span>
          </div>
          <div>
            EMA9 <span className="font-mono text-[#D4AF37] tabular-nums">{analysis.ema9.toFixed(digits)}</span> · EMA21{' '}
            <span className="font-mono text-[#38BDF8] tabular-nums">{analysis.ema21.toFixed(digits)}</span> · RSI{' '}
            <span className="font-mono text-[#F5F2EB] tabular-nums">{analysis.rsi14.toFixed(1)}</span>
          </div>
        </div>
      </div>

      {/* Main Split: Global Control Panel & Per-Symbol Settings */}
      <div className="grid grid-cols-1 lg:grid-cols-12 gap-6">
        {/* Left: Global Account Control Panel */}
        <div className="lg:col-span-5 rounded-2xl bg-[#101014] border border-[#22222B] p-5 space-y-5">
          <h3 className="font-['Outfit'] text-base font-semibold text-[#F5F2EB]">
            Global Account Control Panel
          </h3>

          {/* DEMO / REAL Selector */}
          <div>
            <label className="block text-xs text-[#8E8E98] mb-2">Account Execution Mode</label>
            <div className="grid grid-cols-2 gap-2 p-1 rounded-xl bg-[#16161C] border border-[#262630]">
              <button
                type="button"
                onClick={() => onSwitchAccountMode('DEMO', false)}
                className={`min-h-[42px] rounded-lg text-xs font-semibold transition-colors ${
                  mt5.accountMode === 'DEMO'
                    ? 'bg-[#D4AF37] text-[#09090B]'
                    : 'text-[#A1A1AA] hover:text-[#F5F2EB]'
                }`}
              >
                DEMO (Exness Test)
              </button>
              <button
                type="button"
                onClick={() => {
                  if (mt5.accountMode !== 'REAL') setConfirmRealOpen(true);
                }}
                className={`min-h-[42px] rounded-lg text-xs font-semibold transition-colors ${
                  mt5.accountMode === 'REAL'
                    ? 'bg-[#DC2626] text-white'
                    : 'text-[#A1A1AA] hover:text-[#F5F2EB]'
                }`}
              >
                REAL (MT5 Live)
              </button>
            </div>
          </div>

          {/* Global Max Open Positions across entire account (default 10) */}
          <div>
            <div className="flex items-center justify-between text-xs mb-1.5">
              <label htmlFor="max-pos-select" className="text-[#C8C8D0]">
                Max Open Positions (Account-Wide Cap 10)
              </label>
              <span className="font-mono font-semibold text-[#F5F2EB] tabular-nums">
                {risk.maxPositions}
              </span>
            </div>
            <input
              id="max-pos-select"
              type="range"
              min={1}
              max={10}
              step={1}
              value={risk.maxPositions}
              onChange={(e) => onUpdateRisk({ maxPositions: parseInt(e.target.value, 10) })}
              className="w-full accent-[#D4AF37]"
            />
          </div>

          <div className="grid grid-cols-2 gap-3">
            <div>
              <label className="block text-[11px] text-[#8E8E98] mb-1">Global Max Drawdown (%)</label>
              <input
                type="number"
                min={1}
                max={50}
                step={0.5}
                value={risk.maxDrawdownPercent}
                onChange={(e) => {
                  const v = parseFloat(e.target.value);
                  if (!Number.isNaN(v)) onUpdateRisk({ maxDrawdownPercent: v });
                }}
                className="w-full min-h-[42px] px-3 rounded-xl bg-[#16161C] border border-[#282832] font-mono text-xs text-[#F5F2EB] tabular-nums"
              />
            </div>
            <div>
              <label className="block text-[11px] text-[#8E8E98] mb-1">Global Daily Loss Limit ($)</label>
              <input
                type="number"
                min={25}
                max={100000}
                step={25}
                value={risk.dailyLossLimit}
                onChange={(e) => {
                  const v = parseFloat(e.target.value);
                  if (!Number.isNaN(v)) onUpdateRisk({ dailyLossLimit: v });
                }}
                className="w-full min-h-[42px] px-3 rounded-xl bg-[#16161C] border border-[#282832] font-mono text-xs text-[#F5F2EB] tabular-nums"
              />
            </div>
          </div>

          {/* Execution Buttons for Active Symbol + Global Stop */}
          <div className="grid grid-cols-2 gap-3 pt-1">
            <button
              type="button"
              disabled={busyAction !== null}
              onClick={() => onManualTrade('BUY')}
              className="min-h-[48px] rounded-xl bg-[#16A34A] hover:bg-[#22C55E] text-white font-semibold text-xs flex items-center justify-center gap-1.5"
            >
              <ArrowUpRight className="w-4 h-4" />
              BUY {activeSymbol}
            </button>
            <button
              type="button"
              disabled={busyAction !== null}
              onClick={() => onManualTrade('SELL')}
              className="min-h-[48px] rounded-xl bg-[#DC2626] hover:bg-[#EF4444] text-white font-semibold text-xs flex items-center justify-center gap-1.5"
            >
              <ArrowDownRight className="w-4 h-4" />
              SELL {activeSymbol}
            </button>
            <button
              type="button"
              disabled={busyAction !== null || openPositions.length === 0}
              onClick={onCloseAll}
              className="min-h-[46px] rounded-xl bg-[#1A1A22] hover:bg-[#252530] border border-[#2D2D3A] text-xs font-semibold text-[#F5F2EB] disabled:opacity-45"
            >
              CLOSE ALL ({openPositions.length})
            </button>
            {risk.emergencyStopTriggered ? (
              <button
                type="button"
                onClick={onResetEmergency}
                className="min-h-[46px] rounded-xl bg-[#D4AF37] text-[#09090B] text-xs font-semibold"
              >
                RESET EMERGENCY
              </button>
            ) : (
              <button
                type="button"
                disabled={busyAction !== null}
                onClick={onEmergencyStop}
                className="min-h-[46px] rounded-xl bg-[#7F1D1D]/45 hover:bg-[#991B1B]/65 border border-[#DC2626]/50 text-xs font-semibold text-[#FCA5A5] flex items-center justify-center gap-1.5"
              >
                <AlertOctagon className="w-4 h-4" />
                EMERGENCY STOP
              </button>
            )}
          </div>

          {/* Exness DEMO Symbol Verification */}
          <div className="pt-3 border-t border-[#1E1E26] space-y-2.5">
            <button
              type="button"
              disabled={testingDemo}
              onClick={async () => {
                setTestingDemo(true);
                try {
                  await onRunExnessDemoTests();
                } finally {
                  setTestingDemo(false);
                }
              }}
              className="w-full min-h-[44px] px-4 rounded-xl bg-[#17171F] border border-[#D4AF37]/50 text-xs font-semibold text-[#D4AF37] flex items-center justify-center gap-2 hover:bg-[#1D1D27]"
            >
              <FlaskConical className="w-4 h-4" />
              {testingDemo
                ? 'Testing All Broker Symbols...'
                : `Test All ${availableSymbols.length} Symbols on EXNESS DEMO`}
            </button>
            {demoTestReport && (
              <p className="text-[11px] text-[#22C55E] flex items-center gap-1.5">
                <CheckCircle2 className="w-3.5 h-3.5 shrink-0" />
                Verified {demoTestReport.passedCount} / {demoTestReport.totalTested} symbols on{' '}
                {demoTestReport.brokerName} ({new Date(demoTestReport.testedAt).toLocaleTimeString()})
              </p>
            )}
          </div>
        </div>

        {/* Right: Individual Per-Symbol Settings */}
        {symCfg && (
          <div className="lg:col-span-7 rounded-2xl bg-[#101014] border border-[#22222B] p-5 space-y-5">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <div>
                <h3 className="font-['Outfit'] text-base font-semibold text-[#F5F2EB]">
                  Individual Settings — {activeSymbol}
                </h3>
                <p className="text-xs text-[#8E8E98]">
                  {symMeta?.description} · {symMeta?.category} · Contract {symMeta?.contractSize}
                </p>
              </div>
              <span className="text-xs text-[#22C55E] flex items-center gap-1.5">
                <ShieldCheck className="w-4 h-4" />
                Anti-Martingale Fixed Lot
              </span>
            </div>

            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <label className="flex items-center justify-between gap-3 p-3.5 rounded-xl bg-[#15151B] border border-[#23232D] cursor-pointer">
                <div>
                  <span className="block text-xs font-semibold text-[#F5F2EB]">
                    Monitor {activeSymbol}
                  </span>
                  <span className="block text-[11px] text-[#8E8E98]">
                    Include in simultaneous watchlist
                  </span>
                </div>
                <input
                  type="checkbox"
                  checked={symCfg.monitored}
                  onChange={(e) =>
                    onUpdateSymbolSettings(activeSymbol, { monitored: e.target.checked })
                  }
                  className="w-5 h-5 accent-[#D4AF37]"
                />
              </label>

              <label className="flex items-center justify-between gap-3 p-3.5 rounded-xl bg-[#15151B] border border-[#23232D] cursor-pointer">
                <div>
                  <span className="block text-xs font-semibold text-[#F5F2EB]">
                    AI Auto-Trade {activeSymbol}
                  </span>
                  <span className="block text-[11px] text-[#8E8E98]">
                    Requires Global Auto AI ON
                  </span>
                </div>
                <input
                  type="checkbox"
                  checked={symCfg.autoTrading}
                  onChange={(e) =>
                    onUpdateSymbolSettings(activeSymbol, {
                      autoTrading: e.target.checked,
                      monitored: e.target.checked ? true : symCfg.monitored,
                    })
                  }
                  className="w-5 h-5 accent-[#D4AF37]"
                />
              </label>

              <label className="flex items-center justify-between gap-3 p-3.5 rounded-xl bg-[#15151B] border border-[#23232D] cursor-pointer">
                <div>
                  <span className="block text-xs font-semibold text-[#F5F2EB]">
                    Simultaneous Hedging
                  </span>
                  <span className="block text-[11px] text-[#8E8E98]">
                    Concurrent BUY & SELL on {activeSymbol}
                  </span>
                </div>
                <input
                  type="checkbox"
                  checked={symCfg.allowSimultaneousHedging}
                  onChange={(e) =>
                    onUpdateSymbolSettings(activeSymbol, {
                      allowSimultaneousHedging: e.target.checked,
                    })
                  }
                  className="w-5 h-5 accent-[#D4AF37]"
                />
              </label>

              <label className="flex items-center justify-between gap-3 p-3.5 rounded-xl bg-[#15151B] border border-[#23232D] cursor-pointer">
                <div>
                  <span className="block text-xs font-semibold text-[#F5F2EB]">
                    Volatility Dynamic ATR SL/TP
                  </span>
                  <span className="block text-[11px] text-[#8E8E98]">
                    Calibrated to {activeSymbol} ATR(14)
                  </span>
                </div>
                <input
                  type="checkbox"
                  checked={symCfg.useDynamicAtr}
                  onChange={(e) =>
                    onUpdateSymbolSettings(activeSymbol, { useDynamicAtr: e.target.checked })
                  }
                  className="w-5 h-5 accent-[#D4AF37]"
                />
              </label>

              <label className="flex items-center justify-between gap-3 p-3.5 rounded-xl bg-[#15151B] border border-[#23232D] cursor-pointer">
                <div>
                  <span className="block text-xs font-semibold text-[#F5F2EB]">
                    Automatic Break-Even
                  </span>
                  <span className="block text-[11px] text-[#8E8E98]">
                    Trigger at +{symCfg.breakEvenTriggerPoints} pts
                  </span>
                </div>
                <input
                  type="checkbox"
                  checked={symCfg.useBreakEven}
                  onChange={(e) =>
                    onUpdateSymbolSettings(activeSymbol, { useBreakEven: e.target.checked })
                  }
                  className="w-5 h-5 accent-[#D4AF37]"
                />
              </label>

              <label className="flex items-center justify-between gap-3 p-3.5 rounded-xl bg-[#15151B] border border-[#23232D] cursor-pointer">
                <div>
                  <span className="block text-xs font-semibold text-[#F5F2EB]">
                    Trailing Stop
                  </span>
                  <span className="block text-[11px] text-[#8E8E98]">
                    Trail distance {symCfg.trailingStopPoints} pts
                  </span>
                </div>
                <input
                  type="checkbox"
                  checked={symCfg.useTrailingStop}
                  onChange={(e) =>
                    onUpdateSymbolSettings(activeSymbol, { useTrailingStop: e.target.checked })
                  }
                  className="w-5 h-5 accent-[#D4AF37]"
                />
              </label>
            </div>

            <div className="grid grid-cols-2 sm:grid-cols-3 gap-4">
              <div>
                <label className="block text-[11px] text-[#8E8E98] mb-1">
                  {activeSymbol} Lot Size
                </label>
                <input
                  type="number"
                  min={0.01}
                  max={5.0}
                  step={0.01}
                  value={symCfg.lotSize}
                  onChange={(e) => {
                    const v = parseFloat(e.target.value);
                    if (!Number.isNaN(v)) onUpdateSymbolSettings(activeSymbol, { lotSize: v });
                  }}
                  className="w-full min-h-[42px] px-3 rounded-xl bg-[#16161C] border border-[#282832] font-mono text-xs text-[#D4AF37] tabular-nums"
                />
              </div>

              <div>
                <label className="block text-[11px] text-[#8E8E98] mb-1">Timeframe</label>
                <select
                  value={symCfg.timeframe}
                  onChange={(e) =>
                    onUpdateSymbolSettings(activeSymbol, {
                      timeframe: e.target.value as Timeframe,
                    })
                  }
                  className="w-full min-h-[42px] px-3 rounded-xl bg-[#16161C] border border-[#282832] font-mono text-xs text-[#F5F2EB]"
                >
                  {ALL_TIMEFRAMES.map((tf) => (
                    <option key={tf} value={tf}>
                      {tf}
                    </option>
                  ))}
                </select>
              </div>

              <div>
                <label className="block text-[11px] text-[#8E8E98] mb-1">Max Spread (pts)</label>
                <input
                  type="number"
                  min={3}
                  max={10000}
                  value={symCfg.maxSpreadPoints}
                  onChange={(e) => {
                    const v = parseInt(e.target.value, 10);
                    if (!Number.isNaN(v)) {
                      onUpdateSymbolSettings(activeSymbol, { maxSpreadPoints: v });
                    }
                  }}
                  className="w-full min-h-[42px] px-3 rounded-xl bg-[#16161C] border border-[#282832] font-mono text-xs text-[#F5F2EB] tabular-nums"
                />
              </div>

              {symCfg.useDynamicAtr ? (
                <>
                  <div>
                    <label className="block text-[11px] text-[#8E8E98] mb-1">ATR SL Multiplier</label>
                    <input
                      type="number"
                      min={0.5}
                      max={6}
                      step={0.1}
                      value={symCfg.atrSlMultiplier}
                      onChange={(e) => {
                        const v = parseFloat(e.target.value);
                        if (!Number.isNaN(v)) {
                          onUpdateSymbolSettings(activeSymbol, { atrSlMultiplier: v });
                        }
                      }}
                      className="w-full min-h-[42px] px-3 rounded-xl bg-[#16161C] border border-[#282832] font-mono text-xs text-[#F5F2EB] tabular-nums"
                    />
                  </div>
                  <div>
                    <label className="block text-[11px] text-[#8E8E98] mb-1">ATR TP Multiplier</label>
                    <input
                      type="number"
                      min={0.8}
                      max={10}
                      step={0.1}
                      value={symCfg.atrTpMultiplier}
                      onChange={(e) => {
                        const v = parseFloat(e.target.value);
                        if (!Number.isNaN(v)) {
                          onUpdateSymbolSettings(activeSymbol, { atrTpMultiplier: v });
                        }
                      }}
                      className="w-full min-h-[42px] px-3 rounded-xl bg-[#16161C] border border-[#282832] font-mono text-xs text-[#F5F2EB] tabular-nums"
                    />
                  </div>
                </>
              ) : (
                <>
                  <div>
                    <label className="block text-[11px] text-[#8E8E98] mb-1">Fixed SL (pts)</label>
                    <input
                      type="number"
                      min={20}
                      max={50000}
                      value={symCfg.fixedSlPoints}
                      onChange={(e) => {
                        const v = parseInt(e.target.value, 10);
                        if (!Number.isNaN(v)) {
                          onUpdateSymbolSettings(activeSymbol, { fixedSlPoints: v });
                        }
                      }}
                      className="w-full min-h-[42px] px-3 rounded-xl bg-[#16161C] border border-[#282832] font-mono text-xs text-[#F5F2EB] tabular-nums"
                    />
                  </div>
                  <div>
                    <label className="block text-[11px] text-[#8E8E98] mb-1">Fixed TP (pts)</label>
                    <input
                      type="number"
                      min={30}
                      max={100000}
                      value={symCfg.fixedTpPoints}
                      onChange={(e) => {
                        const v = parseInt(e.target.value, 10);
                        if (!Number.isNaN(v)) {
                          onUpdateSymbolSettings(activeSymbol, { fixedTpPoints: v });
                        }
                      }}
                      className="w-full min-h-[42px] px-3 rounded-xl bg-[#16161C] border border-[#282832] font-mono text-xs text-[#F5F2EB] tabular-nums"
                    />
                  </div>
                </>
              )}

              <div>
                <label className="block text-[11px] text-[#8E8E98] mb-1">Break-Even (pts)</label>
                <input
                  type="number"
                  min={15}
                  max={20000}
                  value={symCfg.breakEvenTriggerPoints}
                  onChange={(e) => {
                    const v = parseInt(e.target.value, 10);
                    if (!Number.isNaN(v)) {
                      onUpdateSymbolSettings(activeSymbol, { breakEvenTriggerPoints: v });
                    }
                  }}
                  className="w-full min-h-[42px] px-3 rounded-xl bg-[#16161C] border border-[#282832] font-mono text-xs text-[#F5F2EB] tabular-nums"
                />
              </div>
            </div>

            <div className="p-3 rounded-xl bg-[#15151B] border border-[#22222B] flex items-center gap-2.5 text-xs text-[#A1A1AA]">
              <ShieldAlert className="w-4 h-4 text-[#D4AF37] shrink-0" />
              <span>
                {activeSymbol} lot size remains strictly at {symCfg.lotSize.toFixed(2)} and never increases after losses.
              </span>
            </div>
          </div>
        )}
      </div>

      {/* Multi-Symbol Simultaneous Scanner Table */}
      <div className="rounded-2xl bg-[#101014] border border-[#22222B] overflow-hidden">
        <div className="px-5 py-3.5 border-b border-[#1E1E26] flex flex-wrap items-center justify-between gap-2">
          <h3 className="font-['Outfit'] text-sm font-semibold text-[#F5F2EB]">
            Simultaneous Multi-Symbol AI Watchlist
          </h3>
          <button
            type="button"
            onClick={onOpenSymbolPicker}
            className="text-xs font-medium text-[#D4AF37] hover:underline"
          >
            Add / Remove Symbols
          </button>
        </div>

        <div className="overflow-x-auto">
          <table className="w-full text-left border-collapse min-w-[640px]">
            <thead>
              <tr className="border-b border-[#1E1E26] text-[11px] text-[#8E8E98]">
                <th className="py-2.5 px-4 font-medium">Instrument</th>
                <th className="py-2.5 px-3 font-medium">Category</th>
                <th className="py-2.5 px-3 font-medium">Timeframe</th>
                <th className="py-2.5 px-3 font-medium text-right">Lot</th>
                <th className="py-2.5 px-3 font-medium">AI Auto-Trade</th>
                <th className="py-2.5 px-4 font-medium text-right">Action</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[#1A1A22] text-xs">
              {monitoredSymbols.map((sym) => {
                const cfg = symbolSettings[sym.symbol];
                return (
                  <tr key={sym.symbol} className="hover:bg-[#15151C]">
                    <td className="py-2.5 px-4 font-mono font-bold text-[#F5F2EB]">{sym.symbol}</td>
                    <td className="py-2.5 px-3 text-[#A1A1AA]">{sym.category}</td>
                    <td className="py-2.5 px-3 font-mono text-[#D4AF37]">{cfg?.timeframe ?? 'M1'}</td>
                    <td className="py-2.5 px-3 text-right font-mono tabular-nums text-[#F5F2EB]">
                      {(cfg?.lotSize ?? 0.01).toFixed(2)}
                    </td>
                    <td className="py-2.5 px-3">
                      <button
                        type="button"
                        onClick={() =>
                          onUpdateSymbolSettings(sym.symbol, { autoTrading: !cfg?.autoTrading })
                        }
                        className={`min-h-[30px] px-2.5 rounded-lg text-[11px] font-semibold ${
                          cfg?.autoTrading
                            ? 'bg-[#D4AF37] text-[#09090B]'
                            : 'bg-[#191920] text-[#8E8E98]'
                        }`}
                      >
                        {cfg?.autoTrading ? 'Enabled' : 'Paused'}
                      </button>
                    </td>
                    <td className="py-2.5 px-4 text-right">
                      <button
                        type="button"
                        onClick={() => onSelectSymbol(sym.symbol)}
                        className="text-xs font-medium text-[#D4AF37] hover:underline"
                      >
                        Configure
                      </button>
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      </div>

      <RealModeConfirmModal
        open={confirmRealOpen}
        onCancel={() => setConfirmRealOpen(false)}
        onConfirm={async () => {
          setConfirmRealOpen(false);
          await onSwitchAccountMode('REAL', true);
        }}
      />
    </div>
  );
}
