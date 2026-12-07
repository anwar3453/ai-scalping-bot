import type { AssetCategory, BrokerSymbol, SymbolSettings } from '../src/types/trading.ts';

/**
 * Default Exness DEMO broker catalog across all 6 requested asset categories.
 * When a live Windows VPS MT5 Expert Advisor connects and posts `/api/mt5/ea/symbols`,
 * that live broker catalog replaces these defaults so unavailable symbols are never hardcoded.
 */
export const EXNESS_DEMO_DEFAULT_CATALOG: BrokerSymbol[] = [
  // 1. Forex currency pairs
  {
    symbol: 'EURUSD',
    description: 'Euro vs US Dollar',
    category: 'FOREX',
    digits: 5,
    point: 0.00001,
    contractSize: 100000,
    minLot: 0.01,
    maxLot: 5.0,
    lotStep: 0.01,
    basePrice: 1.0584,
    spreadDefaultPoints: 10,
    source: 'EXNESS_DEMO_CATALOG',
    available: true,
  },
  {
    symbol: 'GBPUSD',
    description: 'British Pound vs US Dollar',
    category: 'FOREX',
    digits: 5,
    point: 0.00001,
    contractSize: 100000,
    minLot: 0.01,
    maxLot: 5.0,
    lotStep: 0.01,
    basePrice: 1.2742,
    spreadDefaultPoints: 12,
    source: 'EXNESS_DEMO_CATALOG',
    available: true,
  },
  {
    symbol: 'USDJPY',
    description: 'US Dollar vs Japanese Yen',
    category: 'FOREX',
    digits: 3,
    point: 0.001,
    contractSize: 100000,
    minLot: 0.01,
    maxLot: 5.0,
    lotStep: 0.01,
    basePrice: 150.25,
    spreadDefaultPoints: 12,
    source: 'EXNESS_DEMO_CATALOG',
    available: true,
  },
  {
    symbol: 'EURJPY',
    description: 'Euro vs Japanese Yen',
    category: 'FOREX',
    digits: 3,
    point: 0.001,
    contractSize: 100000,
    minLot: 0.01,
    maxLot: 5.0,
    lotStep: 0.01,
    basePrice: 159.02,
    spreadDefaultPoints: 16,
    source: 'EXNESS_DEMO_CATALOG',
    available: true,
  },
  {
    symbol: 'GBPJPY',
    description: 'British Pound vs Japanese Yen',
    category: 'FOREX',
    digits: 3,
    point: 0.001,
    contractSize: 100000,
    minLot: 0.01,
    maxLot: 5.0,
    lotStep: 0.01,
    basePrice: 191.45,
    spreadDefaultPoints: 22,
    source: 'EXNESS_DEMO_CATALOG',
    available: true,
  },
  {
    symbol: 'AUDUSD',
    description: 'Australian Dollar vs US Dollar',
    category: 'FOREX',
    digits: 5,
    point: 0.00001,
    contractSize: 100000,
    minLot: 0.01,
    maxLot: 5.0,
    lotStep: 0.01,
    basePrice: 0.6428,
    spreadDefaultPoints: 14,
    source: 'EXNESS_DEMO_CATALOG',
    available: true,
  },
  {
    symbol: 'USDCAD',
    description: 'US Dollar vs Canadian Dollar',
    category: 'FOREX',
    digits: 5,
    point: 0.00001,
    contractSize: 100000,
    minLot: 0.01,
    maxLot: 5.0,
    lotStep: 0.01,
    basePrice: 1.4085,
    spreadDefaultPoints: 15,
    source: 'EXNESS_DEMO_CATALOG',
    available: true,
  },
  {
    symbol: 'USDCHF',
    description: 'US Dollar vs Swiss Franc',
    category: 'FOREX',
    digits: 5,
    point: 0.00001,
    contractSize: 100000,
    minLot: 0.01,
    maxLot: 5.0,
    lotStep: 0.01,
    basePrice: 0.8814,
    spreadDefaultPoints: 14,
    source: 'EXNESS_DEMO_CATALOG',
    available: true,
  },
  // 2. Gold and precious metals
  {
    symbol: 'XAUUSD',
    description: 'Gold vs US Dollar',
    category: 'METALS',
    digits: 2,
    point: 0.01,
    contractSize: 100,
    minLot: 0.01,
    maxLot: 5.0,
    lotStep: 0.01,
    basePrice: 2654.4,
    spreadDefaultPoints: 18,
    source: 'EXNESS_DEMO_CATALOG',
    available: true,
  },
  {
    symbol: 'XAGUSD',
    description: 'Silver vs US Dollar',
    category: 'METALS',
    digits: 3,
    point: 0.001,
    contractSize: 5000,
    minLot: 0.01,
    maxLot: 5.0,
    lotStep: 0.01,
    basePrice: 31.185,
    spreadDefaultPoints: 25,
    source: 'EXNESS_DEMO_CATALOG',
    available: true,
  },
  {
    symbol: 'XPTUSD',
    description: 'Platinum vs US Dollar',
    category: 'METALS',
    digits: 2,
    point: 0.01,
    contractSize: 100,
    minLot: 0.01,
    maxLot: 5.0,
    lotStep: 0.01,
    basePrice: 942.5,
    spreadDefaultPoints: 45,
    source: 'EXNESS_DEMO_CATALOG',
    available: true,
  },
  // 3. Cryptocurrencies
  {
    symbol: 'BTCUSD',
    description: 'Bitcoin vs US Dollar',
    category: 'CRYPTO',
    digits: 2,
    point: 0.01,
    contractSize: 1,
    minLot: 0.01,
    maxLot: 5.0,
    lotStep: 0.01,
    basePrice: 96420.0,
    spreadDefaultPoints: 1800,
    source: 'EXNESS_DEMO_CATALOG',
    available: true,
  },
  {
    symbol: 'ETHUSD',
    description: 'Ethereum vs US Dollar',
    category: 'CRYPTO',
    digits: 2,
    point: 0.01,
    contractSize: 1,
    minLot: 0.01,
    maxLot: 5.0,
    lotStep: 0.01,
    basePrice: 3685.5,
    spreadDefaultPoints: 180,
    source: 'EXNESS_DEMO_CATALOG',
    available: true,
  },
  {
    symbol: 'SOLUSD',
    description: 'Solana vs US Dollar',
    category: 'CRYPTO',
    digits: 2,
    point: 0.01,
    contractSize: 10,
    minLot: 0.01,
    maxLot: 5.0,
    lotStep: 0.01,
    basePrice: 234.8,
    spreadDefaultPoints: 35,
    source: 'EXNESS_DEMO_CATALOG',
    available: true,
  },
  {
    symbol: 'XRPUSD',
    description: 'Ripple vs US Dollar',
    category: 'CRYPTO',
    digits: 4,
    point: 0.0001,
    contractSize: 1000,
    minLot: 0.01,
    maxLot: 5.0,
    lotStep: 0.01,
    basePrice: 2.415,
    spreadDefaultPoints: 30,
    source: 'EXNESS_DEMO_CATALOG',
    available: true,
  },
  // 4. Commodities
  {
    symbol: 'USOIL',
    description: 'WTI Crude Oil',
    category: 'COMMODITIES',
    digits: 2,
    point: 0.01,
    contractSize: 1000,
    minLot: 0.01,
    maxLot: 5.0,
    lotStep: 0.01,
    basePrice: 68.75,
    spreadDefaultPoints: 3,
    source: 'EXNESS_DEMO_CATALOG',
    available: true,
  },
  {
    symbol: 'UKOIL',
    description: 'Brent Crude Oil',
    category: 'COMMODITIES',
    digits: 2,
    point: 0.01,
    contractSize: 1000,
    minLot: 0.01,
    maxLot: 5.0,
    lotStep: 0.01,
    basePrice: 72.35,
    spreadDefaultPoints: 4,
    source: 'EXNESS_DEMO_CATALOG',
    available: true,
  },
  {
    symbol: 'XNGUSD',
    description: 'Natural Gas vs US Dollar',
    category: 'COMMODITIES',
    digits: 3,
    point: 0.001,
    contractSize: 10000,
    minLot: 0.01,
    maxLot: 5.0,
    lotStep: 0.01,
    basePrice: 3.145,
    spreadDefaultPoints: 6,
    source: 'EXNESS_DEMO_CATALOG',
    available: true,
  },
  // 5. Stock Indices
  {
    symbol: 'US30',
    description: 'Dow Jones Industrial Average',
    category: 'INDICES',
    digits: 2,
    point: 0.01,
    contractSize: 1,
    minLot: 0.01,
    maxLot: 5.0,
    lotStep: 0.01,
    basePrice: 44780.0,
    spreadDefaultPoints: 220,
    source: 'EXNESS_DEMO_CATALOG',
    available: true,
  },
  {
    symbol: 'USTEC',
    description: 'NASDAQ 100 Index',
    category: 'INDICES',
    digits: 2,
    point: 0.01,
    contractSize: 1,
    minLot: 0.01,
    maxLot: 5.0,
    lotStep: 0.01,
    basePrice: 21490.0,
    spreadDefaultPoints: 140,
    source: 'EXNESS_DEMO_CATALOG',
    available: true,
  },
  {
    symbol: 'US500',
    description: 'S&P 500 Index',
    category: 'INDICES',
    digits: 2,
    point: 0.01,
    contractSize: 1,
    minLot: 0.01,
    maxLot: 5.0,
    lotStep: 0.01,
    basePrice: 6075.5,
    spreadDefaultPoints: 60,
    source: 'EXNESS_DEMO_CATALOG',
    available: true,
  },
  {
    symbol: 'DE40',
    description: 'Germany 40 DAX Index',
    category: 'INDICES',
    digits: 2,
    point: 0.01,
    contractSize: 1,
    minLot: 0.01,
    maxLot: 5.0,
    lotStep: 0.01,
    basePrice: 20285.0,
    spreadDefaultPoints: 130,
    source: 'EXNESS_DEMO_CATALOG',
    available: true,
  },
  // 6. Other Broker Instruments
  {
    symbol: 'DXY',
    description: 'US Dollar Index',
    category: 'OTHER',
    digits: 3,
    point: 0.001,
    contractSize: 1000,
    minLot: 0.01,
    maxLot: 5.0,
    lotStep: 0.01,
    basePrice: 106.125,
    spreadDefaultPoints: 25,
    source: 'EXNESS_DEMO_CATALOG',
    available: true,
  },
  {
    symbol: 'AAPL',
    description: 'Apple Inc. Equity CFD',
    category: 'OTHER',
    digits: 2,
    point: 0.01,
    contractSize: 1,
    minLot: 0.01,
    maxLot: 5.0,
    lotStep: 0.01,
    basePrice: 242.85,
    spreadDefaultPoints: 12,
    source: 'EXNESS_DEMO_CATALOG',
    available: true,
  },
];

