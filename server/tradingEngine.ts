import crypto from 'node:crypto';
import type {
  AccountStats,
  BrokerSymbol,
  Candle,
  DashboardSnapshot,
  DemoTestReport,
  MarketAnalysis,
  SignalEvent,
  SymbolPerformanceStats,
  SymbolSettings,
  SymbolTestResult,
  Timeframe,
  TradeRecord,
  TradeSide,
} from '../src/types/trading.ts';
import { ALL_TIMEFRAMES } from '../src/types/trading.ts';
import {
  EXNESS_DEMO_DEFAULT_CATALOG,
  categorizeMt5Symbol,
  createDefaultSymbolSettings,
} from './symbolCatalog.ts';
import { db, type StoredUserRecord } from './storage.ts';

const TIMEFRAME_SECONDS: Record<Timeframe, number> = {
  M1: 60,
  M5: 300,
  M15: 900,
  M30: 1800,
  H1: 3600,
  H4: 14400,
  D1: 86400,
  W1: 604800,
  MN1: 2592000,
};

function roundDigits(n: number, digits: number): number {
  const factor = Math.pow(10, digits);
  return Math.round(n * factor) / factor;
}

function round2(n: number): number {
  return Math.round(n * 100) / 100;
}

function computeEMA(values: number[], period: number, digits: number): number[] {
  const result: number[] = [];
  if (values.length === 0) return result;
  const k = 2 / (period + 1);
  let ema = values[0];
  for (let i = 0; i < values.length; i++) {
    ema = i === 0 ? values[0] : values[i] * k + ema * (1 - k);
    result.push(roundDigits(ema, digits));
  }
  return result;
}

function computeRSI(closes: number[], period = 14): number[] {
  const result: number[] = new Array(closes.length).fill(50);
  if (closes.length <= period) return result;

  let gains = 0;
  let losses = 0;
  for (let i = 1; i <= period; i++) {
    const diff = closes[i] - closes[i - 1];
    if (diff >= 0) gains += diff;
    else losses -= diff;
  }
  let avgGain = gains / period;
  let avgLoss = losses / period;
  result[period] = avgLoss === 0 ? 100 : round2(100 - 100 / (1 + avgGain / avgLoss));

  for (let i = period + 1; i < closes.length; i++) {
    const diff = closes[i] - closes[i - 1];
    const gain = diff > 0 ? diff : 0;
    const loss = diff < 0 ? -diff : 0;
    avgGain = (avgGain * (period - 1) + gain) / period;
    avgLoss = (avgLoss * (period - 1) + loss) / period;
    result[i] = avgLoss === 0 ? 100 : round2(100 - 100 / (1 + avgGain / avgLoss));
  }
  return result;
}

function computeATR(candles: Candle[], period = 14, digits = 2, minFloor = 0.0001): number[] {
  const result: number[] = new Array(candles.length).fill(minFloor);
  if (candles.length < 2) return result;

  const trs: number[] = [candles[0].high - candles[0].low];
  for (let i = 1; i < candles.length; i++) {
    const c = candles[i];
    const prevClose = candles[i - 1].close;
    const tr = Math.max(
      c.high - c.low,
      Math.abs(c.high - prevClose),
      Math.abs(c.low - prevClose)
    );
    trs.push(tr);
  }

  let atr = trs[0];
  for (let i = 0; i < candles.length; i++) {
    if (i < period) {
      atr = trs.slice(0, i + 1).reduce((a, b) => a + b, 0) / (i + 1);
    } else {
      atr = (atr * (period - 1) + trs[i]) / period;
    }
    result[i] = roundDigits(Math.max(minFloor, atr), Math.min(digits + 1, 6));
  }
  return result;
}

function detectCandlestickPattern(curr: Candle, prev?: Candle): { pattern: string; bias: 'BULL' | 'BEAR' | 'NONE' } {
  const body = Math.abs(curr.close - curr.open);
  const range = Math.max(1e-8, curr.high - curr.low);
  const upperWick = curr.high - Math.max(curr.open, curr.close);
  const lowerWick = Math.min(curr.open, curr.close) - curr.low;
  const isBull = curr.close >= curr.open;

  if (prev) {
    const prevBull = prev.close >= prev.open;
    if (isBull && !prevBull && curr.close > prev.open && curr.open <= prev.close && body > Math.abs(prev.close - prev.open) * 1.05) {
      return { pattern: 'Bullish Engulfing', bias: 'BULL' };
    }
    if (!isBull && prevBull && curr.close < prev.open && curr.open >= prev.close && body > Math.abs(prev.close - prev.open) * 1.05) {
      return { pattern: 'Bearish Engulfing', bias: 'BEAR' };
    }
  }

  if (lowerWick > body * 2.1 && upperWick < body * 0.6) {
    return { pattern: 'Bullish Pin Bar / Hammer', bias: 'BULL' };
  }
  if (upperWick > body * 2.1 && lowerWick < body * 0.6) {
    return { pattern: 'Bearish Shooting Star', bias: 'BEAR' };
  }
  if (body / range > 0.72) {
    return {
      pattern: isBull ? 'Bullish Momentum Marubozu' : 'Bearish Momentum Marubozu',
      bias: isBull ? 'BULL' : 'BEAR',
    };
  }
  if (body / range < 0.16) {
    return { pattern: 'Indecision Doji', bias: 'NONE' };
  }
  return {
    pattern: isBull ? 'Bullish Continuation' : 'Bearish Continuation',
    bias: isBull ? 'BULL' : 'BEAR',
  };
}

