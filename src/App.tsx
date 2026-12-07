import { useCallback, useEffect, useRef, useState } from 'react';
import {
  Activity,
  CandlestickChart as ChartIcon,
  History as HistoryIcon,
  LayoutDashboard,
  Search,
  Settings as SettingsIcon,
} from 'lucide-react';
import { motion } from 'motion/react';
import { api } from './api/client.ts';
import { AITradingView } from './components/AITradingView.tsx';
import { AuthView } from './components/AuthView.tsx';
import { BrandMark } from './components/BrandMark.tsx';
import { ChartsView } from './components/ChartsView.tsx';
import { DashboardView } from './components/DashboardView.tsx';
import { HistoryView } from './components/HistoryView.tsx';
import { SettingsView } from './components/SettingsView.tsx';
import { SymbolSelectorModal } from './components/SymbolSelectorModal.tsx';
import type {
  AccountMode,
  DashboardSnapshot,
  RiskSettings,
  SymbolSettings,
  Timeframe,
  TradeSide,
  UserProfile,
} from './types/trading.ts';

type NavTab = 'DASHBOARD' | 'AI_TRADING' | 'CHARTS' | 'HISTORY' | 'SETTINGS';

const NAV_ITEMS: Array<{ id: NavTab; label: string; icon: typeof LayoutDashboard }> = [
  { id: 'DASHBOARD', label: 'Dashboard', icon: LayoutDashboard },
  { id: 'AI_TRADING', label: 'AI Trading', icon: Activity },
  { id: 'CHARTS', label: 'Charts', icon: ChartIcon },
  { id: 'HISTORY', label: 'History', icon: HistoryIcon },
  { id: 'SETTINGS', label: 'Settings', icon: SettingsIcon },
];

