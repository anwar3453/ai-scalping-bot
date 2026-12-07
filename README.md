# AI SCALPING BOT

**Dafee Bana – Dafee Cufa**

Complete multi-symbol MetaTrader 5 AI Hedging Scalping trading platform supporting **all available broker instruments** across **Forex, Gold & Precious Metals, Cryptocurrencies, Commodities, Stock Indices, and Other Broker Instruments**:

1. **Flutter Android Application** (`flutter_app/`) — Premium Black & Gold UI optimized for Samsung Galaxy S9 (Android API 24+, ARM64/ARMv7) with searchable 6-category symbol picker, simultaneous multi-symbol monitoring, per-symbol risk settings, live candlestick charts (`M1`..`MN1`), and CSV export.
2. **Backend API & WebSocket Trading Server** (`server.ts`, `server/`) — Secure authentication (`scrypt`), AES-256-GCM MT5 credential storage, dynamic MT5 broker symbol catalog discovery, simultaneous multi-symbol AI Hedging Scalping Engine, global 10-position account cap, and Exness DEMO pre-live symbol verification.
3. **Interactive Web Companion Terminal** (`src/`) — Real-time web dashboard, simultaneous multi-symbol monitor cards, dynamic instrument charts, per-symbol configuration editor, full trade history + per-symbol performance statistics & CSV export.
4. **MetaTrader 5 Expert Advisor** (`mt5_ea/AI_Scalping_Bot.mq5`) — MQL5 EA (v2.00) running on Windows VPS or Windows PC MetaTrader 5 that scans `SymbolsTotal(false)` on the connected broker, uploads available instruments (`POST /api/mt5/ea/symbols`), monitors multiple symbols simultaneously, calculates per-symbol ATR SL/TP, and enforces the global 10-position account cap.
5. **Automated APK Build Pipeline** (`.github/workflows/build-apk.yml`) — Builds and uploads `AI_SCALPING_BOT.apk` on push and manual dispatch.

---

## Project Structure

- `flutter_app/` — Complete Flutter/Dart Android codebase & unit tests.
- `mt5_ea/AI_Scalping_Bot.mq5` — Multi-symbol MQL5 Expert Advisor for MetaTrader 5.
- `server.ts` & `server/` — Express + WebSocket backend, persistent database, dynamic symbol catalog (`server/symbolCatalog.ts`), and multi-symbol AI trading engine (`server/tradingEngine.ts`).
- `src/` — Interactive Black & Gold web terminal.
- `database/schema.sql` — Relational SQL schema for PostgreSQL/SQLite (`broker_symbols`, `symbol_settings`, `trades`, etc.).
- `.github/workflows/build-apk.yml` — GitHub Actions workflow producing `AI_SCALPING_BOT.apk`.

---

## Multi-Symbol Discovery & Live vs. Simulated Data

- **Default Account**: New accounts default to **EXNESS DEMO** (`Exness-MT5Trial`, `DEMO` mode) with 24 representative Exness DEMO symbols across all 6 asset categories (`XAUUSD`, `BTCUSD`, `ETHUSD`, `EURUSD`, `USOIL`, `US30`, etc.).
- **Dynamic MT5 Broker Sync**: When the MQL5 EA connects, it enumerates all symbols offered by your broker (`SymbolsTotal(false)`) and replaces the catalog via `POST /api/mt5/ea/symbols` so unavailable instruments are never shown or traded.
- **Exness DEMO Pre-Live Verification**: Run **Test All Symbols on EXNESS DEMO** (`POST /api/mt5/test-all-symbols`) from AI Trading or Settings to verify spread filters, ATR-based SL/TP calculation, and BUY/SELL/SL/TP validation across every available instrument before enabling `REAL` trading.
- **Live MT5 Broker Mode (`REAL` or `EA_CONNECTED`)**:
  - An offline Android application **cannot** execute MetaTrader 5 trades directly.
  - Real broker execution requires MetaTrader 5 running on a **Windows VPS** (or supported Windows PC) with `mt5_ea/AI_Scalping_Bot.mq5` attached to a chart.
  - In MetaTrader 5: open **Tools → Options → Expert Advisors**, check **Allow WebRequest for listed URL**, and add your backend host URL.
  - Copy your `X-EA-Token` from the app's **Settings** screen into the EA's `InpEaToken` input parameter.
  - Switching the app to `REAL` mode requires explicit confirmation and disables local simulated trading.

---

## Security & Risk Rules

- User passwords and recovery PINs are hashed with `crypto.scryptSync` and verified with `crypto.timingSafeEqual`.
- MT5 passwords are encrypted at rest with **AES-256-GCM** and never stored or returned in plaintext.
- **Anti-Martingale Discipline**: Lot size defaults to `0.01` per symbol (`0.01–5.00` configurable) and never increases automatically after losses.
- **Global & Per-Symbol Risk Guardrails**: Dynamic ATR-based Stop Loss & Take Profit per instrument volatility, automatic Break-Even, Trailing Stop, **Maximum 10 Open Positions across the entire account**, Spread Filter, Volatility Filter, Daily Loss Limit, Max Drawdown auto-pause, and Global Emergency Stop.

---

## Building the Android APK (GitHub Actions & Local)

### GitHub Actions
Push to `main`/`master` or run **Actions → Build AI_SCALPING_BOT Android APK → Run workflow**. Download the `AI_SCALPING_BOT` artifact containing `AI_SCALPING_BOT.apk`.

### Local Build (Flutter + Java 17)
```bash
cd flutter_app
flutter pub get
flutter test
flutter build apk --release
```
Install `build/app/outputs/flutter-apk/app-release.apk` on your Samsung Galaxy S9 via USB (`adb install`) or direct APK transfer.