interface SymbolFeedState {
  meta: BrokerSymbol;
  currentBid: number;
  spreadPoints: number;
  phase: number;
  candlesByTf: Record<Timeframe, Candle[]>;
}

export class TradingEngine {
  private feeds: Map<string, SymbolFeedState> = new Map();
  private signalHistory: SignalEvent[] = [];
  private lastEntryByUserSymbolSide: Map<string, { price: number; time: number }> = new Map();
  private tickListeners: Set<() => void> = new Set();

  constructor() {
    for (const sym of EXNESS_DEMO_DEFAULT_CATALOG) {
      this.ensureFeed(sym);
    }
  }

  public onTick(listener: () => void): () => void {
    this.tickListeners.add(listener);
    return () => this.tickListeners.delete(listener);
  }

  public ensureFeed(sym: BrokerSymbol): SymbolFeedState {
    const existing = this.feeds.get(sym.symbol);
    if (existing) {
      // Update metadata if live broker sent fresher specs
      existing.meta = sym;
      return existing;
    }

    const nowSec = Math.floor(Date.now() / 1000);
    const candlesByTf = {} as Record<Timeframe, Candle[]>;
    const baseStepVol = Math.max(sym.point * 12, sym.basePrice * 0.00032);
    let lastClose = sym.basePrice;

    for (const tf of ALL_TIMEFRAMES) {
      const step = TIMEFRAME_SECONDS[tf];
      const count = 120;
      const arr: Candle[] = [];
      let price = sym.basePrice * 0.996;
      const tfScale = Math.min(8, Math.sqrt(step / 60));
      const startBucket = Math.floor(nowSec / step) * step - (count - 1) * step;

      for (let i = 0; i < count; i++) {
        const t = startBucket + i * step;
        const wave = Math.sin(i * 0.25 + sym.symbol.length) * 0.7 + Math.cos(i * 0.1) * 0.5;
        const noise = (Math.sin(i * 1.9 + step) * 0.45 + Math.cos(i * 2.1) * 0.35) * baseStepVol * tfScale;
        const open = roundDigits(price, sym.digits);
        const close = roundDigits(Math.max(sym.point * 10, open + wave * baseStepVol * 0.4 * tfScale + noise), sym.digits);
        const wickUp = Math.max(sym.point * 3, Math.abs(Math.sin(i * 3.1) * baseStepVol * 0.65 * tfScale));
        const wickDown = Math.max(sym.point * 3, Math.abs(Math.cos(i * 2.7) * baseStepVol * 0.65 * tfScale));
        arr.push({
          time: t,
          open,
          high: roundDigits(Math.max(open, close) + wickUp, sym.digits),
          low: roundDigits(Math.min(open, close) - wickDown, sym.digits),
          close,
          volume: Math.floor(60 + Math.abs(Math.sin(i * 1.4)) * 210),
        });
        price = close;
      }
      candlesByTf[tf] = this.enrichIndicators(arr, sym);
      if (tf === 'M1') lastClose = candlesByTf[tf][candlesByTf[tf].length - 1].close;
    }

    const state: SymbolFeedState = {
      meta: sym,
      currentBid: lastClose,
      spreadPoints: sym.spreadDefaultPoints,
      phase: sym.symbol.split('').reduce((acc, ch) => acc + ch.charCodeAt(0), 0) * 0.17,
      candlesByTf,
    };
    this.feeds.set(sym.symbol, state);
    return state;
  }

  public updateFeedQuoteFromBroker(sym: BrokerSymbol, bid: number, ask: number): void {
    const feed = this.ensureFeed(sym);
    if (bid > 0) {
      feed.currentBid = roundDigits(bid, sym.digits);
      if (ask > bid) {
        feed.spreadPoints = Math.max(1, Math.round((ask - bid) / sym.point));
      }
    }
  }

  private enrichIndicators(candles: Candle[], sym: BrokerSymbol): Candle[] {
    const closes = candles.map((c) => c.close);
    const ema9 = computeEMA(closes, 9, sym.digits);
    const ema21 = computeEMA(closes, 21, sym.digits);
    const ema50 = computeEMA(closes, 50, sym.digits);
    const rsi = computeRSI(closes, 14);
    const minAtrFloor = Math.max(sym.point * 5, sym.basePrice * 0.0001);
    const atr = computeATR(candles, 14, sym.digits, minAtrFloor);

    return candles.map((c, idx) => {
      const prev = idx > 0 ? candles[idx - 1] : undefined;
      const { pattern, bias } = detectCandlestickPattern(c, prev);
      let signal: TradeSide | null = null;
      if (idx >= 21) {
        const bullCross = ema9[idx] > ema21[idx] && ema9[idx - 1] <= ema21[idx - 1];
        const bearCross = ema9[idx] < ema21[idx] && ema9[idx - 1] >= ema21[idx - 1];
        if ((bullCross || (bias === 'BULL' && ema9[idx] > ema21[idx] && rsi[idx] < 68)) && rsi[idx] > 42) {
          signal = 'BUY';
        } else if ((bearCross || (bias === 'BEAR' && ema9[idx] < ema21[idx] && rsi[idx] > 32)) && rsi[idx] < 58) {
          signal = 'SELL';
        }
      }
      return {
        ...c,
        ema9: ema9[idx],
        ema21: ema21[idx],
        ema50: ema50[idx],
        rsi: rsi[idx],
        atr: atr[idx],
        pattern,
        signal,
      };
    });
  }

