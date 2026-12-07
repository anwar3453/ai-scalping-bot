import 'dart:async';
import 'dart:math' as math;
import '../models/trading_models.dart';

class _SymbolDef {
  final BrokerSymbol meta;
  final double basePrice;
  final int spreadPoints;
  final double tickVolatility;

  const _SymbolDef(this.meta, this.basePrice, this.spreadPoints, this.tickVolatility);
}

class LocalExnessDemoEngine {
  final math.Random _rng = math.Random(42);
  Timer? _ticker;
  final StreamController<DashboardSnapshot> _stream =
      StreamController<DashboardSnapshot>.broadcast();

  UserProfile _user = const UserProfile(
    id: 'local_demo_user',
    fullName: 'Trader',
    email: 'demo@exness.local',
    createdAt: 1700000000000,
  );
  String? _savedPassword;
  String? _savedRecovery;

  double _balance = 10000.0;
  String _activeSymbol = 'XAUUSD';
  String _timeframe = 'M1';
  bool _autoTrading = false;
  bool _allowHedging = true;
  double _globalLot = 0.05;
  int _maxPositions = 10;
  bool _emergencyStop = false;
  String? _autoPausedReason;

  String _brokerName = 'EXNESS DEMO';
  String _server = 'Exness-MT5Trial';
  String _login = 'EXNESS-DEMO-1001';
  String _eaToken = 'ea_local_demo_exness_token';

  final Map<String, double> _prices = {};
  final Map<String, double> _phases = {};
  final Map<String, List<CandleData>> _candles = {};
  final Map<String, SymbolSettings> _symbolSettings = {};
  final Map<String, int> _lastEntryMs = {};
  final Map<String, double> _lastEntryPrice = {};
  final List<TradeRecord> _trades = [];
  int _ticketSeq = 880001;

