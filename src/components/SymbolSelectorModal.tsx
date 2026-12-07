import { useMemo, useState } from 'react';
import { Eye, EyeOff, RefreshCw, Search, X } from 'lucide-react';
import type { AssetCategory, BrokerSymbol, SymbolSettings } from '../types/trading.ts';
import { ASSET_CATEGORIES } from '../types/trading.ts';

interface SymbolSelectorModalProps {
  open: boolean;
  symbols: BrokerSymbol[];
  symbolSettings: Record<string, SymbolSettings>;
  activeSymbol: string;
  catalogSource: 'EXNESS_DEMO_CATALOG' | 'MT5_BROKER_LIVE';
  onClose: () => void;
  onSelectSymbol: (symbol: string) => void;
  onToggleMonitor: (symbol: string, monitored: boolean) => void;
  onRefreshSymbols: () => Promise<void>;
}

export function SymbolSelectorModal({
  open,
  symbols,
  symbolSettings,
  activeSymbol,
  catalogSource,
  onClose,
  onSelectSymbol,
  onToggleMonitor,
  onRefreshSymbols,
}: SymbolSelectorModalProps) {
  const [category, setCategory] = useState<'ALL' | AssetCategory>('ALL');
  const [search, setSearch] = useState('');
  const [refreshing, setRefreshing] = useState(false);

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    return symbols.filter((s) => {
      if (category !== 'ALL' && s.category !== category) return false;
      if (q) {
        const hay = `${s.symbol} ${s.description} ${s.category}`.toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    });
  }, [symbols, category, search]);

  if (!open) return null;

  return (
    <div
      className="fixed inset-0 z-50 bg-black/75 backdrop-blur-sm flex items-center justify-center p-4"
      role="dialog"
      aria-modal="true"
      aria-labelledby="symbol-picker-title"
    >
      <div className="w-full max-w-3xl max-h-[85vh] rounded-2xl bg-[#101014] border border-[#282834] flex flex-col overflow-hidden">
        <div className="px-5 py-4 border-b border-[#1E1E26] flex items-center justify-between gap-3">
          <div>
            <h3 id="symbol-picker-title" className="font-['Outfit'] text-base font-semibold text-[#F5F2EB]">
              MT5 Broker Instruments ({symbols.length} Available)
            </h3>
            <p className="text-xs text-[#8E8E98]">
              Source: {catalogSource === 'MT5_BROKER_LIVE' ? 'Connected MT5 Broker Catalog' : 'EXNESS DEMO Catalog'}
            </p>
          </div>
          <div className="flex items-center gap-2">
            <button
              type="button"
              disabled={refreshing}
              onClick={async () => {
                setRefreshing(true);
                try {
                  await onRefreshSymbols();
                } finally {
                  setRefreshing(false);
                }
              }}
              className="min-h-[36px] px-3 rounded-lg bg-[#17171F] border border-[#2C2C38] text-xs text-[#D4AF37] flex items-center gap-1.5"
            >
              <RefreshCw className={`w-3.5 h-3.5 ${refreshing ? 'animate-spin' : ''}`} />
              Sync MT5 Symbols
            </button>
            <button
              type="button"
              onClick={onClose}
              aria-label="Close instrument picker"
              className="p-2 text-[#A1A1AA] hover:text-[#F5F2EB]"
            >
              <X className="w-4 h-4" />
            </button>
          </div>
        </div>

        <div className="p-4 border-b border-[#1E1E26] space-y-3 bg-[#0D0D11]">
          <div className="relative">
            <Search className="w-4 h-4 text-[#71717A] absolute left-3.5 top-1/2 -translate-y-1/2" />
            <input
              type="text"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Search XAUUSD, BTCUSD, ETHUSD, EURUSD, US30, USOIL..."
              className="w-full min-h-[42px] pl-10 pr-4 rounded-xl bg-[#16161C] border border-[#282832] text-xs text-[#F5F2EB] placeholder:text-[#52525B] focus:outline-none focus:border-[#D4AF37]"
            />
          </div>

          <div className="flex items-center gap-1.5 overflow-x-auto pb-1">
            <button
              type="button"
              onClick={() => setCategory('ALL')}
              className={`min-h-[34px] px-3 rounded-lg text-xs font-semibold whitespace-nowrap ${
                category === 'ALL'
                  ? 'bg-[#D4AF37] text-[#09090B]'
                  : 'bg-[#16161C] text-[#A1A1AA] hover:text-[#F5F2EB]'
              }`}
            >
              All ({symbols.length})
            </button>
            {ASSET_CATEGORIES.map((cat) => {
              const count = symbols.filter((s) => s.category === cat.id).length;
              return (
                <button
                  key={cat.id}
                  type="button"
                  onClick={() => setCategory(cat.id)}
                  className={`min-h-[34px] px-3 rounded-lg text-xs font-semibold whitespace-nowrap ${
                    category === cat.id
                      ? 'bg-[#D4AF37] text-[#09090B]'
                      : 'bg-[#16161C] text-[#A1A1AA] hover:text-[#F5F2EB]'
                  }`}
                >
                  {cat.label} ({count})
                </button>
              );
            })}
          </div>
        </div>

        <div className="flex-1 overflow-y-auto divide-y divide-[#1A1A22]">
          {filtered.length === 0 ? (
            <div className="p-8 text-center text-xs text-[#8E8E98]">
              No matching broker symbols found.
            </div>
          ) : (
            filtered.map((sym) => {
              const cfg = symbolSettings[sym.symbol];
              const isSelected = sym.symbol === activeSymbol;
              const isMonitored = Boolean(cfg?.monitored);

              return (
                <div
                  key={sym.symbol}
                  className="px-4 py-3 flex items-center justify-between gap-3 hover:bg-[#15151B]"
                >
                  <button
                    type="button"
                    onClick={() => {
                      onSelectSymbol(sym.symbol);
                      onClose();
                    }}
                    className="flex-1 text-left min-w-0"
                  >
                    <div className="flex items-center gap-2">
                      <span className="font-mono text-sm font-bold text-[#F5F2EB]">
                        {sym.symbol}
                      </span>
                      <span className="text-[11px] text-[#D4AF37]">{sym.category}</span>
                      {isSelected && (
                        <span className="text-[11px] font-semibold text-[#22C55E]">Active</span>
                      )}
                    </div>
                    <p className="text-xs text-[#8E8E98] truncate">
                      {sym.description} · {sym.digits} digits · Contract {sym.contractSize}
                    </p>
                  </button>

                  <div className="flex items-center gap-2 shrink-0">
                    <button
                      type="button"
                      onClick={() => onToggleMonitor(sym.symbol, !isMonitored)}
                      className={`min-h-[36px] px-3 rounded-lg text-xs font-medium border flex items-center gap-1.5 ${
                        isMonitored
                          ? 'bg-[#D4AF37]/15 border-[#D4AF37]/50 text-[#D4AF37]'
                          : 'bg-[#16161C] border-[#282832] text-[#8E8E98]'
                      }`}
                    >
                      {isMonitored ? <Eye className="w-3.5 h-3.5" /> : <EyeOff className="w-3.5 h-3.5" />}
                      {isMonitored ? 'Monitored' : 'Monitor'}
                    </button>
                    <button
                      type="button"
                      onClick={() => {
                        onSelectSymbol(sym.symbol);
                        onClose();
                      }}
                      className="min-h-[36px] px-3.5 rounded-lg bg-[#D4AF37] text-[#09090B] text-xs font-semibold"
                    >
                      Trade
                    </button>
                  </div>
                </div>
              );
            })
          )}
        </div>
      </div>
    </div>
  );
}