  public getSymbolMeta(user: StoredUserRecord, symbolName: string): BrokerSymbol {
    const found = user.availableSymbols.find((s) => s.symbol === symbolName);
    if (found) return found;
    return user.availableSymbols[0] ?? EXNESS_DEMO_DEFAULT_CATALOG[8];
  }

  public getCandles(user: StoredUserRecord, symbolName: string, tf: Timeframe): Candle[] {
    const sym = this.getSymbolMeta(user, symbolName);
    const feed = this.ensureFeed(sym);
    return feed.candlesByTf[tf] ?? feed.candlesByTf.M1;
  }

  public getBidAsk(sym: BrokerSymbol): { bid: number; ask: number; spreadPoints: number } {
    const feed = this.ensureFeed(sym);
    const spreadPrice = feed.spreadPoints * sym.point;
    return {
      bid: roundDigits(feed.currentBid, sym.digits),
      ask: roundDigits(feed.currentBid + spreadPrice, sym.digits),
      spreadPoints: feed.spreadPoints,
    };
  }

  public computeProfitLossUsd(
    sym: BrokerSymbol,
    side: TradeSide,
    entryPrice: number,
    exitOrCurrent: number,
    lotSize: number
  ): number {
    const priceDiff = side === 'BUY' ? exitOrCurrent - entryPrice : entryPrice - exitOrCurrent;
    let raw = priceDiff * lotSize * sym.contractSize;

    // Quote currency USD conversion for non-USD-quoted Forex pairs
    if (sym.category === 'FOREX' && !sym.symbol.endsWith('USD')) {
      if (sym.symbol.endsWith('JPY')) {
        const jpyFeed = this.feeds.get('USDJPY');
        const usdJpy = jpyFeed ? jpyFeed.currentBid : 150.25;
        raw = raw / Math.max(50, usdJpy);
      } else if (sym.symbol.endsWith('CAD')) {
        raw = raw / Math.max(0.5, exitOrCurrent);
      } else if (sym.symbol.endsWith('CHF')) {
        raw = raw / Math.max(0.4, exitOrCurrent);
      }
    }
    return round2(raw);
  }

  public getMarketAnalysis(user: StoredUserRecord, symbolName: string): MarketAnalysis {
    const sym = this.getSymbolMeta(user, symbolName);
    const feed = this.ensureFeed(sym);
    const m1 = feed.candlesByTf.M1;
    const m5 = feed.candlesByTf.M5;
    const m15 = feed.candlesByTf.M15;

    const c1 = m1[m1.length - 1];
    const c1Prev = m1[m1.length - 2];
    const c5 = m5[m5.length - 1];
    const c15 = m15[m15.length - 1];

    const eps = sym.point * 8;
    const m5Trend: 'BULLISH' | 'BEARISH' | 'NEUTRAL' =
      (c5.ema9 ?? c5.close) > (c5.ema21 ?? c5.close) + eps
        ? 'BULLISH'
        : (c5.ema9 ?? c5.close) < (c5.ema21 ?? c5.close) - eps
          ? 'BEARISH'
          : 'NEUTRAL';

    const m15Trend: 'BULLISH' | 'BEARISH' | 'NEUTRAL' =
      (c15.ema9 ?? c15.close) > (c15.ema21 ?? c15.close) + eps
        ? 'BULLISH'
        : (c15.ema9 ?? c15.close) < (c15.ema21 ?? c15.close) - eps
          ? 'BEARISH'
          : 'NEUTRAL';

    const ema9 = c1.ema9 ?? c1.close;
    const ema21 = c1.ema21 ?? c1.close;
    const ema50 = c1.ema50 ?? c1.close;
    const rsi14 = c1.rsi ?? 50;
    const atr14 = c1.atr ?? sym.point * 25;

    const { pattern, bias } = detectCandlestickPattern(c1, c1Prev);

    let score = 0;
    if (ema9 > ema21) score += 1;
    else score -= 1;
    if (ema21 > ema50) score += 1;
    else score -= 1;
    if (m5Trend === 'BULLISH') score += 1;
    if (m5Trend === 'BEARISH') score -= 1;
    if (m15Trend === 'BULLISH') score += 1;
    if (m15Trend === 'BEARISH') score -= 1;
    if (bias === 'BULL') score += 1;
    if (bias === 'BEAR') score -= 1;
    if (rsi14 > 54 && rsi14 < 74) score += 1;
    if (rsi14 < 46 && rsi14 > 26) score -= 1;

    let m1Signal: MarketAnalysis['m1Signal'] = 'NEUTRAL';
    if (score >= 4) m1Signal = 'STRONG BUY';
    else if (score >= 2) m1Signal = 'BUY';
    else if (score <= -4) m1Signal = 'STRONG SELL';
    else if (score <= -2) m1Signal = 'SELL';

    const direction: MarketAnalysis['direction'] =
      score >= 2 ? 'BULLISH' : score <= -2 ? 'BEARISH' : 'CONSOLIDATING';

    const { bid, ask, spreadPoints } = this.getBidAsk(sym);
    const symCfg = user.symbolSettings[sym.symbol] ?? createDefaultSymbolSettings(sym, false);

    return {
      symbol: sym.symbol,
      category: sym.category,
      digits: sym.digits,
      bid,
      ask,
      spreadPoints,
      direction,
      m1Signal,
      m5Trend,
      m15Trend,
      candlestickPattern: pattern,
      rsi14,
      atr14,
      ema9,
      ema21,
      ema50,
      volatilityOk: atr14 >= symCfg.minAtrVolatility,
      spreadOk: spreadPoints <= symCfg.maxSpreadPoints,
      hedgingActive: symCfg.allowSimultaneousHedging,
      lastUpdated: Date.now(),
      signalHistory: this.signalHistory.filter((s) => s.symbol === sym.symbol).slice(0, 12),
    };
  }