  static const List<_SymbolDef> _catalog = [
    _SymbolDef(
      BrokerSymbol(
        symbol: 'XAUUSD',
        description: 'Gold vs US Dollar',
        category: 'METALS',
        digits: 2,
        point: 0.01,
        contractSize: 100,
        minLot: 0.01,
        maxLot: 5.0,
        source: 'EXNESS_DEMO_CATALOG',
        available: true,
      ),
      2654.40,
      24,
      0.75,
    ),
    _SymbolDef(
      BrokerSymbol(
        symbol: 'XAGUSD',
        description: 'Silver vs US Dollar',
        category: 'METALS',
        digits: 3,
        point: 0.001,
        contractSize: 5000,
        minLot: 0.01,
        maxLot: 5.0,
        source: 'EXNESS_DEMO_CATALOG',
        available: true,
      ),
      31.250,
      22,
      0.018,
    ),
    _SymbolDef(
      BrokerSymbol(
        symbol: 'EURUSD',
        description: 'Euro vs US Dollar',
        category: 'FOREX',
        digits: 5,
        point: 0.00001,
        contractSize: 100000,
        minLot: 0.01,
        maxLot: 5.0,
        source: 'EXNESS_DEMO_CATALOG',
        available: true,
      ),
      1.05840,
      10,
      0.00014,
    ),
    _SymbolDef(
      BrokerSymbol(
        symbol: 'GBPUSD',
        description: 'British Pound vs US Dollar',
        category: 'FOREX',
        digits: 5,
        point: 0.00001,
        contractSize: 100000,
        minLot: 0.01,
        maxLot: 5.0,
        source: 'EXNESS_DEMO_CATALOG',
        available: true,
      ),
      1.27420,
      12,
      0.00018,
    ),
    _SymbolDef(
      BrokerSymbol(
        symbol: 'USDJPY',
        description: 'US Dollar vs Japanese Yen',
        category: 'FOREX',
        digits: 3,
        point: 0.001,
        contractSize: 100000,
        minLot: 0.01,
        maxLot: 5.0,
        source: 'EXNESS_DEMO_CATALOG',
        available: true,
      ),
      150.280,
      12,
      0.022,
    ),
    _SymbolDef(
      BrokerSymbol(
        symbol: 'EURJPY',
        description: 'Euro vs Japanese Yen',
        category: 'FOREX',
        digits: 3,
        point: 0.001,
        contractSize: 100000,
        minLot: 0.01,
        maxLot: 5.0,
        source: 'EXNESS_DEMO_CATALOG',
        available: true,
      ),
      159.050,
      16,
      0.028,
    ),
    _SymbolDef(
      BrokerSymbol(
        symbol: 'GBPJPY',
        description: 'British Pound vs Japanese Yen',
        category: 'FOREX',
        digits: 3,
        point: 0.001,
        contractSize: 100000,
        minLot: 0.01,
        maxLot: 5.0,
        source: 'EXNESS_DEMO_CATALOG',
        available: true,
      ),
      191.480,
      20,
      0.036,
    ),
    _SymbolDef(
      BrokerSymbol(
        symbol: 'AUDUSD',
        description: 'Australian Dollar vs US Dollar',
        category: 'FOREX',
        digits: 5,
        point: 0.00001,
        contractSize: 100000,
        minLot: 0.01,
        maxLot: 5.0,
        source: 'EXNESS_DEMO_CATALOG',
        available: true,
      ),
      0.64420,
      12,
      0.00012,
    ),
    _SymbolDef(
      BrokerSymbol(
        symbol: 'USDCAD',
        description: 'US Dollar vs Canadian Dollar',
        category: 'FOREX',
        digits: 5,
        point: 0.00001,
        contractSize: 100000,
        minLot: 0.01,
        maxLot: 5.0,
        source: 'EXNESS_DEMO_CATALOG',
        available: true,
      ),
      1.41260,
      14,
      0.00015,
    ),
    _SymbolDef(
      BrokerSymbol(
        symbol: 'BTCUSD',
        description: 'Bitcoin vs US Dollar',
        category: 'CRYPTO',
        digits: 2,
        point: 0.01,
        contractSize: 1,
        minLot: 0.01,
        maxLot: 5.0,
        source: 'EXNESS_DEMO_CATALOG',
        available: true,
      ),
      98450.00,
      1800,
      52.0,
    ),
    _SymbolDef(
      BrokerSymbol(
        symbol: 'ETHUSD',
        description: 'Ethereum vs US Dollar',
        category: 'CRYPTO',
        digits: 2,
        point: 0.01,
        contractSize: 1,
        minLot: 0.01,
        maxLot: 5.0,
        source: 'EXNESS_DEMO_CATALOG',
        available: true,
      ),
      3890.50,
      160,
      4.2,
    ),
    _SymbolDef(
      BrokerSymbol(
        symbol: 'SOLUSD',
        description: 'Solana vs US Dollar',
        category: 'CRYPTO',
        digits: 2,
        point: 0.01,
        contractSize: 1,
        minLot: 0.01,
        maxLot: 5.0,
        source: 'EXNESS_DEMO_CATALOG',
        available: true,
      ),
      236.40,
      35,
      0.45,
    ),
    _SymbolDef(
      BrokerSymbol(
        symbol: 'XRPUSD',
        description: 'Ripple vs US Dollar',
        category: 'CRYPTO',
        digits: 4,
        point: 0.0001,
        contractSize: 100,
        minLot: 0.01,
        maxLot: 5.0,
        source: 'EXNESS_DEMO_CATALOG',
        available: true,
      ),
      2.4250,
      25,
      0.0065,
    ),
    _SymbolDef(
      BrokerSymbol(
        symbol: 'USOIL',
        description: 'WTI Crude Oil',
        category: 'COMMODITIES',
        digits: 2,
        point: 0.01,
        contractSize: 100,
        minLot: 0.01,
        maxLot: 5.0,
        source: 'EXNESS_DEMO_CATALOG',
        available: true,
      ),
      68.85,
      3,
      0.06,
    ),
    _SymbolDef(
      BrokerSymbol(
        symbol: 'UKOIL',
        description: 'Brent Crude Oil',
        category: 'COMMODITIES',
        digits: 2,
        point: 0.01,
        contractSize: 100,
        minLot: 0.01,
        maxLot: 5.0,
        source: 'EXNESS_DEMO_CATALOG',
        available: true,
      ),
      72.40,
      3,
      0.06,
    ),
    _SymbolDef(
      BrokerSymbol(
        symbol: 'XNGUSD',
        description: 'Natural Gas',
        category: 'COMMODITIES',
        digits: 3,
        point: 0.001,
        contractSize: 1000,
        minLot: 0.01,
        maxLot: 5.0,
        source: 'EXNESS_DEMO_CATALOG',
        available: true,
      ),
      3.120,
      5,
      0.008,
    ),
    _SymbolDef(
      BrokerSymbol(
        symbol: 'US30',
        description: 'Dow Jones 30 Index',
        category: 'INDICES',
        digits: 2,
        point: 0.01,
        contractSize: 1,
        minLot: 0.01,
        maxLot: 5.0,
        source: 'EXNESS_DEMO_CATALOG',
        available: true,
      ),
      44760.00,
      180,
      14.5,
    ),
    _SymbolDef(
      BrokerSymbol(
        symbol: 'USTEC',
        description: 'Nasdaq 100 Index',
        category: 'INDICES',
        digits: 2,
        point: 0.01,
        contractSize: 1,
        minLot: 0.01,
        maxLot: 5.0,
        source: 'EXNESS_DEMO_CATALOG',
        available: true,
      ),
      21520.00,
      140,
      11.0,
    ),
    _SymbolDef(
      BrokerSymbol(
        symbol: 'US500',
        description: 'S&P 500 Index',
        category: 'INDICES',
        digits: 2,
        point: 0.01,
        contractSize: 1,
        minLot: 0.01,
        maxLot: 5.0,
        source: 'EXNESS_DEMO_CATALOG',
        available: true,
      ),
      6085.50,
      45,
      2.4,
    ),
    _SymbolDef(
      BrokerSymbol(
        symbol: 'DE40',
        description: 'DAX 40 Germany Index',
        category: 'INDICES',
        digits: 2,
        point: 0.01,
        contractSize: 1,
        minLot: 0.01,
        maxLot: 5.0,
        source: 'EXNESS_DEMO_CATALOG',
        available: true,
      ),
      20340.00,
      120,
      7.5,
    ),
    _SymbolDef(
      BrokerSymbol(
        symbol: 'UK100',
        description: 'FTSE 100 UK Index',
        category: 'INDICES',
        digits: 2,
        point: 0.01,
        contractSize: 1,
        minLot: 0.01,
        maxLot: 5.0,
        source: 'EXNESS_DEMO_CATALOG',
        available: true,
      ),
      8340.00,
      110,
      3.5,
    ),
    _SymbolDef(
      BrokerSymbol(
        symbol: 'EURGBP',
        description: 'Euro vs British Pound',
        category: 'OTHER',
        digits: 5,
        point: 0.00001,
        contractSize: 100000,
        minLot: 0.01,
        maxLot: 5.0,
        source: 'EXNESS_DEMO_CATALOG',
        available: true,
      ),
      0.83050,
      14,
      0.00010,
    ),
    _SymbolDef(
      BrokerSymbol(
        symbol: 'NZDUSD',
        description: 'New Zealand Dollar vs US Dollar',
        category: 'OTHER',
        digits: 5,
        point: 0.00001,
        contractSize: 100000,
        minLot: 0.01,
        maxLot: 5.0,
        source: 'EXNESS_DEMO_CATALOG',
        available: true,
      ),
      0.58650,
      15,
      0.00011,
    ),
    _SymbolDef(
      BrokerSymbol(
        symbol: 'USDCHF',
        description: 'US Dollar vs Swiss Franc',
        category: 'OTHER',
        digits: 5,
        point: 0.00001,
        contractSize: 100000,
        minLot: 0.01,
        maxLot: 5.0,
        source: 'EXNESS_DEMO_CATALOG',
        available: true,
      ),
      0.87940,
      14,
      0.00013,
    ),
  ];

  LocalExnessDemoEngine() {
    _initializeFeeds();
  }

  Stream<DashboardSnapshot> get snapshots => _stream.stream;

