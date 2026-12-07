import 'package:flutter_test/flutter_test.dart';
import 'package:ai_scalping_bot/models/trading_models.dart';

void main() {
  group('RiskSettings, Multi-Symbol & MT5 Default Tests', () {
    test('Clamps lot size strictly between 0.01 and 5.00', () {
      expect(RiskSettings.clampLotSize(0.0), 0.01);
      expect(RiskSettings.clampLotSize(0.01), 0.01);
      expect(RiskSettings.clampLotSize(1.256), 1.26);
      expect(RiskSettings.clampLotSize(12.0), 5.00);
    });

    test('Clamps max open positions between 1 and 10 across account', () {
      expect(RiskSettings.clampMaxPositions(0), 1);
      expect(RiskSettings.clampMaxPositions(10), 10);
      expect(RiskSettings.clampMaxPositions(25), 10);
    });

    test('MT5ConnectionInfo defaults to EXNESS DEMO', () {
      final info = MT5ConnectionInfo.fromJson({});
      expect(info.brokerName, 'EXNESS DEMO');
      expect(info.server, 'Exness-MT5Trial');
      expect(info.accountMode, 'DEMO');
      expect(info.symbolCatalogSource, 'EXNESS_DEMO_CATALOG');
    });

    test('Supports all 9 MT5 timeframes and all 6 asset categories', () {
      expect(allTimeframes, ['M1', 'M5', 'M15', 'M30', 'H1', 'H4', 'D1', 'W1', 'MN1']);
      expect(allAssetCategories, [
        'ALL',
        'FOREX',
        'METALS',
        'CRYPTO',
        'COMMODITIES',
        'INDICES',
        'OTHER',
      ]);
    });

    test('Parses BrokerSymbol, SymbolSettings, and SymbolPerformanceStats', () {
      final sym = BrokerSymbol.fromJson({
        'symbol': 'BTCUSD',
        'description': 'Bitcoin vs US Dollar',
        'category': 'CRYPTO',
        'digits': 2,
        'point': 0.01,
        'contractSize': 1,
        'minLot': 0.01,
        'maxLot': 5.0,
        'source': 'EXNESS_DEMO_CATALOG',
        'available': true,
      });
      expect(sym.symbol, 'BTCUSD');
      expect(sym.category, 'CRYPTO');
      expect(sym.available, true);

      final cfg = SymbolSettings.fromJson({
        'symbol': 'ETHUSD',
        'monitored': true,
        'autoTrading': true,
        'lotSize': 9.99,
        'timeframe': 'M5',
      });
      expect(cfg.symbol, 'ETHUSD');
      expect(cfg.lotSize, 5.00);
      expect(cfg.monitored, true);
      expect(cfg.timeframe, 'M5');

      final stats = SymbolPerformanceStats.fromJson({
        'symbol': 'EURUSD',
        'category': 'FOREX',
        'totalTrades': 12,
        'winningTrades': 8,
        'losingTrades': 4,
        'winRate': 66.7,
        'netProfit': 48.25,
        'openPositionsCount': 1,
      });
      expect(stats.symbol, 'EURUSD');
      expect(stats.category, 'FOREX');
      expect(stats.winRate, 66.7);
    });
  });
}