  public stepMarketTick(): void {
    const nowSec = Math.floor(Date.now() / 1000);
    const activeSet = new Set<string>(['XAUUSD', 'BTCUSD', 'ETHUSD', 'EURUSD']);

    for (const u of db.getAllUsers()) {
      activeSet.add(u.activeSymbol);
      for (const [symName, cfg] of Object.entries(u.symbolSettings)) {
        if (cfg.monitored) activeSet.add(symName);
      }
      for (const t of u.trades) {
        if (t.status === 'OPEN') activeSet.add(t.symbol);
      }
    }

    for (const symName of activeSet) {
      const feed = this.feeds.get(symName);
      if (!feed) continue;

      const sym = feed.meta;
      feed.phase += 0.19;
      const stepVol = Math.max(sym.point * 12, sym.basePrice * 0.0003);
      const regimeWave = Math.sin(feed.phase * 0.35) * 0.48 + Math.cos(feed.phase * 0.13) * 0.32;
      const microImpulse = ((Math.random() - 0.495) * 1.45 + regimeWave * 0.35) * stepVol;
      feed.currentBid = roundDigits(
        Math.max(sym.basePrice * 0.5, feed.currentBid + microImpulse),
        sym.digits
      );
      feed.spreadPoints = Math.max(
        1,
        Math.round(sym.spreadDefaultPoints * (0.85 + Math.abs(Math.sin(feed.phase)) * 0.45))
      );

      for (const tf of ALL_TIMEFRAMES) {
        const step = TIMEFRAME_SECONDS[tf];
        const bucket = Math.floor(nowSec / step) * step;
        const list = feed.candlesByTf[tf];
        const last = list[list.length - 1];

        if (last && last.time === bucket) {
          last.close = feed.currentBid;
          last.high = roundDigits(Math.max(last.high, feed.currentBid), sym.digits);
          last.low = roundDigits(Math.min(last.low, feed.currentBid), sym.digits);
          last.volume += Math.floor(2 + Math.random() * 6);
        } else {
          const open = last ? last.close : feed.currentBid;
          list.push({
            time: bucket,
            open,
            high: roundDigits(Math.max(open, feed.currentBid), sym.digits),
            low: roundDigits(Math.min(open, feed.currentBid), sym.digits),
            close: feed.currentBid,
            volume: 10,
          });
          if (list.length > 140) list.shift();
        }
        feed.candlesByTf[tf] = this.enrichIndicators(list, sym);
      }
    }

    let dbModified = false;
    for (const user of db.getAllUsers()) {
      const changed = this.processUserRiskAndAutoTrading(user);
      if (changed) dbModified = true;
    }
    if (dbModified) db.save();

    for (const listener of this.tickListeners) {
      listener();
    }
  }