export function categorizeMt5Symbol(symbolName: string, pathHint = ''): AssetCategory {
  const s = symbolName.toUpperCase();
  const p = pathHint.toUpperCase();

  if (
    p.includes('METAL') ||
    s.startsWith('XAU') ||
    s.startsWith('XAG') ||
    s.startsWith('XPT') ||
    s.startsWith('XPD')
  ) {
    return 'METALS';
  }
  if (
    p.includes('CRYPTO') ||
    s.includes('BTC') ||
    s.includes('ETH') ||
    s.includes('LTC') ||
    s.includes('XRP') ||
    s.includes('SOL') ||
    s.includes('BNB') ||
    s.includes('DOGE') ||
    s.includes('ADA')
  ) {
    return 'CRYPTO';
  }
  if (
    p.includes('ENERG') ||
    p.includes('COMMOD') ||
    s.includes('OIL') ||
    s.includes('WTI') ||
    s.includes('BRENT') ||
    s.includes('XNG') ||
    s.includes('GAS')
  ) {
    return 'COMMODITIES';
  }
  if (
    p.includes('INDIC') ||
    s.includes('US30') ||
    s.includes('US500') ||
    s.includes('USTEC') ||
    s.includes('NAS100') ||
    s.includes('SPX') ||
    s.includes('DE40') ||
    s.includes('GER40') ||
    s.includes('UK100') ||
    s.includes('JP225')
  ) {
    return 'INDICES';
  }
  if (
    p.includes('FOREX') ||
    /^(EUR|GBP|USD|JPY|AUD|NZD|CAD|CHF){2}/.test(s)
  ) {
    return 'FOREX';
  }
  return 'OTHER';
}