export default function App() {
  const [token, setToken] = useState<string | null>(null);
  const [snapshot, setSnapshot] = useState<DashboardSnapshot | null>(null);
  const [activeTab, setActiveTab] = useState<NavTab>('DASHBOARD');
  const [selectedTimeframe, setSelectedTimeframe] = useState<Timeframe>('M1');
  const [selectedSymbol, setSelectedSymbol] = useState<string>('XAUUSD');
  const [symbolPickerOpen, setSymbolPickerOpen] = useState(false);
  const [busyAction, setBusyAction] = useState<string | null>(null);
  const [toast, setToast] = useState<{ kind: 'ok' | 'err'; text: string } | null>(null);
  const [historyRefreshTick, setHistoryRefreshTick] = useState(0);
  const wsRef = useRef<WebSocket | null>(null);
  const timeframeRef = useRef<Timeframe>('M1');
  const symbolRef = useRef<string>('XAUUSD');

  useEffect(() => {
    timeframeRef.current = selectedTimeframe;
  }, [selectedTimeframe]);

  useEffect(() => {
    symbolRef.current = selectedSymbol;
  }, [selectedSymbol]);

  const showToast = useCallback((kind: 'ok' | 'err', text: string) => {
    setToast({ kind, text });
  }, []);

  useEffect(() => {
    if (!toast) return;
    const timer = setTimeout(() => setToast(null), 4000);
    return () => clearTimeout(timer);
  }, [toast]);

  useEffect(() => {
    if (!token) return;

    let closedByUser = false;
    let reconnectTimer: ReturnType<typeof setTimeout> | null = null;

    const connect = () => {
      const protocol = window.location.protocol === 'https:' ? 'wss:' : 'ws:';
      const wsUrl = `${protocol}//${window.location.host}/ws?token=${encodeURIComponent(token)}&timeframe=${encodeURIComponent(timeframeRef.current)}&symbol=${encodeURIComponent(symbolRef.current)}`;
      const ws = new WebSocket(wsUrl);
      wsRef.current = ws;

      ws.onmessage = (event) => {
        try {
          const msg = JSON.parse(event.data as string) as {
            type?: string;
            data?: DashboardSnapshot;
          };
          if (msg.type === 'snapshot' && msg.data) {
            setSnapshot(msg.data);
          }
        } catch {
          // Ignore malformed message
        }
      };

      ws.onclose = () => {
        if (!closedByUser) {
          reconnectTimer = setTimeout(connect, 2500);
        }
      };
    };

    connect();

    return () => {
      closedByUser = true;
      if (reconnectTimer) clearTimeout(reconnectTimer);
      if (wsRef.current) {
        wsRef.current.close();
        wsRef.current = null;
      }
    };
  }, [token]);

  const handleTimeframeChange = async (tf: Timeframe) => {
    setSelectedTimeframe(tf);
    if (wsRef.current && wsRef.current.readyState === WebSocket.OPEN) {
      wsRef.current.send(JSON.stringify({ type: 'SET_TIMEFRAME', timeframe: tf }));
    }
    try {
      const snap = await api.getDashboard(tf, selectedSymbol);
      setSnapshot(snap);
    } catch {
      // Handled by WS stream
    }
  };

  const handleSelectSymbol = async (sym: string) => {
    setSelectedSymbol(sym);
    if (wsRef.current && wsRef.current.readyState === WebSocket.OPEN) {
      wsRef.current.send(JSON.stringify({ type: 'SET_SYMBOL', symbol: sym }));
    }
    try {
      const res = await api.setActiveSymbol(sym);
      setSnapshot(res.snapshot);
      setSelectedTimeframe(res.snapshot.timeframe);
    } catch (err) {
      showToast('err', err instanceof Error ? err.message : 'Failed to switch symbol');
    }
  };

  const handleUpdateRisk = async (patch: Partial<RiskSettings>) => {
    setBusyAction('risk');
    try {
      const res = await api.updateRisk(patch);
      setSnapshot(res.snapshot);
      if (patch.timeframe) setSelectedTimeframe(patch.timeframe);
    } catch (err) {
      showToast('err', err instanceof Error ? err.message : 'Failed to update settings');
    } finally {
      setBusyAction(null);
    }
  };

  const handleUpdateSymbolSettings = async (symbol: string, patch: Partial<SymbolSettings>) => {
    setBusyAction('symRisk');
    try {
      const res = await api.updateSymbolSettings(symbol, patch);
      setSnapshot(res.snapshot);
      if (patch.timeframe && symbol === selectedSymbol) {
        setSelectedTimeframe(patch.timeframe);
      }
    } catch (err) {
      showToast('err', err instanceof Error ? err.message : 'Failed to update symbol settings');
    } finally {
      setBusyAction(null);
    }
  };

  const handleRefreshSymbols = async () => {
    try {
      const res = await api.refreshMt5Symbols();
      setSnapshot(res.snapshot);
      showToast('ok', res.message);
    } catch (err) {
      showToast('err', err instanceof Error ? err.message : 'Failed to sync MT5 symbols');
    }
  };

  const handleRunExnessDemoTests = async () => {
    try {
      const res = await api.testAllDemoSymbols();
      setSnapshot(res.snapshot);
      showToast(
        'ok',
        `EXNESS DEMO tested ${res.report.totalTested} symbols (${res.report.passedCount} passed).`
      );
    } catch (err) {
      showToast('err', err instanceof Error ? err.message : 'Demo verification failed');
    }
  };

  const handleManualTrade = async (side: TradeSide) => {
    if (!snapshot) return;
    setBusyAction(side);
    const activeSym = snapshot.activeSymbol;
    const lotSize = snapshot.symbolSettings[activeSym]?.lotSize ?? snapshot.risk.lotSize;
    try {
      const res = await api.placeManualTrade({
        side,
        lotSize,
        symbol: activeSym,
      });
      setSnapshot(res.snapshot);
      setHistoryRefreshTick((n) => n + 1);
      showToast('ok', res.message ?? `${side} ${lotSize.toFixed(2)} ${activeSym} executed.`);
    } catch (err) {
      showToast('err', err instanceof Error ? err.message : 'Trade execution failed');
    } finally {
      setBusyAction(null);
    }
  };

  const handleCloseTrade = async (tradeId: string) => {
    setBusyAction('close');
    try {
      const res = await api.closeTrade(tradeId);
      setSnapshot(res.snapshot);
      setHistoryRefreshTick((n) => n + 1);
      showToast('ok', 'Position closed.');
    } catch (err) {
      showToast('err', err instanceof Error ? err.message : 'Failed to close position');
    } finally {
      setBusyAction(null);
    }
  };

  const handleCloseAll = async () => {
    setBusyAction('closeAll');
    try {
      const res = await api.closeAllTrades();
      setSnapshot(res.snapshot);
      setHistoryRefreshTick((n) => n + 1);
      showToast('ok', 'All open positions closed.');
    } catch (err) {
      showToast('err', err instanceof Error ? err.message : 'Failed to close all positions');
    } finally {
      setBusyAction(null);
    }
  };

  const handleEmergencyStop = async () => {
    setBusyAction('emergency');
    try {
      const res = await api.emergencyStop();
      setSnapshot(res.snapshot);
      setHistoryRefreshTick((n) => n + 1);
      showToast('err', 'Global Emergency Stop activated across entire account.');
    } catch (err) {
      showToast('err', err instanceof Error ? err.message : 'Emergency Stop failed');
    } finally {
      setBusyAction(null);
    }
  };

  const handleResetEmergency = async () => {
    setBusyAction('reset');
    try {
      const res = await api.resetEmergencyStop();
      setSnapshot(res.snapshot);
      showToast('ok', 'Emergency guard cleared. Trading controls unlocked.');
    } catch (err) {
      showToast('err', err instanceof Error ? err.message : 'Failed to reset emergency guard');
    } finally {
      setBusyAction(null);
    }
  };

  const handleSwitchAccountMode = async (mode: AccountMode, confirmed: boolean) => {
    if (!snapshot) return;
    setBusyAction('mode');
    try {
      const res = await api.updateMt5Config({
        brokerName: snapshot.mt5.brokerName,
        server: snapshot.mt5.server,
        login: snapshot.mt5.login,
        accountMode: mode,
        confirmRealTrading: confirmed,
      });
      setSnapshot(res.snapshot);
      showToast('ok', `Account mode switched to ${mode}.`);
    } catch (err) {
      showToast('err', err instanceof Error ? err.message : 'Failed to switch account mode');
    } finally {
      setBusyAction(null);
    }
  };

  const handleLogout = async () => {
    try {
      await api.logout();
    } catch {
      // Clear local session regardless
    }
    api.setToken(null);
    setToken(null);
    setSnapshot(null);
    setActiveTab('DASHBOARD');
  };

  if (!token || !snapshot) {
    return (
      <AuthView
        onAuthenticated={(newToken, _user, initialSnapshot) => {
          setToken(newToken);
          setSnapshot(initialSnapshot);
          setSelectedTimeframe(initialSnapshot.timeframe);
          setSelectedSymbol(initialSnapshot.activeSymbol);
        }}
      />
    );
  }

  const activeTitle = NAV_ITEMS.find((i) => i.id === activeTab)?.label ?? 'Dashboard';
  const digits = snapshot.analysis.digits ?? 2;

  return (
    <div className="min-h-screen bg-[#09090B] text-[#F5F2EB] flex flex-col lg:flex-row">
      {/* Desktop Left Sidebar */}
      <aside className="hidden lg:flex lg:flex-col lg:w-64 lg:shrink-0 border-r border-[#1D1D25] bg-[#0C0C10]">
        <div className="p-5 border-b border-[#1D1D25] flex items-center gap-3">
          <BrandMark size={38} />
          <div className="min-w-0">
            <div className="font-['Outfit'] text-base font-bold tracking-tight text-[#F5F2EB] truncate">
              AI SCALPING BOT
            </div>
            <div className="text-[11px] text-[#D4AF37] truncate">Dafee Bana – Dafee Cufa</div>
          </div>
        </div>

        <nav className="flex-1 p-3 space-y-1">
          {NAV_ITEMS.map((item) => {
            const Icon = item.icon;
            const active = activeTab === item.id;
            return (
              <button
                key={item.id}
                type="button"
                onClick={() => setActiveTab(item.id)}
                className={`w-full min-h-[44px] px-3.5 py-2.5 rounded-xl flex items-center gap-3 text-sm font-medium transition-colors whitespace-nowrap ${
                  active
                    ? 'bg-[#D4AF37] text-[#09090B] font-semibold'
                    : 'text-[#A1A1AA] hover:text-[#F5F2EB] hover:bg-[#16161D]'
                }`}
              >
                <Icon className="w-4 h-4 shrink-0" />
                <span>{item.label}</span>
              </button>
            );
          })}
        </nav>

        <div className="p-4 border-t border-[#1D1D25] text-xs space-y-1">
          <div className="font-semibold text-[#F5F2EB] truncate">{snapshot.user.fullName}</div>
          <div className="text-[#71717A] truncate">{snapshot.user.email}</div>
        </div>
      </aside>

      {/* Main Content Area */}
      <div className="flex-1 flex flex-col min-w-0 pb-20 lg:pb-6">
        <header className="sticky top-0 z-30 h-14 px-4 lg:px-6 bg-[#09090B]/90 backdrop-blur-md border-b border-[#1D1D25] flex items-center justify-between gap-4">
          <div className="flex items-center gap-2.5 min-w-0">
            <div className="lg:hidden">
              <BrandMark size={30} />
            </div>
            <h1 className="font-['Outfit'] text-base font-semibold text-[#F5F2EB] truncate">
              {activeTitle}
            </h1>
          </div>

          <div className="flex items-center gap-3 shrink-0 font-mono text-xs tabular-nums">
            <button
              type="button"
              onClick={() => setSymbolPickerOpen(true)}
              className="min-h-[34px] px-2.5 rounded-lg bg-[#16161C] border border-[#2A2A34] text-[#D4AF37] font-semibold flex items-center gap-1.5 hover:border-[#D4AF37]"
            >
              <Search className="w-3 h-3" />
              <span>
                {snapshot.activeSymbol} {snapshot.analysis.bid.toFixed(digits)}
              </span>
            </button>
            <span
              className={`hidden sm:inline font-semibold ${
                snapshot.mt5.accountMode === 'REAL' ? 'text-[#EF4444]' : 'text-[#22C55E]'
              }`}
            >
              {snapshot.mt5.accountMode}
            </span>
          </div>
        </header>

        {toast && (
          <div className="px-4 lg:px-6 pt-3">
            <div
              className={`rounded-xl px-4 py-2.5 text-xs border ${
                toast.kind === 'ok'
                  ? 'bg-[#16A34A]/15 border-[#16A34A]/40 text-[#86EFAC]'
                  : 'bg-[#DC2626]/15 border-[#DC2626]/40 text-[#FCA5A5]'
              }`}
            >
              {toast.text}
            </div>
          </div>
        )}

        <main className="flex-1 p-4 lg:p-6 max-w-7xl w-full mx-auto">
          <motion.div
            key={activeTab}
            initial={{ opacity: 0, y: 6 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.16, ease: [0.16, 1, 0.3, 1] }}
          >
            {activeTab === 'DASHBOARD' && (
              <DashboardView
                snapshot={snapshot}
                busyAction={busyAction}
                onToggleAutoTrading={(next) => handleUpdateRisk({ autoTrading: next })}
                onManualTrade={handleManualTrade}
                onCloseTrade={handleCloseTrade}
                onCloseAll={handleCloseAll}
                onEmergencyStop={handleEmergencyStop}
                onResetEmergency={handleResetEmergency}
                onLotChange={(lotSize) => handleUpdateSymbolSettings(snapshot.activeSymbol, { lotSize })}
                onTimeframeChange={handleTimeframeChange}
                onSelectSymbol={handleSelectSymbol}
                onOpenSymbolPicker={() => setSymbolPickerOpen(true)}
                onNavigateCharts={() => setActiveTab('CHARTS')}
              />
            )}

            {activeTab === 'AI_TRADING' && (
              <AITradingView
                snapshot={snapshot}
                busyAction={busyAction}
                onUpdateRisk={handleUpdateRisk}
                onUpdateSymbolSettings={handleUpdateSymbolSettings}
                onManualTrade={handleManualTrade}
                onCloseAll={handleCloseAll}
                onEmergencyStop={handleEmergencyStop}
                onResetEmergency={handleResetEmergency}
                onSwitchAccountMode={handleSwitchAccountMode}
                onOpenSymbolPicker={() => setSymbolPickerOpen(true)}
                onSelectSymbol={handleSelectSymbol}
                onRunExnessDemoTests={handleRunExnessDemoTests}
              />
            )}

            {activeTab === 'CHARTS' && (
              <ChartsView
                snapshot={snapshot}
                busyAction={busyAction}
                onTimeframeChange={handleTimeframeChange}
                onManualTrade={handleManualTrade}
                onCloseAll={handleCloseAll}
                onOpenSymbolPicker={() => setSymbolPickerOpen(true)}
                onSelectSymbol={handleSelectSymbol}
              />
            )}

            {activeTab === 'HISTORY' && (
              <HistoryView
                refreshSignal={historyRefreshTick}
                availableSymbols={snapshot.availableSymbols}
              />
            )}

            {activeTab === 'SETTINGS' && (
              <SettingsView
                snapshot={snapshot}
                onSnapshotUpdated={(next) => setSnapshot(next)}
                onUserUpdated={(updatedUser: UserProfile) =>
                  setSnapshot((prev) => (prev ? { ...prev, user: updatedUser } : prev))
                }
                onLogout={handleLogout}
                onRefreshSymbols={handleRefreshSymbols}
                onRunExnessDemoTests={handleRunExnessDemoTests}
              />
            )}
          </motion.div>
        </main>
      </div>

      {/* Mobile Fixed Bottom Navigation */}
      <nav
        aria-label="Primary mobile navigation"
        className="lg:hidden fixed bottom-0 left-0 right-0 z-40 h-14 bg-[#0D0D11]/95 backdrop-blur-md border-t border-[#22222B] grid grid-cols-5 items-center"
      >
        {NAV_ITEMS.map((item) => {
          const Icon = item.icon;
          const active = activeTab === item.id;
          return (
            <button
              key={item.id}
              type="button"
              onClick={() => setActiveTab(item.id)}
              className={`h-full flex flex-col items-center justify-center gap-0.5 transition-colors ${
                active ? 'text-[#D4AF37]' : 'text-[#8E8E98]'
              }`}
            >
              <Icon className="w-4 h-4" />
              <span className="text-[10px] font-medium tracking-tight truncate max-w-[68px]">
                {item.label}
              </span>
            </button>
          );
        })}
      </nav>

      <SymbolSelectorModal
        open={symbolPickerOpen}
        symbols={snapshot.availableSymbols}
        symbolSettings={snapshot.symbolSettings}
        activeSymbol={snapshot.activeSymbol}
        catalogSource={snapshot.mt5.symbolCatalogSource}
        onClose={() => setSymbolPickerOpen(false)}
        onSelectSymbol={handleSelectSymbol}
        onToggleMonitor={(sym, monitored) =>
          handleUpdateSymbolSettings(sym, { monitored, autoTrading: monitored })
        }
        onRefreshSymbols={handleRefreshSymbols}
      />
    </div>
  );
}