  private processUserRiskAndAutoTrading(user: StoredUserRecord): boolean {
    if (user.mt5.accountMode === 'REAL' && user.mt5.status !== 'EA_CONNECTED') {
      return false;
    }
    if (user.mt5.status === 'EA_CONNECTED') {
      return false;
    }

    let modified = false;
    const openTrades = user.trades.filter((t) => t.status === 'OPEN' && t.accountMode === 'DEMO');

    for (const trade of openTrades) {
      const sym = this.getSymbolMeta(user, trade.symbol);
      const { bid, ask } = this.getBidAsk(sym);
      const marketPrice = trade.type === 'BUY' ? bid : ask;
      trade.currentPrice = marketPrice;
      trade.profitLoss = this.computeProfitLossUsd(
        sym,
        trade.type,
        trade.entryPrice,
        marketPrice,
        trade.lotSize
      );

      const symCfg = user.symbolSettings[sym.symbol] ?? createDefaultSymbolSettings(sym, false);
      const favorDist = trade.type === 'BUY' ? marketPrice - trade.entryPrice : trade.entryPrice - marketPrice;
      const m1Candles = this.feeds.get(sym.symbol)?.candlesByTf.M1;
      const currentAtr = m1Candles?.[m1Candles.length - 1]?.atr ?? sym.point * 25;

      const effectiveBeTrigger = symCfg.useDynamicAtr
        ? Math.max(sym.point * 15, Math.min(symCfg.breakEvenTriggerPoints * sym.point, currentAtr * 0.75))
        : symCfg.breakEvenTriggerPoints * sym.point;
      const effectiveTrailDist = symCfg.useDynamicAtr
        ? Math.max(sym.point * 15, Math.min(symCfg.trailingStopPoints * sym.point, currentAtr * 0.65))
        : symCfg.trailingStopPoints * sym.point;
      const beLockOffset = Math.max(sym.point * 12, currentAtr * 0.16);

      if (symCfg.useBreakEven && !trade.breakEvenApplied && favorDist >= effectiveBeTrigger) {
        const targetSl =
          trade.type === 'BUY'
            ? roundDigits(trade.entryPrice + beLockOffset, sym.digits)
            : roundDigits(trade.entryPrice - beLockOffset, sym.digits);
        if ((trade.type === 'BUY' && targetSl > trade.stopLoss) || (trade.type === 'SELL' && targetSl < trade.stopLoss)) {
          trade.stopLoss = targetSl;
        }
        trade.breakEvenApplied = true;
        modified = true;
      }

      if (symCfg.useTrailingStop && favorDist >= effectiveTrailDist * 1.15) {
        if (trade.type === 'BUY') {
          const candidateSl = roundDigits(marketPrice - effectiveTrailDist, sym.digits);
          if (candidateSl > trade.stopLoss) {
            trade.stopLoss = candidateSl;
            trade.trailingStopActive = true;
            modified = true;
          }
        } else {
          const candidateSl = roundDigits(marketPrice + effectiveTrailDist, sym.digits);
          if (candidateSl < trade.stopLoss) {
            trade.stopLoss = candidateSl;
            trade.trailingStopActive = true;
            modified = true;
          }
        }
      }

      const hitSL =
        (trade.type === 'BUY' && marketPrice <= trade.stopLoss) ||
        (trade.type === 'SELL' && marketPrice >= trade.stopLoss);
      const hitTP =
        (trade.type === 'BUY' && marketPrice >= trade.takeProfit) ||
        (trade.type === 'SELL' && marketPrice <= trade.takeProfit);

      if (hitSL || hitTP) {
        trade.status = 'CLOSED';
        trade.exitPrice = marketPrice;
        trade.closeTime = Date.now();
        trade.reason = hitTP
          ? `${trade.reason} · TP Hit`
          : trade.profitLoss >= 0
            ? `${trade.reason} · Profit Lock`
            : `${trade.reason} · SL Hit`;
        user.demoBalance = round2(user.demoBalance + trade.profitLoss);
        modified = true;
      }
    }

    const stats = this.computeUserStats(user);
    if (user.risk.autoTrading) {
      if (stats.dailyLoss >= user.risk.dailyLossLimit) {
        user.risk.autoTrading = false;
        user.risk.autoPausedReason = `Daily loss limit ($${user.risk.dailyLossLimit}) reached`;
        return true;
      }
      if (stats.drawdownPercent >= user.risk.maxDrawdownPercent) {
        user.risk.autoTrading = false;
        user.risk.autoPausedReason = `Max drawdown (${user.risk.maxDrawdownPercent}%) reached`;
        return true;
      }
    }

    // Multi-symbol simultaneous AI Hedging Scalping scanner
    if (user.risk.autoTrading && !user.risk.emergencyStopTriggered) {
      const maxPos = Math.min(10, Math.max(1, user.risk.maxPositions));
      const monitoredSymbols = user.availableSymbols.filter((sym) => {
        const cfg = user.symbolSettings[sym.symbol];
        return sym.available && cfg && cfg.monitored && cfg.autoTrading;
      });

      for (const sym of monitoredSymbols) {
        const totalOpen = user.trades.filter((t) => t.status === 'OPEN' && t.accountMode === 'DEMO');
        if (totalOpen.length >= maxPos) break;

        const cfg = user.symbolSettings[sym.symbol];
        const analysis = this.getMarketAnalysis(user, sym.symbol);

        if (analysis.m1Signal === 'STRONG BUY' || analysis.m1Signal === 'STRONG SELL') {
          const sigSide: TradeSide = analysis.m1Signal.includes('BUY') ? 'BUY' : 'SELL';
          const lastSig = this.signalHistory.find((s) => s.symbol === sym.symbol);
          if (!lastSig || Date.now() - lastSig.time > 15000 || lastSig.side !== sigSide) {
            this.signalHistory.unshift({
              id: `sig_${crypto.randomUUID().slice(0, 8)}`,
              time: Date.now(),
              symbol: sym.symbol,
              side: sigSide,
              price: sigSide === 'BUY' ? analysis.ask : analysis.bid,
              timeframe: cfg.timeframe,
              pattern: analysis.candlestickPattern,
              reason: `${sym.symbol} M1 ${analysis.candlestickPattern} + M5 ${analysis.m5Trend}`,
              confidence: analysis.m1Signal.startsWith('STRONG') ? 88 : 74,
            });
            if (this.signalHistory.length > 60) this.signalHistory.pop();
          }
        }

        if (analysis.spreadPoints > cfg.maxSpreadPoints || analysis.atr14 < cfg.minAtrVolatility) {
          continue;
        }

        const symOpen = totalOpen.filter((t) => t.symbol === sym.symbol);
        if (symOpen.length >= 2) continue;

        const m5AlignedBuy = analysis.m5Trend !== 'BEARISH';
        const m5AlignedSell = analysis.m5Trend !== 'BULLISH';
        const shouldBuy =
          analysis.m1Signal === 'STRONG BUY' ||
          (analysis.m1Signal === 'BUY' && m5AlignedBuy) ||
          (analysis.ema9 > analysis.ema21 &&
            analysis.ema21 >= analysis.ema50 &&
            m5AlignedBuy &&
            analysis.rsi14 >= 48 &&
            analysis.rsi14 <= 66);
        const shouldSell =
          analysis.m1Signal === 'STRONG SELL' ||
          (analysis.m1Signal === 'SELL' && m5AlignedSell) ||
          (analysis.ema9 < analysis.ema21 &&
            analysis.ema21 <= analysis.ema50 &&
            m5AlignedSell &&
            analysis.rsi14 <= 52 &&
            analysis.rsi14 >= 34);

        const hedgeBuy =
          cfg.allowSimultaneousHedging &&
          symOpen.some((t) => t.type === 'SELL') &&
          !symOpen.some((t) => t.type === 'BUY') &&
          analysis.rsi14 < 32 &&
          analysis.candlestickPattern.includes('Bullish');
        const hedgeSell =
          cfg.allowSimultaneousHedging &&
          symOpen.some((t) => t.type === 'BUY') &&
          !symOpen.some((t) => t.type === 'SELL') &&
          analysis.rsi14 > 68 &&
          analysis.candlestickPattern.includes('Bearish');

        const candidates: Array<{ side: TradeSide; reason: string }> = [];
        if (shouldBuy || hedgeBuy) {
          candidates.push({
            side: 'BUY',
            reason: hedgeBuy
              ? `AI Hedge Reversal BUY · RSI ${analysis.rsi14} + ${analysis.candlestickPattern}`
              : `AI Scalp BUY · ${analysis.candlestickPattern} (M5 ${analysis.m5Trend})`,
          });
        }
        if (!shouldBuy && (shouldSell || hedgeSell)) {
          candidates.push({
            side: 'SELL',
            reason: hedgeSell
              ? `AI Hedge Reversal SELL · RSI ${analysis.rsi14} + ${analysis.candlestickPattern}`
              : `AI Scalp SELL · ${analysis.candlestickPattern} (M5 ${analysis.m5Trend})`,
          });
        }

        for (const cand of candidates) {
          const refreshedAll = user.trades.filter((t) => t.status === 'OPEN' && t.accountMode === 'DEMO');
          if (refreshedAll.length >= maxPos) break;
          const refreshedSym = refreshedAll.filter((t) => t.symbol === sym.symbol);
          if (refreshedSym.length >= 2) break;
          if (!cfg.allowSimultaneousHedging && refreshedSym.some((t) => t.type !== cand.side)) {
            continue;
          }
          const entryPrice = cand.side === 'BUY' ? analysis.ask : analysis.bid;
          if (!this.isDuplicateEntry(user.id, sym, cand.side, entryPrice, refreshedSym, analysis.atr14)) {
            this.openSimulatedTrade(user, sym.symbol, cand.side, cfg.lotSize, cand.reason, analysis.atr14);
            modified = true;
          }
        }
      }
    }

    return modified;
  }

