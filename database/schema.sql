-- AI SCALPING BOT — Multi-Symbol Relational Database Schema (PostgreSQL / SQLite compatible)
-- Dafee Bana – Dafee Cufa

CREATE TABLE IF NOT EXISTS users (
  id TEXT PRIMARY KEY,
  full_name TEXT NOT NULL,
  email TEXT NOT NULL UNIQUE,
  password_hash TEXT NOT NULL,
  recovery_code_hash TEXT NOT NULL,
  demo_balance NUMERIC(14, 2) NOT NULL DEFAULT 10000.00,
  active_symbol TEXT NOT NULL DEFAULT 'XAUUSD',
  created_at BIGINT NOT NULL
);

CREATE TABLE IF NOT EXISTS mt5_connections (
  user_id TEXT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  broker_name TEXT NOT NULL DEFAULT 'EXNESS DEMO',
  server TEXT NOT NULL DEFAULT 'Exness-MT5Trial',
  login TEXT NOT NULL DEFAULT 'EXNESS-DEMO-1001',
  encrypted_password TEXT,
  account_mode TEXT NOT NULL DEFAULT 'DEMO' CHECK (account_mode IN ('DEMO', 'REAL')),
  status TEXT NOT NULL DEFAULT 'SIMULATED_DEMO',
  ea_token TEXT NOT NULL UNIQUE,
  symbol_catalog_source TEXT NOT NULL DEFAULT 'EXNESS_DEMO_CATALOG',
  symbols_last_synced_at BIGINT,
  last_heartbeat BIGINT,
  terminal_info TEXT
);

CREATE TABLE IF NOT EXISTS broker_symbols (
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  symbol TEXT NOT NULL,
  description TEXT NOT NULL,
  category TEXT NOT NULL CHECK (category IN ('FOREX', 'METALS', 'CRYPTO', 'COMMODITIES', 'INDICES', 'OTHER')),
  digits INTEGER NOT NULL DEFAULT 2,
  point NUMERIC(12, 8) NOT NULL,
  contract_size NUMERIC(14, 2) NOT NULL DEFAULT 1,
  min_lot NUMERIC(5, 2) NOT NULL DEFAULT 0.01,
  max_lot NUMERIC(6, 2) NOT NULL DEFAULT 5.00,
  lot_step NUMERIC(5, 2) NOT NULL DEFAULT 0.01,
  base_price NUMERIC(18, 6) NOT NULL,
  source TEXT NOT NULL,
  available BOOLEAN NOT NULL DEFAULT TRUE,
  PRIMARY KEY (user_id, symbol)
);

CREATE TABLE IF NOT EXISTS symbol_settings (
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  symbol TEXT NOT NULL,
  monitored BOOLEAN NOT NULL DEFAULT FALSE,
  auto_trading BOOLEAN NOT NULL DEFAULT FALSE,
  allow_simultaneous_hedging BOOLEAN NOT NULL DEFAULT TRUE,
  lot_size NUMERIC(5, 2) NOT NULL DEFAULT 0.01,
  use_dynamic_atr BOOLEAN NOT NULL DEFAULT TRUE,
  atr_sl_multiplier NUMERIC(4, 2) NOT NULL DEFAULT 1.50,
  atr_tp_multiplier NUMERIC(4, 2) NOT NULL DEFAULT 2.40,
  fixed_sl_points INTEGER NOT NULL DEFAULT 250,
  fixed_tp_points INTEGER NOT NULL DEFAULT 400,
  use_break_even BOOLEAN NOT NULL DEFAULT TRUE,
  break_even_trigger_points INTEGER NOT NULL DEFAULT 150,
  use_trailing_stop BOOLEAN NOT NULL DEFAULT TRUE,
  trailing_stop_points INTEGER NOT NULL DEFAULT 120,
  max_spread_points INTEGER NOT NULL DEFAULT 35,
  min_atr_volatility NUMERIC(12, 6) NOT NULL DEFAULT 0.35,
  timeframe TEXT NOT NULL DEFAULT 'M1',
  PRIMARY KEY (user_id, symbol)
);

CREATE TABLE IF NOT EXISTS risk_settings (
  user_id TEXT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  auto_trading BOOLEAN NOT NULL DEFAULT FALSE,
  max_positions INTEGER NOT NULL DEFAULT 10 CHECK (max_positions >= 1 AND max_positions <= 10),
  max_drawdown_percent NUMERIC(5, 2) NOT NULL DEFAULT 10.00,
  daily_loss_limit NUMERIC(12, 2) NOT NULL DEFAULT 500.00,
  emergency_stop_triggered BOOLEAN NOT NULL DEFAULT FALSE,
  auto_paused_reason TEXT,
  never_increase_lot_after_loss BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE IF NOT EXISTS trades (
  id TEXT PRIMARY KEY,
  ticket TEXT NOT NULL,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  symbol TEXT NOT NULL,
  category TEXT NOT NULL,
  trade_type TEXT NOT NULL CHECK (trade_type IN ('BUY', 'SELL')),
  status TEXT NOT NULL CHECK (status IN ('OPEN', 'CLOSED')),
  account_mode TEXT NOT NULL CHECK (account_mode IN ('DEMO', 'REAL')),
  source TEXT NOT NULL CHECK (source IN ('SIMULATED_ENGINE', 'MT5_EA_LIVE')),
  lot_size NUMERIC(5, 2) NOT NULL,
  entry_price NUMERIC(18, 6) NOT NULL,
  exit_price NUMERIC(18, 6),
  stop_loss NUMERIC(18, 6) NOT NULL,
  take_profit NUMERIC(18, 6) NOT NULL,
  break_even_applied BOOLEAN NOT NULL DEFAULT FALSE,
  trailing_stop_active BOOLEAN NOT NULL DEFAULT FALSE,
  profit_loss NUMERIC(14, 2) NOT NULL DEFAULT 0.00,
  open_time BIGINT NOT NULL,
  close_time BIGINT,
  timeframe TEXT NOT NULL,
  reason TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_trades_user_symbol_time ON trades(user_id, symbol, open_time DESC);
CREATE INDEX IF NOT EXISTS idx_trades_status ON trades(user_id, status);
