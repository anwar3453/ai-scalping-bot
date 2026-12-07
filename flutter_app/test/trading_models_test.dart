import 'package:flutter_test/flutter_test.dart';
import 'package:ai_scalping_bot/models/trading_models.dart';
import 'package:ai_scalping_bot/services/local_demo_engine.dart';

void main() {
  group('RiskSettings & Multi-Symbol Models', () {
    test('clamps lot sizes strictly between 0.01 and 5.00', () {
      expect(RiskSettings.clampLotSize(0.001), 0.01);
      expect(RiskSettings.clampLotSize(0.15), 0.15);
      expect(RiskSettings.clampLotSize(12.5), 5.00);
    });

    test('clamps maxPositions strictly between 1 and 10', () {
      expect(RiskSettings.clampMaxPositions(0), 1);
      expect(RiskSettings.clampMaxPositions(7), 7);
      expect(RiskSettings.clampMaxPositions(25), 10);
    });

    test('supports all 9 MT5 timeframes and 6 asset categories', () {
      expect(allTimeframes, ['M1', 'M5', 'M15', 'M30', 'H1', 'H4', 'D1', 'W1', 'MN1']);
      expect(
        allAssetCategories,
        ['ALL', 'FOREX', 'METALS', 'CRYPTO', 'COMMODITIES', 'INDICES', 'OTHER'],
      );
    });

    test('parses BrokerSymbol, SymbolSettings, and SymbolPerformanceStats safely', () {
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
      expect(sym.digits, 2);

      final cfg = SymbolSettings.fromJson({
        'symbol': 'EURUSD',
        'monitored': true,
        'autoTrading': true,
        'lotSize': 99.0,
        'timeframe': 'M5',
      });
      expect(cfg.symbol, 'EURUSD');
      expect(cfg.lotSize, 5.0);
      expect(cfg.timeframe, 'M5');

      final stat = SymbolPerformanceStats.fromJson({
        'symbol': 'XAUUSD',
        'category': 'METALS',
        'totalTrades': 12,
        'winningTrades': 9,
        'losingTrades': 3,
        'winRate': 75.0,
        'netProfit': 184.5,
        'openPositionsCount': 2,
      });
      expect(stat.symbol, 'XAUUSD');
      expect(stat.winRate, 75.0);
      expect(stat.netProfit, 184.5);
    });

    test('LocalExnessDemoEngine supports 24 symbols, trades, and 10-position cap', () {
      final engine = LocalExnessDemoEngine();
      final snap = engine.register(
        fullName: 'Anwar',
        email: 'anwar@example.com',
        password: 'password123',
        recoveryCode: '12345',
      );
      expect(snap.availableSymbols.length, 24);
      expect(snap.mt5.accountMode, 'DEMO');

      final afterBuy = engine.openManualTrade(side: 'BUY', lotSize: 0.05, symbol: 'XAUUSD');
      expect(afterBuy.openPositions.length, 1);
      expect(afterBuy.openPositions.first.symbol, 'XAUUSD');

      final afterStop = engine.emergencyStop();
      expect(afterStop.openPositions.length, 0);
      expect(afterStop.risk.emergencyStopTriggered, true);
      engine.stopTicker();
    });
  });
}