  private isDuplicateEntry(
    userId: string,
    sym: BrokerSymbol,
    side: TradeSide,
    price: number,
    openSymTrades: TradeRecord[],
    atr14 = 0
  ): boolean {
    const key = `${userId}:${sym.symbol}:${side}`;
    const last = this.lastEntryByUserSymbolSide.get(key);
    const now = Date.now();
    if (last && now - last.time < 12000) return true;
    const minDistance = Math.max(sym.point * 18, sym.basePrice * 0.00018, atr14 * 0.65);
    for (const t of openSymTrades) {
      if (t.type === side && Math.abs(t.entryPrice - price) < minDistance) {
        return true;
      }
    }
    return false;
  }

  public openSimulatedTrade(
    user: StoredUserRecord,
    symbolName: string,
    side: TradeSide,
    requestedLot: number,
    reason: string,
    atrValue?: number
  ): TradeRecord {
    const sym = this.getSymbolMeta(user, symbolName);
    const cfg: SymbolSettings = user.symbolSettings[sym.symbol] ?? createDefaultSymbolSettings(sym, true);
    const { bid, ask, spreadPoints } = this.getBidAsk(sym);
    const entryPrice = side === 'BUY' ? ask : bid;
    const lotSize = round2(Math.min(sym.maxLot, Math.max(sym.minLot, requestedLot)));
    const atr = atrValue ?? this.getMarketAnalysis(user, sym.symbol).atr14;

    const minSafeDist = Math.max(sym.point * 25, spreadPoints * sym.point * 1.8, sym.basePrice * 0.0003);
    const minSl = minSafeDist;
    const minTp = minSafeDist;

    const slDistance = cfg.useDynamicAtr
      ? Math.max(minSl, atr * cfg.atrSlMultiplier)
      : Math.max(minSl, cfg.fixedSlPoints * sym.point);
    const tpDistance = cfg.useDynamicAtr
      ? Math.max(minTp, atr * cfg.atrTpMultiplier)
      : Math.max(minTp, cfg.fixedTpPoints * sym.point);

    const stopLoss =
      side === 'BUY'
        ? roundDigits(entryPrice - slDistance, sym.digits)
        : roundDigits(entryPrice + slDistance, sym.digits);
    const takeProfit =
      side === 'BUY'
        ? roundDigits(entryPrice + tpDistance, sym.digits)
        : roundDigits(entryPrice - tpDistance, sym.digits);

    const initPrice = side === 'BUY' ? bid : ask;
    const initialPnl = this.computeProfitLossUsd(sym, side, entryPrice, initPrice, lotSize);

    const trade: TradeRecord = {
      id: `trd_${crypto.randomUUID().slice(0, 10)}`,
      ticket: String(Math.floor(10000000 + Math.random() * 89999999)),
      userId: user.id,
      symbol: sym.symbol,
      category: sym.category,
      type: side,
      status: 'OPEN',
      accountMode: user.mt5.accountMode,
      source: 'SIMULATED_ENGINE',
      lotSize,
      entryPrice,
      currentPrice: initPrice,
      exitPrice: null,
      stopLoss,
      takeProfit,
      breakEvenApplied: false,
      trailingStopActive: false,
      profitLoss: initialPnl,
      openTime: Date.now(),
      closeTime: null,
      reason,
      timeframe: cfg.timeframe,
    };

    user.trades.unshift(trade);
    this.lastEntryByUserSymbolSide.set(`${user.id}:${sym.symbol}:${side}`, {
      price: entryPrice,
      time: Date.now(),
    });
    void spreadPoints;
    return trade;
  }