export function createDefaultSymbolSettings(sym: BrokerSymbol, monitored = false): SymbolSettings {
  const isCryptoBtc = sym.symbol.includes('BTC');
  const isCrypto = sym.category === 'CRYPTO';
  const isIndex = sym.category === 'INDICES';
  const isForex = sym.category === 'FOREX';

  const defaultMaxSpread = Math.max(
    isForex ? 25 : isCryptoBtc ? 2500 : isCrypto ? 300 : isIndex ? 300 : 40,
    Math.round(sym.spreadDefaultPoints * 2.2)
  );

  const defaultMinAtr = isForex
    ? sym.digits === 3
      ? 0.04
      : 0.0004
    : isCryptoBtc
      ? 35.0
      : isCrypto
        ? 2.5
        : isIndex
          ? 8.0
          : sym.symbol === 'XAUUSD'
            ? 0.35
            : Math.max(sym.point * 12, Number((sym.basePrice * 0.00012).toFixed(sym.digits)));

  const defaultBe = isCryptoBtc ? 2400 : isCrypto ? 300 : isIndex ? 320 : isForex ? 45 : 100;
  const defaultTrail = isCryptoBtc ? 2000 : isCrypto ? 250 : isIndex ? 260 : isForex ? 38 : 85;

  return {
    symbol: sym.symbol,
    monitored,
    autoTrading: monitored,
    allowSimultaneousHedging: true,
    lotSize: 0.01,
    useDynamicAtr: true,
    atrSlMultiplier: 2.2,
    atrTpMultiplier: 1.8,
    fixedSlPoints: isCryptoBtc ? 6500 : isCrypto ? 850 : isIndex ? 900 : isForex ? 120 : 280,
    fixedTpPoints: isCryptoBtc ? 5200 : isCrypto ? 700 : isIndex ? 750 : isForex ? 100 : 220,
    useBreakEven: true,
    breakEvenTriggerPoints: defaultBe,
    useTrailingStop: true,
    trailingStopPoints: defaultTrail,
    maxSpreadPoints: defaultMaxSpread,
    minAtrVolatility: defaultMinAtr,
    timeframe: 'M1',
  };
}
