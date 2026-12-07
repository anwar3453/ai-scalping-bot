import { useEffect, useState } from 'react';
import { ArrowUpDown, Download, Search } from 'lucide-react';
import { api } from '../api/client.ts';
import type { BrokerSymbol, SymbolPerformanceStats, TradeRecord } from '../types/trading.ts';

interface HistoryViewProps {
  refreshSignal: number;
  availableSymbols: BrokerSymbol[];
}

export function HistoryView({ refreshSignal, availableSymbols }: HistoryViewProps) {
  const [symbolFilter, setSymbolFilter] = useState<string>('ALL');
  const [filter, setFilter] = useState<'ALL' | 'BUY' | 'SELL' | 'OPEN' | 'CLOSED'>('ALL');
  const [period, setPeriod] = useState<'ALL' | 'DAILY' | 'WEEKLY' | 'MONTHLY'>('ALL');
  const [search, setSearch] = useState('');
  const [sortBy, setSortBy] = useState<'openTime' | 'profitLoss' | 'lotSize' | 'entryPrice'>('openTime');
  const [sortDir, setSortDir] = useState<'asc' | 'desc'>('desc');
  const [trades, setTrades] = useState<TradeRecord[]>([]);
  const [symbolStats, setSymbolStats] = useState<SymbolPerformanceStats[]>([]);
  const [summary, setSummary] = useState({
    totalCount: 0,
    closedCount: 0,
    totalProfit: 0,
    totalLoss: 0,
    winRate: 0,
  });
  const [loading, setLoading] = useState(true);
  const [exporting, setExporting] = useState(false);

  useEffect(() => {
    let active = true;
    setLoading(true);
    api
      .getHistory({ symbol: symbolFilter, filter, period, search, sortBy, sortDir })
      .then((res) => {
        if (!active) return;
        setTrades(res.trades);
        setSymbolStats(res.symbolStats);
        setSummary(res.summary);
      })
      .catch(() => {
        // Keep existing state on transient error
      })
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => {
      active = false;
    };
  }, [symbolFilter, filter, period, search, sortBy, sortDir, refreshSignal]);

  const handleExportCsv = async () => {
    setExporting(true);
    try {
      await api.downloadHistoryCsv(symbolFilter);
    } finally {
      setExporting(false);
    }
  };

  const digitsForSymbol = (symName: string) =>
    availableSymbols.find((s) => s.symbol === symName)?.digits ?? 2;

  return (
    <div className="space-y-5">
      {/* Summary Strip */}
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-3">
        <div className="rounded-xl bg-[#101014] border border-[#22222B] p-4">
          <p className="text-xs text-[#8E8E98]">
            {symbolFilter === 'ALL' ? 'Filtered Trades' : `${symbolFilter} Trades`}
          </p>
          <p className="font-mono text-lg font-semibold text-[#F5F2EB] mt-1 tabular-nums">
            {summary.totalCount}
          </p>
        </div>
        <div className="rounded-xl bg-[#101014] border border-[#22222B] p-4">
          <p className="text-xs text-[#8E8E98]">Total Profit</p>
          <p className="font-mono text-lg font-semibold text-[#22C55E] mt-1 tabular-nums">
            +${summary.totalProfit.toFixed(2)}
          </p>
        </div>
        <div className="rounded-xl bg-[#101014] border border-[#22222B] p-4">
          <p className="text-xs text-[#8E8E98]">Total Loss</p>
          <p className="font-mono text-lg font-semibold text-[#EF4444] mt-1 tabular-nums">
            -${summary.totalLoss.toFixed(2)}
          </p>
        </div>
        <div className="rounded-xl bg-[#101014] border border-[#22222B] p-4">
          <p className="text-xs text-[#8E8E98]">Win Rate</p>
          <p className="font-mono text-lg font-semibold text-[#D4AF37] mt-1 tabular-nums">
            {summary.winRate.toFixed(1)}%
          </p>
        </div>
      </div>

      {/* Per-Symbol Performance Breakdown */}
      {symbolStats.length > 0 && (
        <div className="rounded-2xl bg-[#101014] border border-[#22222B] overflow-hidden">
          <div className="px-4 py-3 border-b border-[#1E1E26] flex items-center justify-between">
            <h3 className="font-['Outfit'] text-sm font-semibold text-[#F5F2EB]">
              Performance Statistics by Symbol
            </h3>
            {symbolFilter !== 'ALL' && (
              <button
                type="button"
                onClick={() => setSymbolFilter('ALL')}
                className="text-xs text-[#D4AF37] hover:underline"
              >
                Show All Symbols
              </button>
            )}
          </div>
          <div className="overflow-x-auto">
            <table className="w-full text-left border-collapse min-w-[680px]">
              <thead>
                <tr className="border-b border-[#1E1E26] text-[11px] text-[#8E8E98]">
                  <th className="py-2.5 px-4 font-medium">Symbol</th>
                  <th className="py-2.5 px-3 font-medium">Category</th>
                  <th className="py-2.5 px-3 font-medium text-right">Closed</th>
                  <th className="py-2.5 px-3 font-medium text-right">Wins / Losses</th>
                  <th className="py-2.5 px-3 font-medium text-right">Win Rate</th>
                  <th className="py-2.5 px-3 font-medium text-right">Open</th>
                  <th className="py-2.5 px-4 font-medium text-right">Net Profit</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#1A1A22] text-xs">
                {symbolStats.map((st) => (
                  <tr
                    key={st.symbol}
                    onClick={() => setSymbolFilter(st.symbol)}
                    className={`cursor-pointer hover:bg-[#15151C] transition-colors ${
                      symbolFilter === st.symbol ? 'bg-[#17171F]' : ''
                    }`}
                  >
                    <td className="py-2.5 px-4 font-mono font-bold text-[#D4AF37]">{st.symbol}</td>
                    <td className="py-2.5 px-3 text-[#A1A1AA]">{st.category}</td>
                    <td className="py-2.5 px-3 text-right font-mono tabular-nums text-[#F5F2EB]">
                      {st.totalTrades}
                    </td>
                    <td className="py-2.5 px-3 text-right font-mono tabular-nums">
                      <span className="text-[#22C55E]">{st.winningTrades}</span>
                      <span className="text-[#71717A] mx-1">/</span>
                      <span className="text-[#EF4444]">{st.losingTrades}</span>
                    </td>
                    <td className="py-2.5 px-3 text-right font-mono tabular-nums text-[#D4AF37]">
                      {st.winRate.toFixed(1)}%
                    </td>
                    <td className="py-2.5 px-3 text-right font-mono tabular-nums text-[#F5F2EB]">
                      {st.openPositionsCount}
                    </td>
                    <td
                      className={`py-2.5 px-4 text-right font-mono font-semibold tabular-nums ${
                        st.netProfit >= 0 ? 'text-[#22C55E]' : 'text-[#EF4444]'
                      }`}
                    >
                      {st.netProfit >= 0 ? '+' : ''}${st.netProfit.toFixed(2)}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* Filters, Symbol Selector, Search & Export */}
      <div className="rounded-2xl bg-[#101014] border border-[#22222B] p-4 space-y-3">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div className="flex items-center gap-1 p-1 rounded-xl bg-[#16161C] border border-[#262630] overflow-x-auto">
            {(['ALL', 'BUY', 'SELL', 'OPEN', 'CLOSED'] as const).map((tab) => (
              <button
                key={tab}
                type="button"
                onClick={() => setFilter(tab)}
                className={`min-h-[36px] px-3 py-1.5 rounded-lg text-xs font-semibold transition-colors whitespace-nowrap ${
                  filter === tab
                    ? 'bg-[#D4AF37] text-[#09090B]'
                    : 'text-[#A1A1AA] hover:text-[#F5F2EB]'
                }`}
              >
                {tab}
              </button>
            ))}
          </div>

          <div className="flex items-center gap-1 p-1 rounded-xl bg-[#16161C] border border-[#262630]">
            {(['ALL', 'DAILY', 'WEEKLY', 'MONTHLY'] as const).map((p) => (
              <button
                key={p}
                type="button"
                onClick={() => setPeriod(p)}
                className={`min-h-[36px] px-3 py-1.5 rounded-lg text-xs font-medium transition-colors whitespace-nowrap ${
                  period === p
                    ? 'bg-[#262632] text-[#D4AF37]'
                    : 'text-[#8E8E98] hover:text-[#F5F2EB]'
                }`}
              >
                {p === 'ALL' ? 'All Time' : p.charAt(0) + p.slice(1).toLowerCase()}
              </button>
            ))}
          </div>
        </div>

        <div className="flex flex-wrap items-center gap-3">
          <select
            aria-label="Filter by symbol"
            value={symbolFilter}
            onChange={(e) => setSymbolFilter(e.target.value)}
            className="min-h-[42px] px-3 rounded-xl bg-[#16161C] border border-[#282832] font-mono text-xs text-[#D4AF37]"
          >
            <option value="ALL">All Symbols</option>
            {availableSymbols.map((s) => (
              <option key={s.symbol} value={s.symbol}>
                {s.symbol} ({s.category})
              </option>
            ))}
          </select>

          <div className="relative flex-1 min-w-[200px]">
            <Search className="w-4 h-4 text-[#71717A] absolute left-3.5 top-1/2 -translate-y-1/2" />
            <input
              type="text"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Search symbol, ticket, timeframe, or reason..."
              className="w-full min-h-[42px] pl-10 pr-4 rounded-xl bg-[#16161C] border border-[#282832] text-xs text-[#F5F2EB] placeholder:text-[#52525B] focus:outline-none focus:border-[#D4AF37]"
            />
          </div>

          <div className="flex items-center gap-2">
            <select
              aria-label="Sort history by"
              value={sortBy}
              onChange={(e) => setSortBy(e.target.value as typeof sortBy)}
              className="min-h-[42px] px-3 rounded-xl bg-[#16161C] border border-[#282832] text-xs text-[#F5F2EB]"
            >
              <option value="openTime">Sort: Date</option>
              <option value="profitLoss">Sort: Profit / Loss</option>
              <option value="lotSize">Sort: Lot Size</option>
              <option value="entryPrice">Sort: Entry Price</option>
            </select>

            <button
              type="button"
              onClick={() => setSortDir((d) => (d === 'desc' ? 'asc' : 'desc'))}
              aria-label="Toggle sort direction"
              className="min-h-[42px] px-3 rounded-xl bg-[#16161C] border border-[#282832] text-xs text-[#C8C8D0] flex items-center gap-1.5"
            >
              <ArrowUpDown className="w-3.5 h-3.5" />
              {sortDir.toUpperCase()}
            </button>

            <button
              type="button"
              disabled={exporting}
              onClick={handleExportCsv}
              className="min-h-[42px] px-4 rounded-xl bg-[#D4AF37] hover:bg-[#E2BE4A] text-[#09090B] text-xs font-semibold flex items-center gap-1.5 whitespace-nowrap"
            >
              <Download className="w-4 h-4" />
              {exporting ? 'Exporting...' : 'Export CSV'}
            </button>
          </div>
        </div>
      </div>

      {/* History Table */}
      <div className="rounded-2xl bg-[#101014] border border-[#22222B] overflow-hidden">
        {loading ? (
          <div className="p-8 text-center text-xs text-[#8E8E98]">Loading trade history...</div>
        ) : trades.length === 0 ? (
          <div className="p-8 text-center text-xs text-[#8E8E98]">
            No trades match your current filter. Execute a trade on any symbol or enable AI Auto Trading.
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left border-collapse min-w-[880px]">
              <thead>
                <tr className="border-b border-[#1E1E26] text-[11px] text-[#8E8E98]">
                  <th className="py-3 px-4 font-medium">Symbol / Ticket</th>
                  <th className="py-3 px-3 font-medium">Type</th>
                  <th className="py-3 px-3 font-medium">Status</th>
                  <th className="py-3 px-3 font-medium text-right">Lot</th>
                  <th className="py-3 px-3 font-medium text-right">Entry</th>
                  <th className="py-3 px-3 font-medium text-right">Exit</th>
                  <th className="py-3 px-3 font-medium text-right">SL / TP</th>
                  <th className="py-3 px-3 font-medium">Open / Close Time</th>
                  <th className="py-3 px-4 font-medium text-right">Profit / Loss</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#1A1A22] text-xs">
                {trades.map((t) => {
                  const d = digitsForSymbol(t.symbol);
                  return (
                    <tr key={t.id} className="hover:bg-[#15151C] transition-colors">
                      <td className="py-3 px-4">
                        <div className="flex items-center gap-2">
                          <span className="font-mono font-bold text-[#D4AF37]">{t.symbol}</span>
                          <span className="font-mono text-[#A1A1AA] tabular-nums">#{t.ticket}</span>
                        </div>
                        <div className="text-[11px] text-[#71717A] truncate max-w-[220px]">
                          {t.timeframe} · {t.reason}
                        </div>
                      </td>
                      <td className="py-3 px-3">
                        <span
                          className={`font-mono font-bold ${
                            t.type === 'BUY' ? 'text-[#22C55E]' : 'text-[#EF4444]'
                          }`}
                        >
                          {t.type}
                        </span>
                      </td>
                      <td className="py-3 px-3 text-[#C8C8D0]">
                        {t.status} · {t.accountMode}
                      </td>
                      <td className="py-3 px-3 text-right font-mono tabular-nums text-[#F5F2EB]">
                        {t.lotSize.toFixed(2)}
                      </td>
                      <td className="py-3 px-3 text-right font-mono tabular-nums text-[#F5F2EB]">
                        {t.entryPrice.toFixed(d)}
                      </td>
                      <td className="py-3 px-3 text-right font-mono tabular-nums text-[#C8C8D0]">
                        {t.exitPrice !== null ? t.exitPrice.toFixed(d) : t.currentPrice.toFixed(d)}
                      </td>
                      <td className="py-3 px-3 text-right font-mono tabular-nums text-[#8E8E98]">
                        {t.stopLoss.toFixed(d)} / {t.takeProfit.toFixed(d)}
                      </td>
                      <td className="py-3 px-3 font-mono text-[11px] text-[#8E8E98] tabular-nums">
                        <div>{new Date(t.openTime).toLocaleString()}</div>
                        {t.closeTime && <div>{new Date(t.closeTime).toLocaleString()}</div>}
                      </td>
                      <td
                        className={`py-3 px-4 text-right font-mono font-semibold tabular-nums ${
                          t.profitLoss >= 0 ? 'text-[#22C55E]' : 'text-[#EF4444]'
                        }`}
                      >
                        {t.profitLoss >= 0 ? '+' : ''}
                        ${t.profitLoss.toFixed(2)}
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}
      </div>
    </div>
  );
}