  public closeSimulatedTrade(user: StoredUserRecord, tradeId: string, reasonSuffix = 'Manual Close'): TradeRecord | null {
    const trade = user.trades.find((t) => t.id === tradeId && t.status === 'OPEN');
    if (!trade) return null;
    const sym = this.getSymbolMeta(user, trade.symbol);
    const { bid, ask } = this.getBidAsk(sym);
    const exitPrice = trade.type === 'BUY' ? bid : ask;
    trade.status = 'CLOSED';
    trade.currentPrice = exitPrice;
    trade.exitPrice = exitPrice;
    trade.closeTime = Date.now();
    trade.profitLoss = this.computeProfitLossUsd(sym, trade.type, trade.entryPrice, exitPrice, trade.lotSize);
    trade.reason = `${trade.reason} · ${reasonSuffix}`;
    user.demoBalance = round2(user.demoBalance + trade.profitLoss);
    return trade;
  }

  public closeAllSimulatedTrades(user: StoredUserRecord, reasonSuffix = 'Close All'): number {
    const open = user.trades.filter((t) => t.status === 'OPEN' && t.accountMode === 'DEMO');
    for (const t of open) {
      this.closeSimulatedTrade(user, t.id, reasonSuffix);
    }
    return open.length;
  }

  public runExnessDemoAllSymbolTests(user: StoredUserRecord): DemoTestReport {
    const results: SymbolTestResult[] = [];
    for (const sym of user.availableSymbols) {
      if (!sym.available) continue;
      const analysis = this.getMarketAnalysis(user, sym.symbol);
      const cfg = user.symbolSettings[sym.symbol] ?? createDefaultSymbolSettings(sym, false);
      const spreadOk = analysis.spreadPoints <= cfg.maxSpreadPoints;
      const atrOk = analysis.atr14 > 0;
      const quoteOk = analysis.bid > 0 && analysis.ask >= analysis.bid;

      const status: SymbolTestResult['status'] = !quoteOk || !atrOk ? 'FAIL' : spreadOk ? 'PASS' : 'WARN';
      const message =
        status === 'PASS'
          ? `Quote & ATR(${sym.digits}d) verified · Dynamic SL/TP ready`
          : status === 'WARN'
            ? `Spread (${analysis.spreadPoints} pts) above configured filter (${cfg.maxSpreadPoints} pts)`
            : 'Invalid broker quote or ATR volatility';

      results.push({
        symbol: sym.symbol,
        category: sym.category,
        bid: analysis.bid,
        ask: analysis.ask,
        spreadPoints: analysis.spreadPoints,
        atr14: analysis.atr14,
        digits: sym.digits,
        status,
        message,
      });
    }

    const report: DemoTestReport = {
      testedAt: Date.now(),
      brokerName: user.mt5.brokerName,
      totalTested: results.length,
      passedCount: results.filter((r) => r.status === 'PASS').length,
      results,
    };
    user.demoTestReport = report;
    db.save();
    return report;
  }

  public computeSymbolPerformanceStats(user: StoredUserRecord): SymbolPerformanceStats[] {
    const eaConnected =
      user.mt5.status === 'EA_CONNECTED' &&
      user.mt5.lastHeartbeat !== null &&
      Date.now() - user.mt5.lastHeartbeat <= 30000;

    const allTrades = eaConnected
      ? [...user.mt5.livePositions, ...user.mt5.liveHistory]
      : user.trades.filter((t) => t.accountMode === user.mt5.accountMode);

    const bySym = new Map<string, TradeRecord[]>();
    for (const t of allTrades) {
      const list = bySym.get(t.symbol) ?? [];
      list.push(t);
      bySym.set(t.symbol, list);
    }

    const out: SymbolPerformanceStats[] = [];
    for (const [symbol, list] of bySym.entries()) {
      const closed = list.filter((t) => t.status === 'CLOSED');
      const open = list.filter((t) => t.status === 'OPEN');
      const wins = closed.filter((t) => t.profitLoss >= 0);
      const losses = closed.filter((t) => t.profitLoss < 0);
      const totalProfit = round2(wins.reduce((s, t) => s + t.profitLoss, 0));
      const totalLoss = round2(losses.reduce((s, t) => s + Math.abs(t.profitLoss), 0));
      out.push({
        symbol,
        category: list[0]?.category ?? categorizeMt5Symbol(symbol),
        totalTrades: closed.length,
        winningTrades: wins.length,
        losingTrades: losses.length,
        winRate: closed.length > 0 ? round2((wins.length / closed.length) * 100) : 0,
        totalProfit,
        totalLoss,
        netProfit: round2(totalProfit - totalLoss),
        openPositionsCount: open.length,
      });
    }

    out.sort((a, b) => b.totalTrades - a.totalTrades || b.openPositionsCount - a.openPositionsCount);
    return out;
  }

