const List<String> allTimeframes = [
  'M1',
  'M5',
  'M15',
  'M30',
  'H1',
  'H4',
  'D1',
  'W1',
  'MN1',
];

const List<String> allAssetCategories = [
  'ALL',
  'FOREX',
  'METALS',
  'CRYPTO',
  'COMMODITIES',
  'INDICES',
  'OTHER',
];

class UserProfile {
  final String id;
  final String fullName;
  final String email;
  final int createdAt;

  const UserProfile({
    required this.id,
    required this.fullName,
    required this.email,
    required this.createdAt,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: (json['id'] ?? '').toString(),
      fullName: (json['fullName'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
    );
  }
}

class BrokerSymbol {
  final String symbol;
  final String description;
  final String category;
  final int digits;
  final double point;
  final double contractSize;
  final double minLot;
  final double maxLot;
  final String source;
  final bool available;

  const BrokerSymbol({
    required this.symbol,
    required this.description,
    required this.category,
    required this.digits,
    required this.point,
    required this.contractSize,
    required this.minLot,
    required this.maxLot,
    required this.source,
    required this.available,
  });

  factory BrokerSymbol.fromJson(Map<String, dynamic> json) {
    return BrokerSymbol(
      symbol: (json['symbol'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      category: (json['category'] ?? 'OTHER').toString(),
      digits: (json['digits'] as num?)?.toInt() ?? 2,
      point: (json['point'] as num?)?.toDouble() ?? 0.01,
      contractSize: (json['contractSize'] as num?)?.toDouble() ?? 100.0,
      minLot: (json['minLot'] as num?)?.toDouble() ?? 0.01,
      maxLot: (json['maxLot'] as num?)?.toDouble() ?? 5.0,
      source: (json['source'] ?? 'EXNESS_DEMO_CATALOG').toString(),
      available: json['available'] != false,
    );
  }
}

class SymbolSettings {
  final String symbol;
  final bool monitored;
  final bool autoTrading;
  final bool allowSimultaneousHedging;
  final double lotSize;
  final bool useDynamicAtr;
  final double atrSlMultiplier;
  final double atrTpMultiplier;
  final int fixedSlPoints;
  final int fixedTpPoints;
  final bool useBreakEven;
  final int breakEvenTriggerPoints;
  final bool useTrailingStop;
  final int trailingStopPoints;
  final int maxSpreadPoints;
  final double minAtrVolatility;
  final String timeframe;

  const SymbolSettings({
    required this.symbol,
    required this.monitored,
    required this.autoTrading,
    required this.allowSimultaneousHedging,
    required this.lotSize,
    required this.useDynamicAtr,
    required this.atrSlMultiplier,
    required this.atrTpMultiplier,
    required this.fixedSlPoints,
    required this.fixedTpPoints,
    required this.useBreakEven,
    required this.breakEvenTriggerPoints,
    required this.useTrailingStop,
    required this.trailingStopPoints,
    required this.maxSpreadPoints,
    required this.minAtrVolatility,
    required this.timeframe,
  });

  factory SymbolSettings.fromJson(Map<String, dynamic> json) {
    return SymbolSettings(
      symbol: (json['symbol'] ?? 'XAUUSD').toString(),
      monitored: json['monitored'] == true,
      autoTrading: json['autoTrading'] == true,
      allowSimultaneousHedging: json['allowSimultaneousHedging'] != false,
      lotSize: RiskSettings.clampLotSize((json['lotSize'] as num?)?.toDouble() ?? 0.01),
      useDynamicAtr: json['useDynamicAtr'] != false,
      atrSlMultiplier: (json['atrSlMultiplier'] as num?)?.toDouble() ?? 1.5,
      atrTpMultiplier: (json['atrTpMultiplier'] as num?)?.toDouble() ?? 2.4,
      fixedSlPoints: (json['fixedSlPoints'] as num?)?.toInt() ?? 250,
      fixedTpPoints: (json['fixedTpPoints'] as num?)?.toInt() ?? 400,
      useBreakEven: json['useBreakEven'] != false,
      breakEvenTriggerPoints: (json['breakEvenTriggerPoints'] as num?)?.toInt() ?? 150,
      useTrailingStop: json['useTrailingStop'] != false,
      trailingStopPoints: (json['trailingStopPoints'] as num?)?.toInt() ?? 120,
      maxSpreadPoints: (json['maxSpreadPoints'] as num?)?.toInt() ?? 35,
      minAtrVolatility: (json['minAtrVolatility'] as num?)?.toDouble() ?? 0.35,
      timeframe: (json['timeframe'] ?? 'M1').toString(),
    );
  }
}

class SymbolPerformanceStats {
  final String symbol;
  final String category;
  final int totalTrades;
  final int winningTrades;
  final int losingTrades;
  final double winRate;
  final double netProfit;
  final int openPositionsCount;

  const SymbolPerformanceStats({
    required this.symbol,
    required this.category,
    required this.totalTrades,
    required this.winningTrades,
    required this.losingTrades,
    required this.winRate,
    required this.netProfit,
    required this.openPositionsCount,
  });

  factory SymbolPerformanceStats.fromJson(Map<String, dynamic> json) {
    return SymbolPerformanceStats(
      symbol: (json['symbol'] ?? '').toString(),
      category: (json['category'] ?? 'OTHER').toString(),
      totalTrades: (json['totalTrades'] as num?)?.toInt() ?? 0,
      winningTrades: (json['winningTrades'] as num?)?.toInt() ?? 0,
      losingTrades: (json['losingTrades'] as num?)?.toInt() ?? 0,
      winRate: (json['winRate'] as num?)?.toDouble() ?? 0.0,
      netProfit: (json['netProfit'] as num?)?.toDouble() ?? 0.0,
      openPositionsCount: (json['openPositionsCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class CandleData {
  final int time;
  final double open;
  final double high;
  final double low;
  final double close;
  final double volume;
  final double? ema9;
  final double? ema21;
  final double? ema50;
  final double? rsi;
  final double? atr;
  final String? signal;
  final String? pattern;

  const CandleData({
    required this.time,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    required this.volume,
    this.ema9,
    this.ema21,
    this.ema50,
    this.rsi,
    this.atr,
    this.signal,
    this.pattern,
  });

  factory CandleData.fromJson(Map<String, dynamic> json) {
    return CandleData(
      time: (json['time'] as num).toInt(),
      open: (json['open'] as num).toDouble(),
      high: (json['high'] as num).toDouble(),
      low: (json['low'] as num).toDouble(),
      close: (json['close'] as num).toDouble(),
      volume: (json['volume'] as num?)?.toDouble() ?? 0,
      ema9: (json['ema9'] as num?)?.toDouble(),
      ema21: (json['ema21'] as num?)?.toDouble(),
      ema50: (json['ema50'] as num?)?.toDouble(),
      rsi: (json['rsi'] as num?)?.toDouble(),
      atr: (json['atr'] as num?)?.toDouble(),
      signal: json['signal'] as String?,
      pattern: json['pattern'] as String?,
    );
  }
}

class TradeRecord {
  final String id;
  final String ticket;
  final String symbol;
  final String category;
  final String type;
  final String status;
  final String accountMode;
  final String source;
  final double lotSize;
  final double entryPrice;
  final double currentPrice;
  final double? exitPrice;
  final double stopLoss;
  final double takeProfit;
  final bool breakEvenApplied;
  final bool trailingStopActive;
  final double profitLoss;
  final int openTime;
  final int? closeTime;
  final String reason;
  final String timeframe;

  const TradeRecord({
    required this.id,
    required this.ticket,
    required this.symbol,
    required this.category,
    required this.type,
    required this.status,
    required this.accountMode,
    required this.source,
    required this.lotSize,
    required this.entryPrice,
    required this.currentPrice,
    this.exitPrice,
    required this.stopLoss,
    required this.takeProfit,
    required this.breakEvenApplied,
    required this.trailingStopActive,
    required this.profitLoss,
    required this.openTime,
    this.closeTime,
    required this.reason,
    required this.timeframe,
  });

  factory TradeRecord.fromJson(Map<String, dynamic> json) {
    return TradeRecord(
      id: (json['id'] ?? '').toString(),
      ticket: (json['ticket'] ?? '').toString(),
      symbol: (json['symbol'] ?? 'XAUUSD').toString(),
      category: (json['category'] ?? 'METALS').toString(),
      type: (json['type'] ?? 'BUY').toString(),
      status: (json['status'] ?? 'OPEN').toString(),
      accountMode: (json['accountMode'] ?? 'DEMO').toString(),
      source: (json['source'] ?? 'SIMULATED_ENGINE').toString(),
      lotSize: (json['lotSize'] as num?)?.toDouble() ?? 0.01,
      entryPrice: (json['entryPrice'] as num?)?.toDouble() ?? 0.0,
      currentPrice: (json['currentPrice'] as num?)?.toDouble() ?? 0.0,
      exitPrice: (json['exitPrice'] as num?)?.toDouble(),
      stopLoss: (json['stopLoss'] as num?)?.toDouble() ?? 0.0,
      takeProfit: (json['takeProfit'] as num?)?.toDouble() ?? 0.0,
      breakEvenApplied: json['breakEvenApplied'] == true,
      trailingStopActive: json['trailingStopActive'] == true,
      profitLoss: (json['profitLoss'] as num?)?.toDouble() ?? 0.0,
      openTime: (json['openTime'] as num?)?.toInt() ?? 0,
      closeTime: (json['closeTime'] as num?)?.toInt(),
      reason: (json['reason'] ?? '').toString(),
      timeframe: (json['timeframe'] ?? 'M1').toString(),
    );
  }
}

class RiskSettings {
  final bool autoTrading;
  final bool allowSimultaneousHedging;
  final double lotSize;
  final int maxPositions;
  final bool useDynamicAtr;
  final double atrSlMultiplier;
  final double atrTpMultiplier;
  final int fixedSlPoints;
  final int fixedTpPoints;
  final bool useBreakEven;
  final int breakEvenTriggerPoints;
  final bool useTrailingStop;
  final int trailingStopPoints;
  final double maxDrawdownPercent;
  final double dailyLossLimit;
  final int maxSpreadPoints;
  final double minAtrVolatility;
  final String timeframe;
  final bool emergencyStopTriggered;
  final String? autoPausedReason;

  const RiskSettings({
    required this.autoTrading,
    required this.allowSimultaneousHedging,
    required this.lotSize,
    required this.maxPositions,
    required this.useDynamicAtr,
    required this.atrSlMultiplier,
    required this.atrTpMultiplier,
    required this.fixedSlPoints,
    required this.fixedTpPoints,
    required this.useBreakEven,
    required this.breakEvenTriggerPoints,
    required this.useTrailingStop,
    required this.trailingStopPoints,
    required this.maxDrawdownPercent,
    required this.dailyLossLimit,
    required this.maxSpreadPoints,
    required this.minAtrVolatility,
    required this.timeframe,
    required this.emergencyStopTriggered,
    this.autoPausedReason,
  });

  static double clampLotSize(double value) {
    final clamped = value.clamp(0.01, 5.00);
    return (clamped * 100).round() / 100;
  }

  static int clampMaxPositions(int value) {
    return value.clamp(1, 10);
  }

  factory RiskSettings.fromJson(Map<String, dynamic> json) {
    return RiskSettings(
      autoTrading: json['autoTrading'] == true,
      allowSimultaneousHedging: json['allowSimultaneousHedging'] != false,
      lotSize: clampLotSize((json['lotSize'] as num?)?.toDouble() ?? 0.01),
      maxPositions: clampMaxPositions((json['maxPositions'] as num?)?.toInt() ?? 10),
      useDynamicAtr: json['useDynamicAtr'] != false,
      atrSlMultiplier: (json['atrSlMultiplier'] as num?)?.toDouble() ?? 1.5,
      atrTpMultiplier: (json['atrTpMultiplier'] as num?)?.toDouble() ?? 2.4,
      fixedSlPoints: (json['fixedSlPoints'] as num?)?.toInt() ?? 250,
      fixedTpPoints: (json['fixedTpPoints'] as num?)?.toInt() ?? 400,
      useBreakEven: json['useBreakEven'] != false,
      breakEvenTriggerPoints: (json['breakEvenTriggerPoints'] as num?)?.toInt() ?? 150,
      useTrailingStop: json['useTrailingStop'] != false,
      trailingStopPoints: (json['trailingStopPoints'] as num?)?.toInt() ?? 120,
      maxDrawdownPercent: (json['maxDrawdownPercent'] as num?)?.toDouble() ?? 10.0,
      dailyLossLimit: (json['dailyLossLimit'] as num?)?.toDouble() ?? 500.0,
      maxSpreadPoints: (json['maxSpreadPoints'] as num?)?.toInt() ?? 35,
      minAtrVolatility: (json['minAtrVolatility'] as num?)?.toDouble() ?? 0.35,
      timeframe: (json['timeframe'] ?? 'M1').toString(),
      emergencyStopTriggered: json['emergencyStopTriggered'] == true,
      autoPausedReason: json['autoPausedReason'] as String?,
    );
  }
}

class MT5ConnectionInfo {
  final String brokerName;
  final String server;
  final String login;
  final String accountMode;
  final String status;
  final String eaToken;
  final int? lastHeartbeat;
  final String? terminalInfo;
  final bool hasSavedPassword;
  final String symbolCatalogSource;
  final int totalAvailableSymbols;

  const MT5ConnectionInfo({
    required this.brokerName,
    required this.server,
    required this.login,
    required this.accountMode,
    required this.status,
    required this.eaToken,
    this.lastHeartbeat,
    this.terminalInfo,
    required this.hasSavedPassword,
    required this.symbolCatalogSource,
    required this.totalAvailableSymbols,
  });

  factory MT5ConnectionInfo.fromJson(Map<String, dynamic> json) {
    return MT5ConnectionInfo(
      brokerName: (json['brokerName'] ?? 'EXNESS DEMO').toString(),
      server: (json['server'] ?? 'Exness-MT5Trial').toString(),
      login: (json['login'] ?? 'EXNESS-DEMO-1001').toString(),
      accountMode: (json['accountMode'] ?? 'DEMO').toString(),
      status: (json['status'] ?? 'SIMULATED_DEMO').toString(),
      eaToken: (json['eaToken'] ?? '').toString(),
      lastHeartbeat: (json['lastHeartbeat'] as num?)?.toInt(),
      terminalInfo: json['terminalInfo'] as String?,
      hasSavedPassword: json['hasSavedPassword'] == true,
      symbolCatalogSource: (json['symbolCatalogSource'] ?? 'EXNESS_DEMO_CATALOG').toString(),
      totalAvailableSymbols: (json['totalAvailableSymbols'] as num?)?.toInt() ?? 0,
    );
  }
}

class MarketAnalysis {
  final String symbol;
  final String category;
  final int digits;
  final double bid;
  final double ask;
  final int spreadPoints;
  final String direction;
  final String m1Signal;
  final String m5Trend;
  final String m15Trend;
  final String candlestickPattern;
  final double rsi14;
  final double atr14;
  final double ema9;
  final double ema21;
  final double ema50;

  const MarketAnalysis({
    required this.symbol,
    required this.category,
    required this.digits,
    required this.bid,
    required this.ask,
    required this.spreadPoints,
    required this.direction,
    required this.m1Signal,
    required this.m5Trend,
    required this.m15Trend,
    required this.candlestickPattern,
    required this.rsi14,
    required this.atr14,
    required this.ema9,
    required this.ema21,
    required this.ema50,
  });

  factory MarketAnalysis.fromJson(Map<String, dynamic> json) {
    return MarketAnalysis(
      symbol: (json['symbol'] ?? 'XAUUSD').toString(),
      category: (json['category'] ?? 'METALS').toString(),
      digits: (json['digits'] as num?)?.toInt() ?? 2,
      bid: (json['bid'] as num?)?.toDouble() ?? 0.0,
      ask: (json['ask'] as num?)?.toDouble() ?? 0.0,
      spreadPoints: (json['spreadPoints'] as num?)?.toInt() ?? 0,
      direction: (json['direction'] ?? 'CONSOLIDATING').toString(),
      m1Signal: (json['m1Signal'] ?? 'NEUTRAL').toString(),
      m5Trend: (json['m5Trend'] ?? 'NEUTRAL').toString(),
      m15Trend: (json['m15Trend'] ?? 'NEUTRAL').toString(),
      candlestickPattern: (json['candlestickPattern'] ?? '').toString(),
      rsi14: (json['rsi14'] as num?)?.toDouble() ?? 50.0,
      atr14: (json['atr14'] as num?)?.toDouble() ?? 1.0,
      ema9: (json['ema9'] as num?)?.toDouble() ?? 0.0,
      ema21: (json['ema21'] as num?)?.toDouble() ?? 0.0,
      ema50: (json['ema50'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class AccountStats {
  final double balance;
  final double equity;
  final double dailyProfit;
  final double dailyLoss;
  final double totalProfit;
  final double totalLoss;
  final double netProfit;
  final int totalTrades;
  final int winningTrades;
  final int losingTrades;
  final double winRate;
  final int openPositionsCount;
  final double drawdownPercent;
  final String dataSource;

  const AccountStats({
    required this.balance,
    required this.equity,
    required this.dailyProfit,
    required this.dailyLoss,
    required this.totalProfit,
    required this.totalLoss,
    required this.netProfit,
    required this.totalTrades,
    required this.winningTrades,
    required this.losingTrades,
    required this.winRate,
    required this.openPositionsCount,
    required this.drawdownPercent,
    required this.dataSource,
  });

  factory AccountStats.fromJson(Map<String, dynamic> json) {
    return AccountStats(
      balance: (json['balance'] as num?)?.toDouble() ?? 0.0,
      equity: (json['equity'] as num?)?.toDouble() ?? 0.0,
      dailyProfit: (json['dailyProfit'] as num?)?.toDouble() ?? 0.0,
      dailyLoss: (json['dailyLoss'] as num?)?.toDouble() ?? 0.0,
      totalProfit: (json['totalProfit'] as num?)?.toDouble() ?? 0.0,
      totalLoss: (json['totalLoss'] as num?)?.toDouble() ?? 0.0,
      netProfit: (json['netProfit'] as num?)?.toDouble() ?? 0.0,
      totalTrades: (json['totalTrades'] as num?)?.toInt() ?? 0,
      winningTrades: (json['winningTrades'] as num?)?.toInt() ?? 0,
      losingTrades: (json['losingTrades'] as num?)?.toInt() ?? 0,
      winRate: (json['winRate'] as num?)?.toDouble() ?? 0.0,
      openPositionsCount: (json['openPositionsCount'] as num?)?.toInt() ?? 0,
      drawdownPercent: (json['drawdownPercent'] as num?)?.toDouble() ?? 0.0,
      dataSource: (json['dataSource'] ?? 'SIMULATED_DEMO').toString(),
    );
  }
}

class DashboardSnapshot {
  final UserProfile user;
  final AccountStats stats;
  final MT5ConnectionInfo mt5;
  final RiskSettings risk;
  final String activeSymbol;
  final MarketAnalysis analysis;
  final Map<String, MarketAnalysis> monitoredAnalyses;
  final List<BrokerSymbol> availableSymbols;
  final Map<String, SymbolSettings> symbolSettings;
  final List<SymbolPerformanceStats> symbolStats;
  final List<TradeRecord> openPositions;
  final List<TradeRecord> recentHistory;
  final String timeframe;
  final List<CandleData> candles;

  const DashboardSnapshot({
    required this.user,
    required this.stats,
    required this.mt5,
    required this.risk,
    required this.activeSymbol,
    required this.analysis,
    required this.monitoredAnalyses,
    required this.availableSymbols,
    required this.symbolSettings,
    required this.symbolStats,
    required this.openPositions,
    required this.recentHistory,
    required this.timeframe,
    required this.candles,
  });

  factory DashboardSnapshot.fromJson(Map<String, dynamic> json) {
    final monitoredRaw = json['monitoredAnalyses'] as Map<String, dynamic>? ?? {};
    final monitoredMap = <String, MarketAnalysis>{};
    monitoredRaw.forEach((k, v) {
      monitoredMap[k] = MarketAnalysis.fromJson(v as Map<String, dynamic>);
    });

    final symSettingsRaw = json['symbolSettings'] as Map<String, dynamic>? ?? {};
    final symSettingsMap = <String, SymbolSettings>{};
    symSettingsRaw.forEach((k, v) {
      symSettingsMap[k] = SymbolSettings.fromJson(v as Map<String, dynamic>);
    });

    return DashboardSnapshot(
      user: UserProfile.fromJson(json['user'] as Map<String, dynamic>),
      stats: AccountStats.fromJson(json['stats'] as Map<String, dynamic>),
      mt5: MT5ConnectionInfo.fromJson(json['mt5'] as Map<String, dynamic>),
      risk: RiskSettings.fromJson(json['risk'] as Map<String, dynamic>),
      activeSymbol: (json['activeSymbol'] ?? 'XAUUSD').toString(),
      analysis: MarketAnalysis.fromJson(json['analysis'] as Map<String, dynamic>),
      monitoredAnalyses: monitoredMap,
      availableSymbols: (json['availableSymbols'] as List<dynamic>? ?? [])
          .map((e) => BrokerSymbol.fromJson(e as Map<String, dynamic>))
          .toList(),
      symbolSettings: symSettingsMap,
      symbolStats: (json['symbolStats'] as List<dynamic>? ?? [])
          .map((e) => SymbolPerformanceStats.fromJson(e as Map<String, dynamic>))
          .toList(),
      openPositions: (json['openPositions'] as List<dynamic>? ?? [])
          .map((e) => TradeRecord.fromJson(e as Map<String, dynamic>))
          .toList(),
      recentHistory: (json['recentHistory'] as List<dynamic>? ?? [])
          .map((e) => TradeRecord.fromJson(e as Map<String, dynamic>))
          .toList(),
      timeframe: (json['timeframe'] ?? 'M1').toString(),
      candles: (json['candles'] as List<dynamic>? ?? [])
          .map((e) => CandleData.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
