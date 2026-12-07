export type Timeframe = 'M1' | 'M5' | 'M15' | 'M30' | 'H1' | 'H4' | 'D1' | 'W1' | 'MN1';

export const ALL_TIMEFRAMES: Timeframe[] = ['M1', 'M5', 'M15', 'M30', 'H1', 'H4', 'D1', 'W1', 'MN1'];

export type AssetCategory =
  | 'FOREX'
  | 'METALS'
  | 'CRYPTO'
  | 'COMMODITIES'
  | 'INDICES'
  | 'OTHER';

export const ASSET_CATEGORIES: Array<{ id: AssetCategory; label: string }> = [
  { id: 'FOREX', label: 'Forex' },
  { id: 'METALS', label: 'Metals' },
  { id: 'CRYPTO', label: 'Crypto' },
  { id: 'COMMODITIES', label: 'Commodities' },
  { id: 'INDICES', label: 'Indices' },
  { id: 'OTHER', label: 'Other' },
];

export type TradeSide = 'BUY' | 'SELL';
export type TradeStatus = 'OPEN' | 'CLOSED';
export type AccountMode = 'DEMO' | 'REAL';
export type DataSource = 'SIMULATED_DEMO' | 'MT5_LIVE_BROKER';

export interface BrokerSymbol {
  symbol: string;
  description: string;
  category: AssetCategory;
  digits: number;
  point: number;
  contractSize: number;
  minLot: number;
  maxLot: number;
  lotStep: number;
  basePrice: number;
  spreadDefaultPoints: number;
  source: 'EXNESS_DEMO_CATALOG' | 'MT5_BROKER_LIVE';
  available: boolean;
}

export interface SymbolSettings {
  symbol: string;
  monitored: boolean;
  autoTrading: boolean;
  allowSimultaneousHedging: boolean;
  lotSize: number; // 0.01 - 5.00
  useDynamicAtr: boolean;
  atrSlMultiplier: number;
  atrTpMultiplier: number;
  fixedSlPoints: number;
  fixedTpPoints: number;
  useBreakEven: boolean;
  breakEvenTriggerPoints: number;
  useTrailingStop: boolean;
  trailingStopPoints: number;
  maxSpreadPoints: number;
  minAtrVolatility: number;
  timeframe: Timeframe;
}

export interface Candle {
  time: number; // Unix timestamp in seconds
  open: number;
  high: number;
  low: number;
  close: number;
  volume: number;
  ema9?: number;
  ema21?: number;
  ema50?: number;
  rsi?: number;
  atr?: number;
  signal?: TradeSide | null;
  pattern?: string | null;
}

export interface TradeRecord {
  id: string;
  ticket: string;
  userId: string;
  symbol: string;
  category: AssetCategory;
  type: TradeSide;
  status: TradeStatus;
  accountMode: AccountMode;
  source: 'SIMULATED_ENGINE' | 'MT5_EA_LIVE';
  lotSize: number;
  entryPrice: number;
  currentPrice: number;
  exitPrice: number | null;
  stopLoss: number;
  takeProfit: number;
  breakEvenApplied: boolean;
  trailingStopActive: boolean;
  profitLoss: number;
  openTime: number;
  closeTime: number | null;
  reason: string;
  timeframe: Timeframe;
}

export interface RiskSettings {
  autoTrading: boolean; // Global master AI auto-trading switch
  allowSimultaneousHedging: boolean;
  lotSize: number; // Global default lot (0.01 - 5.00)
  maxPositions: number; // Global account-wide cap (default 10, max 10)
  useDynamicAtr: boolean;
  atrPeriod: number;
  atrSlMultiplier: number;
  atrTpMultiplier: number;
  fixedSlPoints: number;
  fixedTpPoints: number;
  useBreakEven: boolean;
  breakEvenTriggerPoints: number;
  useTrailingStop: boolean;
  trailingStopPoints: number;
  maxDrawdownPercent: number;
  dailyLossLimit: number;
  maxSpreadPoints: number;
  minAtrVolatility: number;
  timeframe: Timeframe;
  emergencyStopTriggered: boolean;
  autoPausedReason: string | null;
  neverIncreaseLotAfterLoss: true;
}

export interface MT5ConnectionInfo {
  brokerName: string;
  server: string;
  login: string;
  accountMode: AccountMode;
  status: 'DISCONNECTED' | 'SIMULATED_DEMO' | 'EA_CONNECTED';
  eaToken: string;
  lastHeartbeat: number | null;
  terminalInfo: string | null;
  hasSavedPassword: boolean;
  symbolCatalogSource: 'EXNESS_DEMO_CATALOG' | 'MT5_BROKER_LIVE';
  symbolsLastSyncedAt: number | null;
  totalAvailableSymbols: number;
}

export interface SignalEvent {
  id: string;
  time: number;
  symbol: string;
  side: TradeSide;
  price: number;
  timeframe: Timeframe;
  pattern: string;
  reason: string;
  confidence: number;
}

export interface MarketAnalysis {
  symbol: string;
  category: AssetCategory;
  digits: number;
  bid: number;
  ask: number;
  spreadPoints: number;
  direction: 'BULLISH' | 'BEARISH' | 'CONSOLIDATING';
  m1Signal: 'STRONG BUY' | 'BUY' | 'NEUTRAL' | 'SELL' | 'STRONG SELL';
  m5Trend: 'BULLISH' | 'BEARISH' | 'NEUTRAL';
  m15Trend: 'BULLISH' | 'BEARISH' | 'NEUTRAL';
  candlestickPattern: string;
  rsi14: number;
  atr14: number;
  ema9: number;
  ema21: number;
  ema50: number;
  volatilityOk: boolean;
  spreadOk: boolean;
  hedgingActive: boolean;
  lastUpdated: number;
  signalHistory: SignalEvent[];
}

export interface SymbolPerformanceStats {
  symbol: string;
  category: AssetCategory;
  totalTrades: number;
  winningTrades: number;
  losingTrades: number;
  winRate: number;
  totalProfit: number;
  totalLoss: number;
  netProfit: number;
  openPositionsCount: number;
}

export interface SymbolTestResult {
  symbol: string;
  category: AssetCategory;
  bid: number;
  ask: number;
  spreadPoints: number;
  atr14: number;
  digits: number;
  status: 'PASS' | 'WARN' | 'FAIL';
  message: string;
}

export interface DemoTestReport {
  testedAt: number;
  brokerName: string;
  totalTested: number;
  passedCount: number;
  results: SymbolTestResult[];
}

export interface AccountStats {
  balance: number;
  equity: number;
  dailyProfit: number;
  dailyLoss: number;
  totalProfit: number;
  totalLoss: number;
  netProfit: number;
  totalTrades: number;
  winningTrades: number;
  losingTrades: number;
  winRate: number;
  openPositionsCount: number;
  drawdownPercent: number;
  dataSource: DataSource;
}

export interface UserProfile {
  id: string;
  fullName: string;
  email: string;
  createdAt: number;
}

export interface DashboardSnapshot {
  user: UserProfile;
  stats: AccountStats;
  mt5: MT5ConnectionInfo;
  risk: RiskSettings;
  activeSymbol: string;
  analysis: MarketAnalysis;
  monitoredAnalyses: Record<string, MarketAnalysis>;
  availableSymbols: BrokerSymbol[];
  symbolSettings: Record<string, SymbolSettings>;
  symbolStats: SymbolPerformanceStats[];
  demoTestReport: DemoTestReport | null;
  openPositions: TradeRecord[];
  recentHistory: TradeRecord[];
  timeframe: Timeframe;
  candles: Candle[];
  eaPendingCommands: number;
}