  public computeUserStats(user: StoredUserRecord): AccountStats {
    const eaConnected =
      user.mt5.status === 'EA_CONNECTED' &&
      user.mt5.lastHeartbeat !== null &&
      Date.now() - user.mt5.lastHeartbeat <= 30000;

    if (eaConnected && user.mt5.liveBalance !== null) {
      const closed = user.mt5.liveHistory.filter((t) => t.status === 'CLOSED');
      const open = user.mt5.livePositions;
      const startOfDay = new Date();
      startOfDay.setHours(0, 0, 0, 0);
      const dayMs = startOfDay.getTime();

      let dailyProfit = 0;
      let dailyLoss = 0;
      let totalProfit = 0;
      let totalLoss = 0;
      let winningTrades = 0;
      let losingTrades = 0;

      for (const t of closed) {
        if (t.profitLoss >= 0) {
          winningTrades++;
          totalProfit += t.profitLoss;
          if ((t.closeTime ?? t.openTime) >= dayMs) dailyProfit += t.profitLoss;
        } else {
          losingTrades++;
          totalLoss += Math.abs(t.profitLoss);
          if ((t.closeTime ?? t.openTime) >= dayMs) dailyLoss += Math.abs(t.profitLoss);
        }
      }
      const totalTrades = closed.length;
      const balance = round2(user.mt5.liveBalance);
      const equity = round2(user.mt5.liveEquity ?? balance);
      const drawdownPercent = balance > 0 ? round2(Math.max(0, ((balance - equity) / balance) * 100)) : 0;

      return {
        balance,
        equity,
        dailyProfit: round2(dailyProfit),
        dailyLoss: round2(dailyLoss),
        totalProfit: round2(totalProfit),
        totalLoss: round2(totalLoss),
        netProfit: round2(totalProfit - totalLoss),
        totalTrades,
        winningTrades,
        losingTrades,
        winRate: totalTrades > 0 ? round2((winningTrades / totalTrades) * 100) : 0,
        openPositionsCount: open.length,
        drawdownPercent,
        dataSource: 'MT5_LIVE_BROKER',
      };
    }

    const closed = user.trades.filter((t) => t.status === 'CLOSED' && t.accountMode === user.mt5.accountMode);
    const open = user.trades.filter((t) => t.status === 'OPEN' && t.accountMode === user.mt5.accountMode);
    const startOfDay = new Date();
    startOfDay.setHours(0, 0, 0, 0);
    const dayMs = startOfDay.getTime();

    let dailyProfit = 0;
    let dailyLoss = 0;
    let totalProfit = 0;
    let totalLoss = 0;
    let winningTrades = 0;
    let losingTrades = 0;

    for (const t of closed) {
      if (t.profitLoss >= 0) {
        winningTrades++;
        totalProfit += t.profitLoss;
        if ((t.closeTime ?? t.openTime) >= dayMs) dailyProfit += t.profitLoss;
      } else {
        losingTrades++;
        totalLoss += Math.abs(t.profitLoss);
        if ((t.closeTime ?? t.openTime) >= dayMs) dailyLoss += Math.abs(t.profitLoss);
      }
    }

    const floating = open.reduce((sum, t) => sum + t.profitLoss, 0);
    const balance = user.mt5.accountMode === 'REAL' ? 0 : round2(user.demoBalance);
    const equity = user.mt5.accountMode === 'REAL' ? 0 : round2(balance + floating);
    const drawdownPercent = balance > 0 ? round2(Math.max(0, ((balance - equity) / balance) * 100)) : 0;
    const totalTrades = closed.length;

    return {
      balance,
      equity,
      dailyProfit: round2(dailyProfit),
      dailyLoss: round2(dailyLoss),
      totalProfit: round2(totalProfit),
      totalLoss: round2(totalLoss),
      netProfit: round2(totalProfit - totalLoss),
      totalTrades,
      winningTrades,
      losingTrades,
      winRate: totalTrades > 0 ? round2((winningTrades / totalTrades) * 100) : 0,
      openPositionsCount: open.length,
      drawdownPercent,
      dataSource: user.mt5.accountMode === 'REAL' ? 'MT5_LIVE_BROKER' : 'SIMULATED_DEMO',
    };
  }

  public getDashboardSnapshot(
    user: StoredUserRecord,
    timeframe?: Timeframe,
    symbolName?: string
  ): DashboardSnapshot {
    const activeMeta = this.getSymbolMeta(user, symbolName ?? user.activeSymbol);
    const activeSymCfg =
      user.symbolSettings[activeMeta.symbol] ?? createDefaultSymbolSettings(activeMeta, true);
    const tf = timeframe ?? activeSymCfg.timeframe ?? user.risk.timeframe;

    const eaConnected =
      user.mt5.status === 'EA_CONNECTED' &&
      user.mt5.lastHeartbeat !== null &&
      Date.now() - user.mt5.lastHeartbeat <= 30000;

    const openPositions = eaConnected
      ? user.mt5.livePositions
      : user.trades.filter((t) => t.status === 'OPEN' && t.accountMode === user.mt5.accountMode);

    const closedHistory = eaConnected
      ? user.mt5.liveHistory
      : user.trades.filter((t) => t.status === 'CLOSED' && t.accountMode === user.mt5.accountMode);

    const monitoredAnalyses: Record<string, MarketAnalysis> = {};
    for (const sym of user.availableSymbols) {
      const cfg = user.symbolSettings[sym.symbol];
      if (sym.symbol === activeMeta.symbol || (cfg && cfg.monitored)) {
        monitoredAnalyses[sym.symbol] = this.getMarketAnalysis(user, sym.symbol);
      }
    }

    return {
      user: db.toPublicUser(user),
      stats: this.computeUserStats(user),
      mt5: db.toPublicMT5(user),
      risk: user.risk,
      activeSymbol: activeMeta.symbol,
      analysis: monitoredAnalyses[activeMeta.symbol] ?? this.getMarketAnalysis(user, activeMeta.symbol),
      monitoredAnalyses,
      availableSymbols: user.availableSymbols.filter((s) => s.available),
      symbolSettings: user.symbolSettings,
      symbolStats: this.computeSymbolPerformanceStats(user),
      demoTestReport: user.demoTestReport,
      openPositions,
      recentHistory: closedHistory.slice(0, 100),
      timeframe: tf,
      candles: this.getCandles(user, activeMeta.symbol, tf),
      eaPendingCommands: user.pendingEaCommands.length,
    };
  }
}

export const tradingEngine = new TradingEngine();