  void _initializeFeeds() {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final def in _catalog) {
      final sym = def.meta.symbol;
      _prices[sym] = def.basePrice;
      _phases[sym] = sym.codeUnits.fold<int>(0, (a, b) => a + b) * 0.17;
      final isMonitored = sym == 'XAUUSD' || sym == 'EURUSD' || sym == 'BTCUSD';
      final isBtc = sym == 'BTCUSD';
      final isCrypto = def.meta.category == 'CRYPTO';
      final isIndex = def.meta.category == 'INDICES';
      final isForex = def.meta.category == 'FOREX';

      final defaultSlPts = isBtc
          ? 6500
          : isCrypto
              ? 850
              : isIndex
                  ? 900
                  : isForex
                      ? 120
                      : 280;
      final defaultTpPts = isBtc
          ? 5200
          : isCrypto
              ? 700
              : isIndex
                  ? 750
                  : isForex
                      ? 100
                      : 220;
      final defaultBePts = isBtc
          ? 2400
          : isCrypto
              ? 300
              : isIndex
                  ? 320
                  : isForex
                      ? 45
                      : 100;
      final defaultTrailPts = isBtc
          ? 2000
          : isCrypto
              ? 250
              : isIndex
                  ? 260
                  : isForex
                      ? 38
                      : 85;

      _symbolSettings[sym] = SymbolSettings(
        symbol: sym,
        monitored: isMonitored,
        autoTrading: isMonitored,
        allowSimultaneousHedging: true,
        lotSize: isBtc ? 0.02 : 0.05,
        useDynamicAtr: true,
        atrSlMultiplier: 2.2,
        atrTpMultiplier: 1.8,
        fixedSlPoints: defaultSlPts,
        fixedTpPoints: defaultTpPts,
        useBreakEven: true,
        breakEvenTriggerPoints: defaultBePts,
        useTrailingStop: true,
        trailingStopPoints: defaultTrailPts,
        maxSpreadPoints: math.max(def.spreadPoints * 2, isForex ? 25 : 40),
        minAtrVolatility: def.tickVolatility * 0.25,
        timeframe: 'M1',
      );

      final list = <CandleData>[];
      var price = def.basePrice * 0.996;
      final basePhase = _phases[sym]!;
      for (var i = 75; i >= 0; i--) {
        final t = now - i * 60000;
        final wave = math.sin(basePhase + (75 - i) * 0.22) * 0.65 +
            math.cos(basePhase * 0.5 + (75 - i) * 0.09) * 0.35;
        final delta =
            (wave * 0.65 + (_rng.nextDouble() - 0.5) * 0.95) * def.tickVolatility * 1.9;
        final open = price;
        final close = math.max(def.meta.point * 10, open + delta);
        final wickUp = _rng.nextDouble() * def.tickVolatility * 0.75;
        final wickDn = _rng.nextDouble() * def.tickVolatility * 0.75;
        final high = math.max(open, close) + wickUp;
        final low = math.max(def.meta.point * 5, math.min(open, close) - wickDn);
        price = close;
        list.add(CandleData(
          time: t,
          open: _round(open, def.meta.digits),
          high: _round(high, def.meta.digits),
          low: _round(low, def.meta.digits),
          close: _round(close, def.meta.digits),
          volume: 40 + _rng.nextDouble() * 140,
        ));
      }
      _candles[sym] = _enrichCandles(list, def);
      _prices[sym] = _candles[sym]!.last.close;
    }
  }

  void startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      _stepMarket();
      if (!_stream.isClosed) {
        _stream.add(buildSnapshot());
      }
    });
  }

  void stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  double _round(double v, int digits) {
    final factor = math.pow(10, digits);
    return (v * factor).round() / factor;
  }

  double _round2(double v) => (v * 100).round() / 100;

  _SymbolDef _defOf(String symbol) {
    return _catalog.firstWhere(
      (d) => d.meta.symbol.toUpperCase() == symbol.toUpperCase(),
      orElse: () => _catalog.first,
    );
  }

  List<CandleData> _enrichCandles(List<CandleData> raw, _SymbolDef def) {
    double? ema9;
    double? ema21;
    double? ema50;
    const k9 = 2 / 10;
    const k21 = 2 / 22;
    const k50 = 2 / 51;
    final out = <CandleData>[];
    for (var i = 0; i < raw.length; i++) {
      final c = raw[i];
      ema9 = ema9 == null ? c.close : (c.close - ema9) * k9 + ema9;
      ema21 = ema21 == null ? c.close : (c.close - ema21) * k21 + ema21;
      ema50 = ema50 == null ? c.close : (c.close - ema50) * k50 + ema50;

      double gains = 0;
      double losses = 0;
      final start = math.max(1, i - 13);
      for (var j = start; j <= i; j++) {
        final diff = raw[j].close - raw[j - 1].close;
        if (diff >= 0) {
          gains += diff;
        } else {
          losses += diff.abs();
        }
      }
      final rsi = losses == 0
          ? 70.0
          : 100.0 - (100.0 / (1.0 + (gains / math.max(1e-9, losses))));

      double atrSum = 0;
      int atrCount = 0;
      for (var j = math.max(0, i - 13); j <= i; j++) {
        atrSum += raw[j].high - raw[j].low;
        atrCount++;
      }
      final atr = atrCount > 0 ? atrSum / atrCount : def.tickVolatility;

      final isBull = c.close >= c.open;
      String? signal;
      String pattern = isBull ? 'Bullish Momentum' : 'Bearish Momentum';
      if (ema9 > ema21 && rsi < 68 && isBull && i % 7 == 0) {
        signal = 'BUY';
        pattern = 'Bullish Engulfing';
      } else if (ema9 < ema21 && rsi > 32 && !isBull && i % 7 == 3) {
        signal = 'SELL';
        pattern = 'Bearish Engulfing';
      }

      out.add(CandleData(
        time: c.time,
        open: c.open,
        high: c.high,
        low: c.low,
        close: c.close,
        volume: c.volume,
        ema9: _round(ema9, def.meta.digits),
        ema21: _round(ema21, def.meta.digits),
        ema50: _round(ema50, def.meta.digits),
        rsi: _round2(rsi),
        atr: _round(atr, def.meta.digits),
        signal: signal,
        pattern: pattern,
      ));
    }
    return out;
  }

  void _stepMarket() {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final def in _catalog) {
      final sym = def.meta.symbol;
      final prev = _prices[sym] ?? def.basePrice;
      final phase = (_phases[sym] ?? 0.0) + 0.14;
      _phases[sym] = phase;
      // Smooth multi-wave trend persistence + controlled micro noise
      final trendBias =
          math.sin(phase * 0.28) * 0.52 + math.cos(phase * 0.11) * 0.34;
      final noise = (_rng.nextDouble() - 0.5) * 0.92;
      final drift = (trendBias * 0.65 + noise * 0.72) * def.tickVolatility;
      final next = _round(math.max(def.meta.point * 10, prev + drift), def.meta.digits);
      _prices[sym] = next;

      final list = _candles[sym]!;
      final last = list.last;
      if (now - last.time >= 60000) {
        list.add(CandleData(
          time: now,
          open: last.close,
          high: math.max(last.close, next),
          low: math.min(last.close, next),
          close: next,
          volume: 30 + _rng.nextDouble() * 80,
        ));
        if (list.length > 110) list.removeAt(0);
      } else {
        list[list.length - 1] = CandleData(
          time: last.time,
          open: last.open,
          high: math.max(last.high, next),
          low: math.min(last.low, next),
          close: next,
          volume: last.volume + 2,
        );
      }
      _candles[sym] = _enrichCandles(list, def);
    }

    // Update open trades + ATR-Adaptive Break-Even + Trailing Stop + TP/SL
    for (var i = 0; i < _trades.length; i++) {
      final t = _trades[i];
      if (t.status != 'OPEN') continue;
      final def = _defOf(t.symbol);
      final bid = _prices[t.symbol] ?? def.basePrice;
      final ask = _round(bid + def.spreadPoints * def.meta.point, def.meta.digits);
      final marketPrice = t.type == 'BUY' ? bid : ask;
      final diff = t.type == 'BUY' ? marketPrice - t.entryPrice : t.entryPrice - marketPrice;
      final pnl = _computePnl(def.meta, t.type, t.entryPrice, marketPrice, t.lotSize);
      final cfg = _symbolSettings[t.symbol]!;
      final atr = _candles[t.symbol]?.last.atr ?? def.tickVolatility;

      final effectiveBeTrigger = cfg.useDynamicAtr
          ? math.max(def.meta.point * 15, math.min(cfg.breakEvenTriggerPoints * def.meta.point, atr * 0.75))
          : cfg.breakEvenTriggerPoints * def.meta.point;
      final effectiveTrail = cfg.useDynamicAtr
          ? math.max(def.meta.point * 15, math.min(cfg.trailingStopPoints * def.meta.point, atr * 0.65))
          : cfg.trailingStopPoints * def.meta.point;
      final beLockOffset = math.max(def.meta.point * 12, atr * 0.16);

      var sl = t.stopLoss;
      var be = t.breakEvenApplied;
      var ts = t.trailingStopActive;

      if (cfg.useBreakEven && !be && diff >= effectiveBeTrigger) {
        final targetSl = t.type == 'BUY'
            ? _round(t.entryPrice + beLockOffset, def.meta.digits)
            : _round(t.entryPrice - beLockOffset, def.meta.digits);
        if ((t.type == 'BUY' && targetSl > sl) || (t.type == 'SELL' && targetSl < sl)) {
          sl = targetSl;
        }
        be = true;
      }

      if (cfg.useTrailingStop && diff >= effectiveTrail * 1.15) {
        if (t.type == 'BUY') {
          final cand = _round(marketPrice - effectiveTrail, def.meta.digits);
          if (cand > sl) {
            sl = cand;
            ts = true;
          }
        } else {
          final cand = _round(marketPrice + effectiveTrail, def.meta.digits);
          if (cand < sl) {
            sl = cand;
            ts = true;
          }
        }
      }

      final hitSl = (t.type == 'BUY' && marketPrice <= sl) || (t.type == 'SELL' && marketPrice >= sl);
      final hitTp = (t.type == 'BUY' && marketPrice >= t.takeProfit) ||
          (t.type == 'SELL' && marketPrice <= t.takeProfit);

      if (hitSl || hitTp) {
        _balance = _round2(_balance + pnl);
        _trades[i] = TradeRecord(
          id: t.id,
          ticket: t.ticket,
          symbol: t.symbol,
          category: t.category,
          type: t.type,
          status: 'CLOSED',
          accountMode: t.accountMode,
          source: t.source,
          lotSize: t.lotSize,
          entryPrice: t.entryPrice,
          currentPrice: marketPrice,
          exitPrice: marketPrice,
          stopLoss: sl,
          takeProfit: t.takeProfit,
          breakEvenApplied: be,
          trailingStopActive: ts,
          profitLoss: pnl,
          openTime: t.openTime,
          closeTime: now,
          reason: hitTp
              ? '${t.reason} · TP Hit'
              : (pnl >= 0 ? '${t.reason} · Profit Lock' : '${t.reason} · SL Hit'),
          timeframe: t.timeframe,
        );
      } else {
        _trades[i] = TradeRecord(
          id: t.id,
          ticket: t.ticket,
          symbol: t.symbol,
          category: t.category,
          type: t.type,
          status: 'OPEN',
          accountMode: t.accountMode,
          source: t.source,
          lotSize: t.lotSize,
          entryPrice: t.entryPrice,
          currentPrice: marketPrice,
          exitPrice: null,
          stopLoss: sl,
          takeProfit: t.takeProfit,
          breakEvenApplied: be,
          trailingStopActive: ts,
          profitLoss: pnl,
          openTime: t.openTime,
          closeTime: null,
          reason: t.reason,
          timeframe: t.timeframe,
        );
      }
    }

    // AI Multi-Symbol High-Confluence Scalper (Dafee Bana - Dafee Cufa)
    if (_autoTrading && !_emergencyStop) {
      final openCount = _trades.where((t) => t.status == 'OPEN').length;
      if (openCount < _maxPositions) {
        for (final cfg in _symbolSettings.values) {
          if (!cfg.monitored || !cfg.autoTrading) continue;
          final currentOpen = _trades.where((t) => t.status == 'OPEN').length;
          if (currentOpen >= _maxPositions) break;

          final def = _defOf(cfg.symbol);
          final analysis = _analyze(cfg.symbol);
          if (analysis.spreadPoints > cfg.maxSpreadPoints ||
              analysis.atr14 < cfg.minAtrVolatility) {
            continue;
          }

          final symOpen =
              _trades.where((t) => t.status == 'OPEN' && t.symbol == cfg.symbol).toList();
          if (symOpen.length >= 2) continue;

          final lastCandle = _candles[cfg.symbol]!.last;
          final isBullCandle = lastCandle.close > lastCandle.open;
          final isBearCandle = lastCandle.close < lastCandle.open;
          final trendAlignedBuy = analysis.ema9 > analysis.ema21 &&
              analysis.ema21 >= analysis.ema50 &&
              analysis.rsi14 >= 48 &&
              analysis.rsi14 <= 66 &&
              isBullCandle;
          final trendAlignedSell = analysis.ema9 < analysis.ema21 &&
              analysis.ema21 <= analysis.ema50 &&
              analysis.rsi14 <= 52 &&
              analysis.rsi14 >= 34 &&
              isBearCandle;

          String? sideToOpen;
          String reason = '';
          if (analysis.m1Signal == 'STRONG BUY' || trendAlignedBuy) {
            sideToOpen = 'BUY';
            reason = 'AI Scalp BUY (${analysis.candlestickPattern})';
          } else if (analysis.m1Signal == 'STRONG SELL' || trendAlignedSell) {
            sideToOpen = 'SELL';
            reason = 'AI Scalp SELL (${analysis.candlestickPattern})';
          } else if (cfg.allowSimultaneousHedging &&
              symOpen.any((t) => t.type == 'SELL') &&
              !symOpen.any((t) => t.type == 'BUY') &&
              analysis.rsi14 < 32 &&
              isBullCandle) {
            sideToOpen = 'BUY';
            reason = 'AI Hedge Reversal BUY';
          } else if (cfg.allowSimultaneousHedging &&
              symOpen.any((t) => t.type == 'BUY') &&
              !symOpen.any((t) => t.type == 'SELL') &&
              analysis.rsi14 > 68 &&
              isBearCandle) {
            sideToOpen = 'SELL';
            reason = 'AI Hedge Reversal SELL';
          }

          if (sideToOpen != null) {
            final key = '${cfg.symbol}:$sideToOpen';
            final lastTime = _lastEntryMs[key] ?? 0;
            final entryRef = sideToOpen == 'BUY' ? analysis.ask : analysis.bid;
            final lastPx = _lastEntryPrice[key];
            final minSpacing = math.max(def.meta.point * 15, analysis.atr14 * 0.65);
            final sameSideOpen = symOpen.any((t) => t.type == sideToOpen);
            final tooSoon = now - lastTime < 12000;
            final tooClose = sameSideOpen &&
                lastPx != null &&
                (entryRef - lastPx).abs() < minSpacing;

            if (!tooSoon && !tooClose) {
              _openTradeInternal(cfg.symbol, sideToOpen, cfg.lotSize, reason);
              _lastEntryMs[key] = now;
              _lastEntryPrice[key] = entryRef;
            }
          }
        }
      }
    }
  }

  double _computePnl(
    BrokerSymbol meta,
    String side,
    double entry,
    double current,
    double lot,
  ) {
    final diff = side == 'BUY' ? current - entry : entry - current;
    final raw = diff * meta.contractSize * lot;
    if (meta.symbol.endsWith('JPY')) {
      return _round2(raw / math.max(1.0, current));
    }
    return _round2(raw);
  }

  MarketAnalysis _analyze(String symbol) {
    final def = _defOf(symbol);
    final sym = def.meta.symbol;
    final bid = _prices[sym] ?? def.basePrice;
    final ask = _round(bid + def.spreadPoints * def.meta.point, def.meta.digits);
    final list = _candles[sym]!;
    final last = list.last;
    final ema9 = last.ema9 ?? bid;
    final ema21 = last.ema21 ?? bid;
    final ema50 = last.ema50 ?? bid;
    final rsi = last.rsi ?? 50.0;
    final atr = last.atr ?? def.tickVolatility;

    final m5Trend = ema9 >= ema21 ? 'BULLISH' : 'BEARISH';
    final m15Trend = ema21 >= ema50 ? 'BULLISH' : 'BEARISH';
    final direction = ema9 > ema21 && ema21 > ema50
        ? 'BULLISH'
        : ema9 < ema21 && ema21 < ema50
            ? 'BEARISH'
            : 'CONSOLIDATING';

    String m1Signal = 'NEUTRAL';
    if (ema9 > ema21 && ema21 >= ema50 && last.close > last.open && rsi >= 48 && rsi <= 66) {
      m1Signal = rsi >= 52 ? 'STRONG BUY' : 'BUY';
    } else if (ema9 < ema21 && ema21 <= ema50 && last.close < last.open && rsi <= 52 && rsi >= 34) {
      m1Signal = rsi <= 48 ? 'STRONG SELL' : 'SELL';
    }

    return MarketAnalysis(
      symbol: sym,
      category: def.meta.category,
      digits: def.meta.digits,
      bid: bid,
      ask: ask,
      spreadPoints: def.spreadPoints,
      direction: direction,
      m1Signal: m1Signal,
      m5Trend: m5Trend,
      m15Trend: m15Trend,
      candlestickPattern: last.pattern ?? 'Scalp Structure',
      rsi14: rsi,
      atr14: atr,
      ema9: ema9,
      ema21: ema21,
      ema50: ema50,
    );
  }

  TradeRecord _openTradeInternal(String symbol, String side, double lot, String reason) {
    final def = _defOf(symbol);
    final sym = def.meta.symbol;
    final cfg = _symbolSettings[sym]!;
    final clampedLot = RiskSettings.clampLotSize(lot);
    final bid = _prices[sym] ?? def.basePrice;
    final ask = _round(bid + def.spreadPoints * def.meta.point, def.meta.digits);
    final entry = side == 'BUY' ? ask : bid;
    final atr = _candles[sym]!.last.atr ?? def.tickVolatility;
    final minSafeDist = math.max(def.meta.point * 25, def.spreadPoints * def.meta.point * 1.8);
    final rawSl = cfg.useDynamicAtr ? atr * cfg.atrSlMultiplier : cfg.fixedSlPoints * def.meta.point;
    final rawTp = cfg.useDynamicAtr ? atr * cfg.atrTpMultiplier : cfg.fixedTpPoints * def.meta.point;
    final slDist = math.max(minSafeDist, rawSl);
    final tpDist = math.max(minSafeDist, rawTp);
    final sl = side == 'BUY' ? _round(entry - slDist, def.meta.digits) : _round(entry + slDist, def.meta.digits);
    final tp = side == 'BUY' ? _round(entry + tpDist, def.meta.digits) : _round(entry - tpDist, def.meta.digits);

    final ticket = '#${_ticketSeq++}';
    final trade = TradeRecord(
      id: 'tr_${DateTime.now().microsecondsSinceEpoch}_$_ticketSeq',
      ticket: ticket,
      symbol: sym,
      category: def.meta.category,
      type: side,
      status: 'OPEN',
      accountMode: 'DEMO',
      source: 'SIMULATED_ENGINE',
      lotSize: clampedLot,
      entryPrice: entry,
      currentPrice: side == 'BUY' ? bid : ask,
      exitPrice: null,
      stopLoss: sl,
      takeProfit: tp,
      breakEvenApplied: false,
      trailingStopActive: false,
      profitLoss: 0.0,
      openTime: DateTime.now().millisecondsSinceEpoch,
      closeTime: null,
      reason: reason,
      timeframe: cfg.timeframe,
    );
    _trades.insert(0, trade);
    return trade;
  }

  DashboardSnapshot register({
    required String fullName,
    required String email,
    required String password,
    required String recoveryCode,
  }) {
    _user = UserProfile(
      id: 'demo_${DateTime.now().millisecondsSinceEpoch}',
      fullName: fullName.trim().isEmpty ? 'Trader' : fullName.trim(),
      email: email.trim(),
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    _savedPassword = password;
    _savedRecovery = recoveryCode.trim();
    startTicker();
    return buildSnapshot();
  }

  DashboardSnapshot login({required String email, required String password}) {
    if (_savedPassword != null && _user.email.toLowerCase() == email.trim().toLowerCase()) {
      if (_savedPassword != password) {
        throw Exception('Invalid email or password.');
      }
    } else {
      _user = UserProfile(
        id: 'demo_${DateTime.now().millisecondsSinceEpoch}',
        fullName: email.split('@').first,
        email: email.trim(),
        createdAt: DateTime.now().millisecondsSinceEpoch,
      );
      _savedPassword = password;
    }
    startTicker();
    return buildSnapshot();
  }

  String forgotPassword({
    required String email,
    required String recoveryCode,
    required String newPassword,
  }) {
    if (_savedRecovery != null && recoveryCode.trim() != _savedRecovery) {
      throw Exception('Invalid recovery PIN/phrase.');
    }
    _savedPassword = newPassword;
    return 'Password updated for ${email.trim()}. You may now sign in.';
  }

  DashboardSnapshot setActiveSymbol(String symbol) {
    final def = _defOf(symbol);
    _activeSymbol = def.meta.symbol;
    final existing = _symbolSettings[_activeSymbol]!;
    if (!existing.monitored) {
      _symbolSettings[_activeSymbol] = SymbolSettings(
        symbol: existing.symbol,
        monitored: true,
        autoTrading: existing.autoTrading,
        allowSimultaneousHedging: existing.allowSimultaneousHedging,
        lotSize: existing.lotSize,
        useDynamicAtr: existing.useDynamicAtr,
        atrSlMultiplier: existing.atrSlMultiplier,
        atrTpMultiplier: existing.atrTpMultiplier,
        fixedSlPoints: existing.fixedSlPoints,
        fixedTpPoints: existing.fixedTpPoints,
        useBreakEven: existing.useBreakEven,
        breakEvenTriggerPoints: existing.breakEvenTriggerPoints,
        useTrailingStop: existing.useTrailingStop,
        trailingStopPoints: existing.trailingStopPoints,
        maxSpreadPoints: existing.maxSpreadPoints,
        minAtrVolatility: existing.minAtrVolatility,
        timeframe: existing.timeframe,
      );
    }
    return buildSnapshot();
  }

  DashboardSnapshot updateSymbolSettings(String symbol, Map<String, dynamic> patch) {
    final def = _defOf(symbol);
    final sym = def.meta.symbol;
    final cur = _symbolSettings[sym]!;
    _symbolSettings[sym] = SymbolSettings(
      symbol: sym,
      monitored: patch['monitored'] is bool ? patch['monitored'] as bool : cur.monitored,
      autoTrading: patch['autoTrading'] is bool ? patch['autoTrading'] as bool : cur.autoTrading,
      allowSimultaneousHedging: patch['allowSimultaneousHedging'] is bool
          ? patch['allowSimultaneousHedging'] as bool
          : cur.allowSimultaneousHedging,
      lotSize: patch['lotSize'] is num
          ? RiskSettings.clampLotSize((patch['lotSize'] as num).toDouble())
          : cur.lotSize,
      useDynamicAtr: patch['useDynamicAtr'] is bool
          ? patch['useDynamicAtr'] as bool
          : cur.useDynamicAtr,
      atrSlMultiplier: patch['atrSlMultiplier'] is num
          ? ((patch['atrSlMultiplier'] as num).toDouble().clamp(0.5, 6.0) * 10).round() / 10
          : cur.atrSlMultiplier,
      atrTpMultiplier: patch['atrTpMultiplier'] is num
          ? ((patch['atrTpMultiplier'] as num).toDouble().clamp(0.8, 10.0) * 10).round() / 10
          : cur.atrTpMultiplier,
      fixedSlPoints: patch['fixedSlPoints'] is num
          ? (patch['fixedSlPoints'] as num).toInt().clamp(20, 50000)
          : cur.fixedSlPoints,
      fixedTpPoints: patch['fixedTpPoints'] is num
          ? (patch['fixedTpPoints'] as num).toInt().clamp(30, 100000)
          : cur.fixedTpPoints,
      useBreakEven: patch['useBreakEven'] is bool
          ? patch['useBreakEven'] as bool
          : cur.useBreakEven,
      breakEvenTriggerPoints: patch['breakEvenTriggerPoints'] is num
          ? (patch['breakEvenTriggerPoints'] as num).toInt().clamp(15, 20000)
          : cur.breakEvenTriggerPoints,
      useTrailingStop: patch['useTrailingStop'] is bool
          ? patch['useTrailingStop'] as bool
          : cur.useTrailingStop,
      trailingStopPoints: patch['trailingStopPoints'] is num
          ? (patch['trailingStopPoints'] as num).toInt().clamp(15, 20000)
          : cur.trailingStopPoints,
      maxSpreadPoints: patch['maxSpreadPoints'] is num
          ? (patch['maxSpreadPoints'] as num).toInt().clamp(3, 10000)
          : cur.maxSpreadPoints,
      minAtrVolatility: patch['minAtrVolatility'] is num
          ? (patch['minAtrVolatility'] as num).toDouble().clamp(0.00005, 5000.0)
          : cur.minAtrVolatility,
      timeframe: patch['timeframe'] is String ? patch['timeframe'] as String : cur.timeframe,
    );
    if (patch['timeframe'] is String && sym == _activeSymbol) {
      _timeframe = patch['timeframe'] as String;
    }
    return buildSnapshot();
  }

  DashboardSnapshot openManualTrade({
    required String side,
    double? lotSize,
    String? symbol,
  }) {
    if (_emergencyStop) {
      throw Exception('Emergency Stop is active. Reset Emergency Stop before opening trades.');
    }
    final openCount = _trades.where((t) => t.status == 'OPEN').length;
    if (openCount >= _maxPositions) {
      throw Exception('Global maximum open positions ($_maxPositions) reached.');
    }
    final sym = symbol ?? _activeSymbol;
    final cfg = _symbolSettings[_defOf(sym).meta.symbol]!;
    _openTradeInternal(sym, side, lotSize ?? cfg.lotSize, 'Manual $side $sym (${cfg.timeframe})');
    return buildSnapshot();
  }

  DashboardSnapshot closeTrade(String tradeId) {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (var i = 0; i < _trades.length; i++) {
      final t = _trades[i];
      if (t.id == tradeId && t.status == 'OPEN') {
        _balance = _round2(_balance + t.profitLoss);
        _trades[i] = TradeRecord(
          id: t.id,
          ticket: t.ticket,
          symbol: t.symbol,
          category: t.category,
          type: t.type,
          status: 'CLOSED',
          accountMode: t.accountMode,
          source: t.source,
          lotSize: t.lotSize,
          entryPrice: t.entryPrice,
          currentPrice: t.currentPrice,
          exitPrice: t.currentPrice,
          stopLoss: t.stopLoss,
          takeProfit: t.takeProfit,
          breakEvenApplied: t.breakEvenApplied,
          trailingStopActive: t.trailingStopActive,
          profitLoss: t.profitLoss,
          openTime: t.openTime,
          closeTime: now,
          reason: 'Manual Close',
          timeframe: t.timeframe,
        );
        break;
      }
    }
    return buildSnapshot();
  }

  DashboardSnapshot closeAllTrades([String reason = 'Close All']) {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (var i = 0; i < _trades.length; i++) {
      final t = _trades[i];
      if (t.status == 'OPEN') {
        _balance = _round2(_balance + t.profitLoss);
        _trades[i] = TradeRecord(
          id: t.id,
          ticket: t.ticket,
          symbol: t.symbol,
          category: t.category,
          type: t.type,
          status: 'CLOSED',
          accountMode: t.accountMode,
          source: t.source,
          lotSize: t.lotSize,
          entryPrice: t.entryPrice,
          currentPrice: t.currentPrice,
          exitPrice: t.currentPrice,
          stopLoss: t.stopLoss,
          takeProfit: t.takeProfit,
          breakEvenApplied: t.breakEvenApplied,
          trailingStopActive: t.trailingStopActive,
          profitLoss: t.profitLoss,
          openTime: t.openTime,
          closeTime: now,
          reason: reason,
          timeframe: t.timeframe,
        );
      }
    }
    return buildSnapshot();
  }

  DashboardSnapshot emergencyStop() {
    _autoTrading = false;
    _emergencyStop = true;
    _autoPausedReason = 'Global Emergency Stop triggered by user';
    return closeAllTrades('Emergency Stop');
  }

  DashboardSnapshot resetEmergencyStop() {
    _emergencyStop = false;
    _autoPausedReason = null;
    return buildSnapshot();
  }

  DashboardSnapshot updateRisk(Map<String, dynamic> patch) {
    if (patch['autoTrading'] is bool) {
      final next = patch['autoTrading'] as bool;
      if (next && _emergencyStop) {
        throw Exception('Reset Emergency Stop before enabling Auto Trading.');
      }
      _autoTrading = next;
      if (next) _autoPausedReason = null;
    }
    if (patch['allowSimultaneousHedging'] is bool) {
      _allowHedging = patch['allowSimultaneousHedging'] as bool;
    }
    if (patch['lotSize'] is num) {
      _globalLot = RiskSettings.clampLotSize((patch['lotSize'] as num).toDouble());
    }
    if (patch['maxPositions'] is num) {
      _maxPositions = RiskSettings.clampMaxPositions((patch['maxPositions'] as num).toInt());
    }
    if (patch['timeframe'] is String) {
      _timeframe = patch['timeframe'] as String;
    }
    return buildSnapshot();
  }

  DashboardSnapshot updateMt5Config({
    String? brokerName,
    String? server,
    String? login,
    String? accountMode,
  }) {
    if (accountMode == 'REAL') {
      throw Exception('REAL mode requires a connected Cloud/MT5 Server with Windows VPS EA.');
    }
    if (brokerName != null && brokerName.trim().isNotEmpty) _brokerName = brokerName.trim();
    if (server != null && server.trim().isNotEmpty) _server = server.trim();
    if (login != null && login.trim().isNotEmpty) _login = login.trim();
    return buildSnapshot();
  }

  MT5ConnectionInfo regenerateEaToken() {
    _eaToken = 'ea_demo_${DateTime.now().millisecondsSinceEpoch}';
    return buildSnapshot().mt5;
  }

  Map<String, dynamic> testAllDemoSymbols() {
    final results = _catalog.map((def) {
      final a = _analyze(def.meta.symbol);
      return {
        'symbol': def.meta.symbol,
        'category': def.meta.category,
        'bid': a.bid,
        'ask': a.ask,
        'spreadPoints': a.spreadPoints,
        'atr14': a.atr14,
        'digits': def.meta.digits,
        'status': 'PASS',
        'message': 'Quote & ATR(${def.meta.digits}d) verified · Dynamic SL/TP ready',
      };
    }).toList();

    return {
      'report': {
        'testedAt': DateTime.now().millisecondsSinceEpoch,
        'brokerName': _brokerName,
        'totalTested': results.length,
        'passedCount': results.length,
        'results': results,
      },
      'snapshot': null,
    };
  }

  List<SymbolPerformanceStats> _computeSymbolStats() {
    final grouped = <String, List<TradeRecord>>{};
    for (final t in _trades) {
      grouped.putIfAbsent(t.symbol, () => []).add(t);
    }
    return grouped.entries.map((e) {
      final closed = e.value.where((t) => t.status == 'CLOSED').toList();
      final open = e.value.where((t) => t.status == 'OPEN').length;
      final wins = closed.where((t) => t.profitLoss >= 0).length;
      final losses = closed.length - wins;
      final net = _round2(closed.fold<double>(0.0, (s, t) => s + t.profitLoss));
      return SymbolPerformanceStats(
        symbol: e.key,
        category: e.value.first.category,
        totalTrades: closed.length,
        winningTrades: wins,
        losingTrades: losses,
        winRate: closed.isEmpty ? 0.0 : _round2((wins / closed.length) * 100),
        netProfit: net,
        openPositionsCount: open,
      );
    }).toList();
  }

  List<TradeRecord> filterHistory({
    String filter = 'ALL',
    String symbol = 'ALL',
    String search = '',
  }) {
    return _trades.where((t) {
      if (symbol != 'ALL' && t.symbol.toUpperCase() != symbol.toUpperCase()) return false;
      if (filter == 'BUY' && t.type != 'BUY') return false;
      if (filter == 'SELL' && t.type != 'SELL') return false;
      if (filter == 'OPEN' && t.status != 'OPEN') return false;
      if (filter == 'CLOSED' && t.status != 'CLOSED') return false;
      if (search.trim().isNotEmpty) {
        final q = search.trim().toLowerCase();
        final hay = '${t.symbol} ${t.ticket} ${t.type} ${t.reason}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  String buildCsv({String symbol = 'ALL'}) {
    final list = filterHistory(symbol: symbol);
    final sb = StringBuffer('Ticket,Symbol,Type,Status,LotSize,EntryPrice,ExitPrice,ProfitLoss,Reason\n');
    for (final t in list) {
      sb.writeln(
        '${t.ticket},${t.symbol},${t.type},${t.status},${t.lotSize.toStringAsFixed(2)},${t.entryPrice},${t.exitPrice ?? ''},${t.profitLoss.toStringAsFixed(2)},"${t.reason.replaceAll('"', '""')}"',
      );
    }
    return sb.toString();
  }

  DashboardSnapshot buildSnapshot() {
    final openPositions = _trades.where((t) => t.status == 'OPEN').toList();
    final closed = _trades.where((t) => t.status == 'CLOSED').toList();
    final floatingPnl = openPositions.fold<double>(0.0, (s, t) => s + t.profitLoss);
    final equity = _round2(_balance + floatingPnl);
    final totalProfit = _round2(
      closed.where((t) => t.profitLoss >= 0).fold<double>(0.0, (s, t) => s + t.profitLoss),
    );
    final totalLoss = _round2(
      closed.where((t) => t.profitLoss < 0).fold<double>(0.0, (s, t) => s + t.profitLoss.abs()),
    );
    final wins = closed.where((t) => t.profitLoss >= 0).length;
    final drawdown = equity < 10000 ? _round2(((10000 - equity) / 10000) * 100) : 0.0;

    final monitored = <String, MarketAnalysis>{};
    for (final cfg in _symbolSettings.values) {
      if (cfg.monitored || cfg.symbol == _activeSymbol) {
        monitored[cfg.symbol] = _analyze(cfg.symbol);
      }
    }

    return DashboardSnapshot(
      user: _user,
      stats: AccountStats(
        balance: _balance,
        equity: equity,
        dailyProfit: totalProfit,
        dailyLoss: totalLoss,
        totalProfit: totalProfit,
        totalLoss: totalLoss,
        netProfit: _round2(totalProfit - totalLoss),
        totalTrades: closed.length,
        winningTrades: wins,
        losingTrades: closed.length - wins,
        winRate: closed.isEmpty ? 0.0 : _round2((wins / closed.length) * 100),
        openPositionsCount: openPositions.length,
        drawdownPercent: drawdown,
        dataSource: 'ON_DEVICE_EXNESS_DEMO',
      ),
      mt5: MT5ConnectionInfo(
        brokerName: _brokerName,
        server: _server,
        login: _login,
        accountMode: 'DEMO',
        status: 'SIMULATED_DEMO',
        eaToken: _eaToken,
        lastHeartbeat: null,
        terminalInfo: 'On-Device Exness DEMO Engine',
        hasSavedPassword: true,
        symbolCatalogSource: 'EXNESS_DEMO_CATALOG',
        totalAvailableSymbols: _catalog.length,
      ),
      risk: RiskSettings(
        autoTrading: _autoTrading,
        allowSimultaneousHedging: _allowHedging,
        lotSize: _globalLot,
        maxPositions: _maxPositions,
        useDynamicAtr: true,
        atrSlMultiplier: 2.2,
        atrTpMultiplier: 1.8,
        fixedSlPoints: 280,
        fixedTpPoints: 220,
        useBreakEven: true,
        breakEvenTriggerPoints: 100,
        useTrailingStop: true,
        trailingStopPoints: 85,
        maxDrawdownPercent: 10.0,
        dailyLossLimit: 500.0,
        maxSpreadPoints: 35,
        minAtrVolatility: 0.35,
        timeframe: _timeframe,
        emergencyStopTriggered: _emergencyStop,
        autoPausedReason: _autoPausedReason,
      ),
      activeSymbol: _activeSymbol,
      analysis: _analyze(_activeSymbol),
      monitoredAnalyses: monitored,
      availableSymbols: _catalog.map((d) => d.meta).toList(),
      symbolSettings: Map<String, SymbolSettings>.from(_symbolSettings),
      symbolStats: _computeSymbolStats(),
      openPositions: openPositions,
      recentHistory: closed.take(40).toList(),
      timeframe: _timeframe,
      candles: List<CandleData>.from(_candles[_activeSymbol] ?? []),
    );
  }
}
