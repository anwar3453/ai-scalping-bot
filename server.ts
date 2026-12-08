import 'dotenv/config';
import crypto from 'node:crypto';
import http from 'node:http';
import path from 'node:path';
import express, { type NextFunction, type Request, type Response } from 'express';
import { WebSocket, WebSocketServer } from 'ws';
import type {
  AccountMode,
  BrokerSymbol,
  Timeframe,
  TradeRecord,
} from './src/types/trading.ts';
import { ALL_TIMEFRAMES, ASSET_CATEGORIES } from './src/types/trading.ts';
import {
  db,
  encryptMT5Password,
  hashSecret,
  signSessionToken,
  verifySecret,
  verifySessionToken,
  type StoredUserRecord,
} from './server/storage.ts';
import {
  EXNESS_DEMO_DEFAULT_CATALOG,
  categorizeMt5Symbol,
  createDefaultSymbolSettings,
} from './server/symbolCatalog.ts';
import { tradingEngine } from './server/tradingEngine.ts';
import { createFlutterGithubZip, createFullProjectZip } from './server/zipBundle.ts';

interface AuthedRequest extends Request {
  authUser?: StoredUserRecord;
}

const portArgIdx = process.argv.indexOf('--port');
const cliPort = portArgIdx !== -1 ? Number(process.argv[portArgIdx + 1]) : NaN;
const PORT = Number.isFinite(cliPort)
  ? cliPort
  : process.env.PORT && process.env.PORT !== process.env.NGINX_PORT
    ? Number(process.env.PORT)
    : 3000;
const EMAIL_REGEX = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

function isValidTimeframe(val: unknown): val is Timeframe {
  return typeof val === 'string' && ALL_TIMEFRAMES.includes(val as Timeframe);
}

function sanitizeCsvCell(value: string | number | null | undefined): string {
  const raw = value === null || value === undefined ? '' : String(value);
  const safe = /^[=+\-@\t\r]/.test(raw) ? `'${raw}` : raw;
  return `"${safe.replace(/"/g, '""')}"`;
}

function requireAuth(req: AuthedRequest, res: Response, next: NextFunction): void {
  const authHeader = req.headers.authorization;
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    res.status(401).json({ error: 'Authentication required.' });
    return;
  }
  const token = authHeader.slice(7).trim();
  const verified = verifySessionToken(token);
  if (!verified) {
    res.status(401).json({ error: 'Invalid or expired session token.' });
    return;
  }
  const user = db.getUserById(verified.userId);
  if (!user) {
    res.status(401).json({ error: 'Account not found.' });
    return;
  }
  req.authUser = user;
  next();
}

function requireEaAuth(req: AuthedRequest, res: Response, next: NextFunction): void {
  const tokenHeader = req.headers['x-ea-token'];
  const token = typeof tokenHeader === 'string' ? tokenHeader.trim() : '';
  if (!token) {
    res.status(401).json({ error: 'Missing X-EA-Token header.' });
    return;
  }
  const user = db.getUserByEaToken(token);
  if (!user) {
    res.status(403).json({ error: 'Invalid EA API token.' });
    return;
  }
  req.authUser = user;
  next();
}

async function startServer() {
  const app = express();
  app.use(express.json({ limit: '4mb' }));

  // ---------------------------------------------------------------------------
  // Health Check
  // ---------------------------------------------------------------------------
  app.get('/api/health', (_req, res) => {
    res.json({ ok: true, service: 'AI SCALPING BOT API', timestamp: Date.now() });
  });

  app.get('/api/download/flutter-github.zip', (_req, res) => {
    const buf = createFlutterGithubZip();
    res.setHeader('Content-Type', 'application/zip');
    res.setHeader('Content-Disposition', 'attachment; filename="ai-scalping-bot-flutter-github.zip"');
    res.setHeader('Content-Length', String(buf.length));
    res.send(buf);
  });

  app.get('/api/download/ai-scalping-bot.zip', (_req, res) => {
    const buf = createFullProjectZip();
    res.setHeader('Content-Type', 'application/zip');
    res.setHeader('Content-Disposition', 'attachment; filename="ai-scalping-bot-full.zip"');
    res.setHeader('Content-Length', String(buf.length));
    res.send(buf);
  });

  // ---------------------------------------------------------------------------
  // Authentication & Security Routes
  // ---------------------------------------------------------------------------
  app.post('/api/auth/register', (req, res) => {
    const { fullName, email, password, recoveryCode } = req.body ?? {};
    if (
      typeof fullName !== 'string' ||
      fullName.trim().length < 2 ||
      typeof email !== 'string' ||
      !EMAIL_REGEX.test(email.trim()) ||
      typeof password !== 'string' ||
      password.length < 8 ||
      typeof recoveryCode !== 'string' ||
      recoveryCode.trim().length < 4
    ) {
      res.status(400).json({
        error:
          'Provide a valid full name, email, password (min 8 chars), and recovery PIN/phrase (min 4 chars).',
      });
      return;
    }

    if (db.getUserByEmail(email)) {
      res.status(409).json({ error: 'An account with this email already exists.' });
      return;
    }

    const user = db.createUser({
      fullName,
      email,
      password,
      recoveryCode,
    });
    const token = signSessionToken(user.id, user.email);
    res.status(201).json({
      token,
      user: db.toPublicUser(user),
      snapshot: tradingEngine.getDashboardSnapshot(user),
    });
  });

  app.post('/api/auth/login', (req, res) => {
    const { email, password } = req.body ?? {};
    if (typeof email !== 'string' || typeof password !== 'string') {
      res.status(400).json({ error: 'Email and password are required.' });
      return;
    }
    const user = db.getUserByEmail(email);
    if (!user || !verifySecret(password, user.passwordHash)) {
      res.status(401).json({ error: 'Invalid email or password.' });
      return;
    }
    const token = signSessionToken(user.id, user.email);
    res.json({
      token,
      user: db.toPublicUser(user),
      snapshot: tradingEngine.getDashboardSnapshot(user),
    });
  });

  app.post('/api/auth/forgot-password', (req, res) => {
    const { email, recoveryCode, newPassword } = req.body ?? {};
    if (
      typeof email !== 'string' ||
      typeof recoveryCode !== 'string' ||
      typeof newPassword !== 'string' ||
      newPassword.length < 8
    ) {
      res.status(400).json({
        error: 'Email, recovery PIN/phrase, and a new password (min 8 characters) are required.',
      });
      return;
    }
    const user = db.getUserByEmail(email);
    if (!user || !verifySecret(recoveryCode.trim(), user.recoveryCodeHash)) {
      res.status(401).json({ error: 'Invalid email or recovery PIN/phrase.' });
      return;
    }
    user.passwordHash = hashSecret(newPassword);
    db.save();
    res.json({ ok: true, message: 'Password updated successfully. You may now sign in.' });
  });

  app.get('/api/auth/me', requireAuth, (req: AuthedRequest, res) => {
    res.json({ user: db.toPublicUser(req.authUser!) });
  });

  app.put('/api/auth/profile', requireAuth, (req: AuthedRequest, res) => {
    const user = req.authUser!;
    const { fullName, currentPassword, newPassword } = req.body ?? {};

    if (typeof fullName === 'string' && fullName.trim().length >= 2) {
      user.fullName = fullName.trim();
    }

    if (typeof newPassword === 'string' && newPassword.length > 0) {
      if (newPassword.length < 8) {
        res.status(400).json({ error: 'New password must be at least 8 characters.' });
        return;
      }
      if (typeof currentPassword !== 'string' || !verifySecret(currentPassword, user.passwordHash)) {
        res.status(403).json({ error: 'Current password is incorrect.' });
        return;
      }
      user.passwordHash = hashSecret(newPassword);
    }

    db.save();
    res.json({ user: db.toPublicUser(user) });
  });

  app.post('/api/auth/logout', requireAuth, (_req, res) => {
    res.json({ ok: true });
  });

  // ---------------------------------------------------------------------------
  // Dashboard & Multi-Symbol Chart Data
  // ---------------------------------------------------------------------------
  app.get('/api/dashboard', requireAuth, (req: AuthedRequest, res) => {
    const user = req.authUser!;
    const tfParam = req.query.timeframe;
    const symParam = typeof req.query.symbol === 'string' ? req.query.symbol.trim() : undefined;
    const matchedDash = symParam
      ? user.availableSymbols.find((s) => s.available && s.symbol.toUpperCase() === symParam.toUpperCase())
      : undefined;
    if (matchedDash) {
      user.activeSymbol = matchedDash.symbol;
      db.save();
    }
    const tf = isValidTimeframe(tfParam) ? tfParam : undefined;
    res.json(tradingEngine.getDashboardSnapshot(user, tf, user.activeSymbol));
  });

  app.get('/api/candles', requireAuth, (req: AuthedRequest, res) => {
    const user = req.authUser!;
    const tfParam = req.query.timeframe;
    const rawCandleSym =
      typeof req.query.symbol === 'string' ? req.query.symbol.trim() : user.activeSymbol;
    const matchedCandleSym = user.availableSymbols.find(
      (s) => s.available && s.symbol.toUpperCase() === rawCandleSym.toUpperCase()
    );
    if (!matchedCandleSym) {
      res.status(404).json({ error: `Symbol ${rawCandleSym} is not available on the connected MT5 broker.` });
      return;
    }
    const symParam = matchedCandleSym.symbol;
    const tf = isValidTimeframe(tfParam)
      ? tfParam
      : user.symbolSettings[symParam]?.timeframe ?? user.risk.timeframe;
    res.json({
      symbol: symParam,
      timeframe: tf,
      candles: tradingEngine.getCandles(user, symParam, tf),
      analysis: tradingEngine.getMarketAnalysis(user, symParam),
    });
  });

  // ---------------------------------------------------------------------------
  // Dynamic MT5 Symbol Discovery, Search, Selection & Per-Symbol Settings
  // ---------------------------------------------------------------------------
  app.get('/api/symbols', requireAuth, (req: AuthedRequest, res) => {
    const user = req.authUser!;
    const category = typeof req.query.category === 'string' ? req.query.category.toUpperCase() : 'ALL';
    const search = typeof req.query.search === 'string' ? req.query.search.trim().toLowerCase() : '';

    const symbols = user.availableSymbols.filter((s) => {
      if (!s.available) return false;
      if (category !== 'ALL' && s.category !== category) return false;
      if (search) {
        const hay = `${s.symbol} ${s.description} ${s.category}`.toLowerCase();
        if (!hay.includes(search)) return false;
      }
      return true;
    });

    res.json({
      source: user.mt5.symbolCatalogSource,
      lastSyncedAt: user.mt5.symbolsLastSyncedAt,
      symbols,
      symbolSettings: user.symbolSettings,
    });
  });

  app.put('/api/symbols/active', requireAuth, (req: AuthedRequest, res) => {
    const user = req.authUser!;
    const rawSymbol = typeof req.body?.symbol === 'string' ? req.body.symbol.trim() : '';
    const found = user.availableSymbols.find(
      (s) => s.available && s.symbol.toUpperCase() === rawSymbol.toUpperCase()
    );
    if (!found) {
      res.status(404).json({
        error: `Instrument ${rawSymbol} is not available in your MT5 broker symbol list.`,
      });
      return;
    }
    user.activeSymbol = found.symbol;
    if (!user.symbolSettings[found.symbol]) {
      user.symbolSettings[found.symbol] = createDefaultSymbolSettings(found, true);
    }
    db.save();
    res.json({ snapshot: tradingEngine.getDashboardSnapshot(user, undefined, found.symbol) });
  });

  app.put('/api/symbols/:symbol/settings', requireAuth, (req: AuthedRequest, res) => {
    const user = req.authUser!;
    const symbolParam = String(req.params.symbol ?? '').trim();
    const symMeta = user.availableSymbols.find(
      (s) => s.available && s.symbol.toUpperCase() === symbolParam.toUpperCase()
    );
    if (!symMeta) {
      res.status(404).json({ error: `Symbol ${symbolParam} is not available on this broker.` });
      return;
    }

    const current = user.symbolSettings[symMeta.symbol] ?? createDefaultSymbolSettings(symMeta, false);
    const body = req.body ?? {};

    if (typeof body.monitored === 'boolean') current.monitored = body.monitored;
    if (typeof body.autoTrading === 'boolean') current.autoTrading = body.autoTrading;
    if (typeof body.allowSimultaneousHedging === 'boolean') {
      current.allowSimultaneousHedging = body.allowSimultaneousHedging;
    }
    if (typeof body.lotSize === 'number' && Number.isFinite(body.lotSize)) {
      current.lotSize = Math.min(symMeta.maxLot, Math.max(symMeta.minLot, Math.round(body.lotSize * 100) / 100));
    }
    if (typeof body.useDynamicAtr === 'boolean') current.useDynamicAtr = body.useDynamicAtr;
    if (typeof body.atrSlMultiplier === 'number' && Number.isFinite(body.atrSlMultiplier)) {
      current.atrSlMultiplier = Math.min(6, Math.max(0.5, Math.round(body.atrSlMultiplier * 10) / 10));
    }
    if (typeof body.atrTpMultiplier === 'number' && Number.isFinite(body.atrTpMultiplier)) {
      current.atrTpMultiplier = Math.min(10, Math.max(0.8, Math.round(body.atrTpMultiplier * 10) / 10));
    }
    if (typeof body.fixedSlPoints === 'number' && Number.isFinite(body.fixedSlPoints)) {
      current.fixedSlPoints = Math.min(50000, Math.max(20, Math.round(body.fixedSlPoints)));
    }
    if (typeof body.fixedTpPoints === 'number' && Number.isFinite(body.fixedTpPoints)) {
      current.fixedTpPoints = Math.min(100000, Math.max(30, Math.round(body.fixedTpPoints)));
    }
    if (typeof body.useBreakEven === 'boolean') current.useBreakEven = body.useBreakEven;
    if (typeof body.breakEvenTriggerPoints === 'number' && Number.isFinite(body.breakEvenTriggerPoints)) {
      current.breakEvenTriggerPoints = Math.min(20000, Math.max(15, Math.round(body.breakEvenTriggerPoints)));
    }
    if (typeof body.useTrailingStop === 'boolean') current.useTrailingStop = body.useTrailingStop;
    if (typeof body.trailingStopPoints === 'number' && Number.isFinite(body.trailingStopPoints)) {
      current.trailingStopPoints = Math.min(20000, Math.max(15, Math.round(body.trailingStopPoints)));
    }
    if (typeof body.maxSpreadPoints === 'number' && Number.isFinite(body.maxSpreadPoints)) {
      current.maxSpreadPoints = Math.min(10000, Math.max(3, Math.round(body.maxSpreadPoints)));
    }
    if (typeof body.minAtrVolatility === 'number' && Number.isFinite(body.minAtrVolatility)) {
      current.minAtrVolatility = Math.min(5000, Math.max(0.00005, body.minAtrVolatility));
    }
    if (isValidTimeframe(body.timeframe)) {
      current.timeframe = body.timeframe;
    }

    user.symbolSettings[symMeta.symbol] = current;
    db.save();
    res.json({
      symbolSettings: current,
      snapshot: tradingEngine.getDashboardSnapshot(user),
    });
  });

  app.post('/api/mt5/refresh-symbols', requireAuth, (req: AuthedRequest, res) => {
    const user = req.authUser!;
    const eaConnected =
      user.mt5.status === 'EA_CONNECTED' &&
      user.mt5.lastHeartbeat !== null &&
      Date.now() - user.mt5.lastHeartbeat <= 30000;

    if (eaConnected) {
      user.pendingEaCommands.push({
        id: `cmd_${crypto.randomUUID().slice(0, 8)}`,
        action: 'REFRESH_SYMBOLS',
        createdAt: Date.now(),
      });
      db.save();
      res.json({
        queuedForEa: true,
        message: 'Requested live symbol catalog refresh from MetaTrader 5 Expert Advisor.',
        snapshot: tradingEngine.getDashboardSnapshot(user),
      });
      return;
    }

    // Refresh Exness DEMO catalog cleanly
    const existingMap = new Map(user.availableSymbols.map((s) => [s.symbol, s]));
    for (const def of EXNESS_DEMO_DEFAULT_CATALOG) {
      if (!existingMap.has(def.symbol)) {
        user.availableSymbols.push({ ...def });
        user.symbolSettings[def.symbol] = createDefaultSymbolSettings(def, false);
      }
      tradingEngine.ensureFeed(def);
    }
    user.mt5.symbolCatalogSource = 'EXNESS_DEMO_CATALOG';
    user.mt5.symbolsLastSyncedAt = Date.now();
    db.save();
    res.json({
      queuedForEa: false,
      message: `Loaded ${user.availableSymbols.length} Exness DEMO instruments across 6 categories.`,
      snapshot: tradingEngine.getDashboardSnapshot(user),
    });
  });

  app.post('/api/mt5/test-all-symbols', requireAuth, (req: AuthedRequest, res) => {
    const user = req.authUser!;
    const report = tradingEngine.runExnessDemoAllSymbolTests(user);
    res.json({
      report,
      snapshot: tradingEngine.getDashboardSnapshot(user),
    });
  });

  // ---------------------------------------------------------------------------
  // Multi-Symbol Trading Control Panel Actions
  // ---------------------------------------------------------------------------
  app.post('/api/trade/manual', requireAuth, (req: AuthedRequest, res) => {
    const user = req.authUser!;
    const { side, lotSize, symbol } = req.body ?? {};
    if (side !== 'BUY' && side !== 'SELL') {
      res.status(400).json({ error: 'Trade side must be BUY or SELL.' });
      return;
    }
    if (user.risk.emergencyStopTriggered) {
      res.status(409).json({
        error: 'Emergency Stop is active. Reset Emergency Stop before opening new trades.',
      });
      return;
    }

    const targetSymbol =
      typeof symbol === 'string' && symbol.trim().length > 0
        ? symbol.trim()
        : user.activeSymbol;

    const symMeta = user.availableSymbols.find(
      (s) => s.available && s.symbol.toUpperCase() === targetSymbol.toUpperCase()
    );
    if (!symMeta) {
      res.status(404).json({
        error: `Symbol ${targetSymbol} is not available on your connected MT5 broker.`,
      });
      return;
    }

    const symCfg = user.symbolSettings[symMeta.symbol] ?? createDefaultSymbolSettings(symMeta, true);
    const parsedLot =
      typeof lotSize === 'number' && Number.isFinite(lotSize)
        ? Math.min(symMeta.maxLot, Math.max(symMeta.minLot, Math.round(lotSize * 100) / 100))
        : symCfg.lotSize;

    const eaConnected =
      user.mt5.status === 'EA_CONNECTED' &&
      user.mt5.lastHeartbeat !== null &&
      Date.now() - user.mt5.lastHeartbeat <= 30000;

    if (user.mt5.accountMode === 'REAL' && !eaConnected) {
      res.status(409).json({
        error:
          'REAL mode cannot execute simulated trades. Connect your Windows VPS MetaTrader 5 Expert Advisor first.',
      });
      return;
    }

    const currentOpen = eaConnected
      ? user.mt5.livePositions
      : user.trades.filter((t) => t.status === 'OPEN' && t.accountMode === 'DEMO');

    const maxPos = Math.min(10, Math.max(1, user.risk.maxPositions));
    if (currentOpen.length >= maxPos) {
      res.status(409).json({
        error: `Global maximum open positions (${maxPos}) reached across your account.`,
      });
      return;
    }

    if (eaConnected) {
      const analysis = tradingEngine.getMarketAnalysis(user, symMeta.symbol);
      const slDist = symCfg.useDynamicAtr
        ? analysis.atr14 * symCfg.atrSlMultiplier
        : symCfg.fixedSlPoints * symMeta.point;
      const tpDist = symCfg.useDynamicAtr
        ? analysis.atr14 * symCfg.atrTpMultiplier
        : symCfg.fixedTpPoints * symMeta.point;
      const refPrice = side === 'BUY' ? analysis.ask : analysis.bid;
      const factor = Math.pow(10, symMeta.digits);
      const stopLoss =
        side === 'BUY'
          ? Math.round((refPrice - slDist) * factor) / factor
          : Math.round((refPrice + slDist) * factor) / factor;
      const takeProfit =
        side === 'BUY'
          ? Math.round((refPrice + tpDist) * factor) / factor
          : Math.round((refPrice - tpDist) * factor) / factor;

      user.pendingEaCommands.push({
        id: `cmd_${crypto.randomUUID().slice(0, 8)}`,
        action: side,
        symbol: symMeta.symbol,
        lotSize: parsedLot,
        stopLoss,
        takeProfit,
        createdAt: Date.now(),
      });
      db.save();
      res.json({
        queuedForEa: true,
        message: `${side} ${parsedLot} ${symMeta.symbol} queued for MetaTrader 5 Expert Advisor.`,
        snapshot: tradingEngine.getDashboardSnapshot(user),
      });
      return;
    }

    const trade = tradingEngine.openSimulatedTrade(
      user,
      symMeta.symbol,
      side,
      parsedLot,
      `Manual ${side} ${symMeta.symbol} (${symCfg.timeframe})`
    );
    db.save();
    res.status(201).json({
      queuedForEa: false,
      trade,
      snapshot: tradingEngine.getDashboardSnapshot(user),
    });
  });

  app.post('/api/trade/close', requireAuth, (req: AuthedRequest, res) => {
    const user = req.authUser!;
    const { tradeId } = req.body ?? {};
    if (typeof tradeId !== 'string' || !tradeId) {
      res.status(400).json({ error: 'tradeId is required.' });
      return;
    }

    const eaConnected =
      user.mt5.status === 'EA_CONNECTED' &&
      user.mt5.lastHeartbeat !== null &&
      Date.now() - user.mt5.lastHeartbeat <= 30000;

    if (eaConnected) {
      user.pendingEaCommands.push({
        id: `cmd_${crypto.randomUUID().slice(0, 8)}`,
        action: 'CLOSE_TICKET',
        ticket: tradeId,
        createdAt: Date.now(),
      });
      db.save();
      res.json({
        queuedForEa: true,
        snapshot: tradingEngine.getDashboardSnapshot(user),
      });
      return;
    }

    const closed = tradingEngine.closeSimulatedTrade(user, tradeId, 'Manual Close');
    if (!closed) {
      res.status(404).json({ error: 'Open trade not found.' });
      return;
    }
    db.save();
    res.json({ closed, snapshot: tradingEngine.getDashboardSnapshot(user) });
  });

  app.post('/api/trade/close-all', requireAuth, (req: AuthedRequest, res) => {
    const user = req.authUser!;
    const eaConnected =
      user.mt5.status === 'EA_CONNECTED' &&
      user.mt5.lastHeartbeat !== null &&
      Date.now() - user.mt5.lastHeartbeat <= 30000;

    if (eaConnected) {
      user.pendingEaCommands.push({
        id: `cmd_${crypto.randomUUID().slice(0, 8)}`,
        action: 'CLOSE_ALL',
        createdAt: Date.now(),
      });
      db.save();
      res.json({ queuedForEa: true, snapshot: tradingEngine.getDashboardSnapshot(user) });
      return;
    }

    const closedCount = tradingEngine.closeAllSimulatedTrades(user, 'Close All');
    db.save();
    res.json({ closedCount, snapshot: tradingEngine.getDashboardSnapshot(user) });
  });

  app.post('/api/trade/emergency-stop', requireAuth, (req: AuthedRequest, res) => {
    const user = req.authUser!;
    user.risk.autoTrading = false;
    user.risk.emergencyStopTriggered = true;
    user.risk.autoPausedReason = 'Global Emergency Stop triggered by user';

    const eaConnected =
      user.mt5.status === 'EA_CONNECTED' &&
      user.mt5.lastHeartbeat !== null &&
      Date.now() - user.mt5.lastHeartbeat <= 30000;

    if (eaConnected) {
      user.pendingEaCommands.push({
        id: `cmd_${crypto.randomUUID().slice(0, 8)}`,
        action: 'EMERGENCY_STOP',
        createdAt: Date.now(),
      });
    } else {
      tradingEngine.closeAllSimulatedTrades(user, 'Emergency Stop');
    }

    db.save();
    res.json({ snapshot: tradingEngine.getDashboardSnapshot(user) });
  });

  app.post('/api/trade/reset-emergency', requireAuth, (req: AuthedRequest, res) => {
    const user = req.authUser!;
    user.risk.emergencyStopTriggered = false;
    user.risk.autoPausedReason = null;
    db.save();
    res.json({ snapshot: tradingEngine.getDashboardSnapshot(user) });
  });

  // ---------------------------------------------------------------------------
  // Global Risk & Engine Settings
  // ---------------------------------------------------------------------------
  app.put('/api/risk', requireAuth, (req: AuthedRequest, res) => {
    const user = req.authUser!;
    const body = req.body ?? {};
    const r = user.risk;

    if (typeof body.autoTrading === 'boolean') {
      if (body.autoTrading && r.emergencyStopTriggered) {
        res.status(409).json({
          error: 'Reset Global Emergency Stop before enabling Auto Trading.',
        });
        return;
      }
      if (
        body.autoTrading &&
        user.mt5.accountMode === 'REAL' &&
        user.mt5.status !== 'EA_CONNECTED'
      ) {
        res.status(409).json({
          error: 'Connect your MetaTrader 5 EA before enabling REAL Auto Trading.',
        });
        return;
      }
      r.autoTrading = body.autoTrading;
      if (body.autoTrading) r.autoPausedReason = null;
      if (user.mt5.status === 'EA_CONNECTED') {
        user.pendingEaCommands.push({
          id: `cmd_${crypto.randomUUID().slice(0, 8)}`,
          action: 'SET_AUTO',
          autoTrading: body.autoTrading,
          createdAt: Date.now(),
        });
      }
    }

    if (typeof body.allowSimultaneousHedging === 'boolean') {
      r.allowSimultaneousHedging = body.allowSimultaneousHedging;
    }
    if (typeof body.lotSize === 'number' && Number.isFinite(body.lotSize)) {
      r.lotSize = Math.min(5.0, Math.max(0.01, Math.round(body.lotSize * 100) / 100));
    }
    if (typeof body.maxPositions === 'number' && Number.isFinite(body.maxPositions)) {
      r.maxPositions = Math.min(10, Math.max(1, Math.round(body.maxPositions)));
    }
    if (typeof body.useDynamicAtr === 'boolean') r.useDynamicAtr = body.useDynamicAtr;
    if (typeof body.atrSlMultiplier === 'number' && Number.isFinite(body.atrSlMultiplier)) {
      r.atrSlMultiplier = Math.min(6, Math.max(0.5, Math.round(body.atrSlMultiplier * 10) / 10));
    }
    if (typeof body.atrTpMultiplier === 'number' && Number.isFinite(body.atrTpMultiplier)) {
      r.atrTpMultiplier = Math.min(10, Math.max(0.8, Math.round(body.atrTpMultiplier * 10) / 10));
    }
    if (typeof body.fixedSlPoints === 'number' && Number.isFinite(body.fixedSlPoints)) {
      r.fixedSlPoints = Math.min(5000, Math.max(50, Math.round(body.fixedSlPoints)));
    }
    if (typeof body.fixedTpPoints === 'number' && Number.isFinite(body.fixedTpPoints)) {
      r.fixedTpPoints = Math.min(10000, Math.max(80, Math.round(body.fixedTpPoints)));
    }
    if (typeof body.useBreakEven === 'boolean') r.useBreakEven = body.useBreakEven;
    if (typeof body.breakEvenTriggerPoints === 'number' && Number.isFinite(body.breakEvenTriggerPoints)) {
      r.breakEvenTriggerPoints = Math.min(2000, Math.max(30, Math.round(body.breakEvenTriggerPoints)));
    }
    if (typeof body.useTrailingStop === 'boolean') r.useTrailingStop = body.useTrailingStop;
    if (typeof body.trailingStopPoints === 'number' && Number.isFinite(body.trailingStopPoints)) {
      r.trailingStopPoints = Math.min(2000, Math.max(30, Math.round(body.trailingStopPoints)));
    }
    if (typeof body.maxDrawdownPercent === 'number' && Number.isFinite(body.maxDrawdownPercent)) {
      r.maxDrawdownPercent = Math.min(50, Math.max(1, Math.round(body.maxDrawdownPercent * 10) / 10));
    }
    if (typeof body.dailyLossLimit === 'number' && Number.isFinite(body.dailyLossLimit)) {
      r.dailyLossLimit = Math.min(100000, Math.max(25, Math.round(body.dailyLossLimit)));
    }
    if (typeof body.maxSpreadPoints === 'number' && Number.isFinite(body.maxSpreadPoints)) {
      r.maxSpreadPoints = Math.min(150, Math.max(5, Math.round(body.maxSpreadPoints)));
    }
    if (typeof body.minAtrVolatility === 'number' && Number.isFinite(body.minAtrVolatility)) {
      r.minAtrVolatility = Math.min(10, Math.max(0.0001, body.minAtrVolatility));
    }
    if (isValidTimeframe(body.timeframe)) {
      r.timeframe = body.timeframe;
    }

    r.neverIncreaseLotAfterLoss = true;

    db.save();
    res.json({ risk: r, snapshot: tradingEngine.getDashboardSnapshot(user) });
  });

  // ---------------------------------------------------------------------------
  // MT5 Broker & Account Connection Config
  // ---------------------------------------------------------------------------
  app.put('/api/mt5/config', requireAuth, (req: AuthedRequest, res) => {
    const user = req.authUser!;
    const { brokerName, server, login, password, accountMode, confirmRealTrading } = req.body ?? {};

    const nextMode: AccountMode =
      accountMode === 'REAL' ? 'REAL' : accountMode === 'DEMO' ? 'DEMO' : user.mt5.accountMode;

    if (nextMode === 'REAL' && user.mt5.accountMode !== 'REAL' && confirmRealTrading !== true) {
      res.status(400).json({
        error: 'Explicit user confirmation is required before switching to REAL trading mode.',
      });
      return;
    }

    if (typeof brokerName === 'string' && brokerName.trim().length > 0) {
      user.mt5.brokerName = brokerName.trim().slice(0, 60);
    }
    if (typeof server === 'string' && server.trim().length > 0) {
      user.mt5.server = server.trim().slice(0, 80);
    }
    if (typeof login === 'string' && login.trim().length > 0) {
      user.mt5.login = login.trim().slice(0, 40);
    }
    if (typeof password === 'string' && password.length > 0) {
      user.mt5.encryptedPassword = encryptMT5Password(password);
    }

    if (nextMode !== user.mt5.accountMode) {
      user.mt5.accountMode = nextMode;
      user.risk.autoTrading = false;
      if (user.mt5.status !== 'EA_CONNECTED') {
        user.mt5.status = nextMode === 'DEMO' ? 'SIMULATED_DEMO' : 'DISCONNECTED';
      }
    }

    db.save();
    res.json({
      mt5: db.toPublicMT5(user),
      snapshot: tradingEngine.getDashboardSnapshot(user),
    });
  });

  app.post('/api/mt5/regenerate-token', requireAuth, (req: AuthedRequest, res) => {
    const user = req.authUser!;
    user.mt5.eaToken = `ea_${crypto.randomBytes(18).toString('hex')}`;
    db.save();
    res.json({ mt5: db.toPublicMT5(user) });
  });

  // ---------------------------------------------------------------------------
  // Per-Symbol & Global Trading History + CSV Export
  // ---------------------------------------------------------------------------
  app.get('/api/history', requireAuth, (req: AuthedRequest, res) => {
    const user = req.authUser!;
    const filter = typeof req.query.filter === 'string' ? req.query.filter : 'ALL';
    const period = typeof req.query.period === 'string' ? req.query.period : 'ALL';
    const symbolFilter = typeof req.query.symbol === 'string' ? req.query.symbol.trim().toUpperCase() : 'ALL';
    const search = typeof req.query.search === 'string' ? req.query.search.trim().toLowerCase() : '';
    const sortBy = typeof req.query.sortBy === 'string' ? req.query.sortBy : 'openTime';
    const sortDir = req.query.sortDir === 'asc' ? 'asc' : 'desc';

    const eaConnected =
      user.mt5.status === 'EA_CONNECTED' &&
      user.mt5.lastHeartbeat !== null &&
      Date.now() - user.mt5.lastHeartbeat <= 30000;

    const baseList: TradeRecord[] = eaConnected
      ? [...user.mt5.livePositions, ...user.mt5.liveHistory]
      : user.trades.filter((t) => t.accountMode === user.mt5.accountMode);

    const now = Date.now();
    const startOfToday = new Date();
    startOfToday.setHours(0, 0, 0, 0);
    const periodCutoff =
      period === 'DAILY'
        ? startOfToday.getTime()
        : period === 'WEEKLY'
          ? now - 7 * 86400 * 1000
          : period === 'MONTHLY'
            ? now - 30 * 86400 * 1000
            : 0;

    const filtered = baseList.filter((t) => {
      if (symbolFilter !== 'ALL' && t.symbol !== symbolFilter) return false;
      if (periodCutoff > 0 && t.openTime < periodCutoff) return false;
      if (filter === 'BUY' && t.type !== 'BUY') return false;
      if (filter === 'SELL' && t.type !== 'SELL') return false;
      if (filter === 'OPEN' && t.status !== 'OPEN') return false;
      if (filter === 'CLOSED' && t.status !== 'CLOSED') return false;
      if (search) {
        const hay = `${t.symbol} ${t.category} ${t.ticket} ${t.type} ${t.reason} ${t.timeframe} ${t.status}`.toLowerCase();
        if (!hay.includes(search)) return false;
      }
      return true;
    });

    filtered.sort((a, b) => {
      let cmp = 0;
      if (sortBy === 'profitLoss') cmp = a.profitLoss - b.profitLoss;
      else if (sortBy === 'lotSize') cmp = a.lotSize - b.lotSize;
      else if (sortBy === 'entryPrice') cmp = a.entryPrice - b.entryPrice;
      else cmp = a.openTime - b.openTime;
      return sortDir === 'asc' ? cmp : -cmp;
    });

    const closedOnly = filtered.filter((t) => t.status === 'CLOSED');
    const totalProfit = closedOnly
      .filter((t) => t.profitLoss >= 0)
      .reduce((s, t) => s + t.profitLoss, 0);
    const totalLoss = closedOnly
      .filter((t) => t.profitLoss < 0)
      .reduce((s, t) => s + Math.abs(t.profitLoss), 0);
    const wins = closedOnly.filter((t) => t.profitLoss >= 0).length;

    res.json({
      trades: filtered,
      symbolStats: tradingEngine.computeSymbolPerformanceStats(user),
      summary: {
        totalCount: filtered.length,
        closedCount: closedOnly.length,
        totalProfit: Math.round(totalProfit * 100) / 100,
        totalLoss: Math.round(totalLoss * 100) / 100,
        winRate: closedOnly.length > 0 ? Math.round((wins / closedOnly.length) * 10000) / 100 : 0,
      },
    });
  });

  app.get('/api/history/export', requireAuth, (req: AuthedRequest, res) => {
    const user = req.authUser!;
    const symbolFilter = typeof req.query.symbol === 'string' ? req.query.symbol.trim().toUpperCase() : 'ALL';
    const eaConnected =
      user.mt5.status === 'EA_CONNECTED' &&
      user.mt5.lastHeartbeat !== null &&
      Date.now() - user.mt5.lastHeartbeat <= 30000;

    const list: TradeRecord[] = (
      eaConnected
        ? [...user.mt5.livePositions, ...user.mt5.liveHistory]
        : user.trades.filter((t) => t.accountMode === user.mt5.accountMode)
    ).filter((t) => symbolFilter === 'ALL' || t.symbol === symbolFilter);

    const headers = [
      'Ticket',
      'Symbol',
      'Category',
      'Type',
      'Status',
      'AccountMode',
      'Source',
      'LotSize',
      'EntryPrice',
      'ExitPrice',
      'StopLoss',
      'TakeProfit',
      'OpenTime',
      'CloseTime',
      'ProfitLoss',
      'Timeframe',
      'Reason',
    ];

    const rows = list.map((t) =>
      [
        t.ticket,
        t.symbol,
        t.category,
        t.type,
        t.status,
        t.accountMode,
        t.source,
        t.lotSize.toFixed(2),
        t.entryPrice,
        t.exitPrice !== null ? t.exitPrice : '',
        t.stopLoss,
        t.takeProfit,
        new Date(t.openTime).toISOString(),
        t.closeTime ? new Date(t.closeTime).toISOString() : '',
        t.profitLoss.toFixed(2),
        t.timeframe,
        t.reason,
      ]
        .map(sanitizeCsvCell)
        .join(',')
    );

    const csv = [headers.map(sanitizeCsvCell).join(','), ...rows].join('\r\n');
    res.setHeader('Content-Type', 'text/csv; charset=utf-8');
    res.setHeader('Content-Disposition', 'attachment; filename="ai_scalping_bot_history.csv"');
    res.send(csv);
  });

  // ---------------------------------------------------------------------------
  // MetaTrader 5 Expert Advisor (Windows VPS) Bridge Endpoints
  // ---------------------------------------------------------------------------
  app.post('/api/mt5/ea/heartbeat', requireEaAuth, (req: AuthedRequest, res) => {
    const user = req.authUser!;
    const { terminalInfo, brokerName, server, login, accountMode } = req.body ?? {};
    user.mt5.status = 'EA_CONNECTED';
    user.mt5.lastHeartbeat = Date.now();
    if (typeof terminalInfo === 'string') user.mt5.terminalInfo = terminalInfo.slice(0, 120);
    if (typeof brokerName === 'string' && brokerName.trim()) user.mt5.brokerName = brokerName.trim();
    if (typeof server === 'string' && server.trim()) user.mt5.server = server.trim();
    if (typeof login === 'string' && login.trim()) user.mt5.login = login.trim();
    if (accountMode === 'DEMO' || accountMode === 'REAL') user.mt5.accountMode = accountMode;
    db.save();
    res.json({ ok: true, serverTime: Date.now() });
  });

  app.post('/api/mt5/ea/symbols', requireEaAuth, (req: AuthedRequest, res) => {
    const user = req.authUser!;
    const rawSymbols = req.body?.symbols;
    if (!Array.isArray(rawSymbols) || rawSymbols.length === 0) {
      res.status(400).json({ error: 'symbols array is required.' });
      return;
    }

    const parsedCatalog: BrokerSymbol[] = [];
    for (const item of rawSymbols.slice(0, 1000)) {
      if (!item || typeof item.symbol !== 'string' || !item.symbol.trim()) continue;
      const name = item.symbol.trim();
      const digits = Math.min(6, Math.max(0, Number(item.digits ?? 2)));
      const point = Number(item.point ?? Math.pow(10, -digits));
      const catHint = typeof item.category === 'string' ? item.category.toUpperCase() : '';
      const validCat = ASSET_CATEGORIES.some((c) => c.id === catHint)
        ? (catHint as BrokerSymbol['category'])
        : categorizeMt5Symbol(name, String(item.path ?? ''));
      const bid = Number(item.bid ?? item.basePrice ?? 1);
      const ask = Number(item.ask ?? bid);

      const symObj: BrokerSymbol = {
        symbol: name,
        description:
          typeof item.description === 'string' && item.description.trim()
            ? item.description.trim().slice(0, 80)
            : `${name} (${validCat})`,
        category: validCat,
        digits,
        point: point > 0 ? point : Math.pow(10, -digits),
        contractSize: Number(item.contractSize ?? 1),
        minLot: Math.max(0.01, Number(item.minLot ?? 0.01)),
        maxLot: Math.min(100, Math.max(0.01, Number(item.maxLot ?? 5.0))),
        lotStep: Math.max(0.01, Number(item.lotStep ?? 0.01)),
        basePrice: bid > 0 ? bid : 1,
        spreadDefaultPoints: Math.max(1, Number(item.spread ?? 15)),
        source: 'MT5_BROKER_LIVE',
        available: item.available !== false,
      };
      parsedCatalog.push(symObj);
      tradingEngine.updateFeedQuoteFromBroker(symObj, bid, ask);

      if (!user.symbolSettings[symObj.symbol]) {
        const baseUpper = symObj.symbol.toUpperCase();
        user.symbolSettings[symObj.symbol] = createDefaultSymbolSettings(
          symObj,
          baseUpper.startsWith('XAUUSD') ||
            baseUpper.startsWith('BTCUSD') ||
            baseUpper.startsWith('ETHUSD')
        );
      }
    }

    if (parsedCatalog.length > 0) {
      // Replace catalog with live broker-supported symbols so unavailable symbols are excluded
      user.availableSymbols = parsedCatalog;
      if (!parsedCatalog.some((s) => s.available && s.symbol === user.activeSymbol)) {
        user.activeSymbol = parsedCatalog.find((s) => s.available)?.symbol ?? parsedCatalog[0].symbol;
      }
      user.mt5.symbolCatalogSource = 'MT5_BROKER_LIVE';
      user.mt5.symbolsLastSyncedAt = Date.now();
      user.mt5.lastHeartbeat = Date.now();
      user.mt5.status = 'EA_CONNECTED';
      db.save();
    }

    res.json({ ok: true, syncedCount: parsedCatalog.length });
  });

  app.post('/api/mt5/ea/sync', requireEaAuth, (req: AuthedRequest, res) => {
    const user = req.authUser!;
    const { balance, equity, brokerName, server, login, accountMode, openPositions, closedHistory } =
      req.body ?? {};

    user.mt5.status = 'EA_CONNECTED';
    user.mt5.lastHeartbeat = Date.now();
    if (typeof balance === 'number' && Number.isFinite(balance)) user.mt5.liveBalance = balance;
    if (typeof equity === 'number' && Number.isFinite(equity)) user.mt5.liveEquity = equity;
    if (typeof brokerName === 'string' && brokerName.trim()) user.mt5.brokerName = brokerName.trim();
    if (typeof server === 'string' && server.trim()) user.mt5.server = server.trim();
    if (typeof login === 'string' && login.trim()) user.mt5.login = login.trim();
    if (accountMode === 'DEMO' || accountMode === 'REAL') user.mt5.accountMode = accountMode;

    if (Array.isArray(openPositions)) {
      user.mt5.livePositions = openPositions.slice(0, 20).map((p: Record<string, unknown>) => {
        const symName = String(p.symbol ?? 'XAUUSD').trim();
        return {
          id: String(p.ticket ?? crypto.randomUUID()),
          ticket: String(p.ticket ?? ''),
          userId: user.id,
          symbol: symName,
          category: categorizeMt5Symbol(symName),
          type: p.type === 'SELL' ? 'SELL' : 'BUY',
          status: 'OPEN',
          accountMode: user.mt5.accountMode,
          source: 'MT5_EA_LIVE',
          lotSize: Number(p.lotSize ?? 0.01),
          entryPrice: Number(p.entryPrice ?? 0),
          currentPrice: Number(p.currentPrice ?? p.entryPrice ?? 0),
          exitPrice: null,
          stopLoss: Number(p.stopLoss ?? 0),
          takeProfit: Number(p.takeProfit ?? 0),
          breakEvenApplied: Boolean(p.breakEvenApplied),
          trailingStopActive: Boolean(p.trailingStopActive),
          profitLoss: Number(p.profitLoss ?? 0),
          openTime: Number(p.openTime ?? Date.now()),
          closeTime: null,
          reason: String(p.reason ?? 'MT5 EA Live Position'),
          timeframe: isValidTimeframe(p.timeframe) ? p.timeframe : 'M1',
        };
      });
    }

    if (Array.isArray(closedHistory)) {
      user.mt5.liveHistory = closedHistory.slice(0, 250).map((h: Record<string, unknown>) => {
        const symName = String(h.symbol ?? 'XAUUSD').trim();
        return {
          id: String(h.ticket ?? crypto.randomUUID()),
          ticket: String(h.ticket ?? ''),
          userId: user.id,
          symbol: symName,
          category: categorizeMt5Symbol(symName),
          type: h.type === 'SELL' ? 'SELL' : 'BUY',
          status: 'CLOSED',
          accountMode: user.mt5.accountMode,
          source: 'MT5_EA_LIVE',
          lotSize: Number(h.lotSize ?? 0.01),
          entryPrice: Number(h.entryPrice ?? 0),
          currentPrice: Number(h.exitPrice ?? h.entryPrice ?? 0),
          exitPrice: Number(h.exitPrice ?? 0),
          stopLoss: Number(h.stopLoss ?? 0),
          takeProfit: Number(h.takeProfit ?? 0),
          breakEvenApplied: false,
          trailingStopActive: false,
          profitLoss: Number(h.profitLoss ?? 0),
          openTime: Number(h.openTime ?? Date.now()),
          closeTime: Number(h.closeTime ?? Date.now()),
          reason: String(h.reason ?? 'MT5 EA History'),
          timeframe: isValidTimeframe(h.timeframe) ? h.timeframe : 'M1',
        };
      });
    }

    db.save();
    res.json({ ok: true, risk: user.risk, symbolSettings: user.symbolSettings });
  });

  app.get('/api/mt5/ea/commands', requireEaAuth, (req: AuthedRequest, res) => {
    const user = req.authUser!;
    const commands = [...user.pendingEaCommands];
    user.pendingEaCommands = [];
    db.save();
    res.json({ commands, risk: user.risk, symbolSettings: user.symbolSettings });
  });

  app.post('/api/mt5/ea/trade-result', requireEaAuth, (req: AuthedRequest, res) => {
    const user = req.authUser!;
    user.mt5.lastHeartbeat = Date.now();
    db.save();
    res.json({ ok: true });
  });

  // ---------------------------------------------------------------------------
  // Vite / Static Frontend Serving + HTTP/WS Server
  // ---------------------------------------------------------------------------
  const server = http.createServer(app);
  const hmrEnabled = process.env.DISABLE_HMR !== 'true';
  let viteClose: (() => Promise<void>) | null = null;

  if (process.env.NODE_ENV !== 'production') {
    const { createServer: createViteServer } = await import('vite');
    const vite = await createViteServer({
      server: {
        middlewareMode: true,
        hmr: hmrEnabled ? { server, path: '/__vite_hmr' } : false,
        watch: process.env.DISABLE_HMR === 'true' ? null : {},
      },
      appType: 'spa',
    });
    viteClose = () => vite.close();
    app.use(vite.middlewares);
  } else {
    const distPath = path.resolve(process.cwd(), 'dist');
    app.use(express.static(distPath));
    app.get('*', (_req, res) => {
      res.sendFile(path.join(distPath, 'index.html'));
    });
  }

  const wss = new WebSocketServer({ noServer: true });
  wss.on('error', (err) => {
    console.error('WebSocketServer error:', err);
  });

  server.on('upgrade', (req, socket, head) => {
    try {
      const pathname = new URL(req.url ?? '', `http://localhost:${PORT}`).pathname;
      if (pathname === '/ws') {
        wss.handleUpgrade(req, socket, head, (ws) => {
          wss.emit('connection', ws, req);
        });
      } else if (!hmrEnabled) {
        socket.destroy();
      }
    } catch {
      socket.destroy();
    }
  });

  interface ClientSocketState {
    ws: WebSocket;
    userId: string;
    timeframe: Timeframe;
    symbol: string;
  }

  const clients = new Set<ClientSocketState>();

  wss.on('connection', (ws, req) => {
    try {
      const url = new URL(req.url ?? '', `http://localhost:${PORT}`);
      const token = url.searchParams.get('token') ?? '';
      const verified = verifySessionToken(token);
      if (!verified) {
        ws.close(4001, 'Unauthorized');
        return;
      }
      const user = db.getUserById(verified.userId);
      if (!user) {
        ws.close(4001, 'User not found');
        return;
      }
      const tfParam = url.searchParams.get('timeframe');
      const symParam = url.searchParams.get('symbol')?.trim();
      const matchedWsSym = symParam
        ? user.availableSymbols.find(
            (s) => s.available && s.symbol.toUpperCase() === symParam.toUpperCase()
          )
        : undefined;
      const activeSym = matchedWsSym ? matchedWsSym.symbol : user.activeSymbol;

      const state: ClientSocketState = {
        ws,
        userId: user.id,
        timeframe: isValidTimeframe(tfParam) ? tfParam : user.risk.timeframe,
        symbol: activeSym,
      };
      clients.add(state);

      ws.on('error', () => {
        clients.delete(state);
      });

      ws.send(
        JSON.stringify({
          type: 'snapshot',
          data: tradingEngine.getDashboardSnapshot(user, state.timeframe, state.symbol),
        })
      );

      ws.on('message', (raw) => {
        try {
          const msg = JSON.parse(raw.toString()) as {
            type?: string;
            timeframe?: unknown;
            symbol?: unknown;
          };
          const freshUser = db.getUserById(state.userId);
          if (!freshUser) return;

          if (msg.type === 'SET_TIMEFRAME' && isValidTimeframe(msg.timeframe)) {
            state.timeframe = msg.timeframe;
          }
          if (typeof msg.symbol === 'string') {
            const symRaw = msg.symbol.trim();
            const foundSym = freshUser.availableSymbols.find(
              (s) => s.available && s.symbol.toUpperCase() === symRaw.toUpperCase()
            );
            if (foundSym) {
              state.symbol = foundSym.symbol;
              freshUser.activeSymbol = foundSym.symbol;
              db.save();
            }
          }
          if (ws.readyState === WebSocket.OPEN) {
            ws.send(
              JSON.stringify({
                type: 'snapshot',
                data: tradingEngine.getDashboardSnapshot(freshUser, state.timeframe, state.symbol),
              })
            );
          }
        } catch {
          // Ignore malformed WS payloads
        }
      });

      ws.on('close', () => {
        clients.delete(state);
      });
    } catch {
      ws.close();
    }
  });

  const tickInterval = setInterval(() => {
    tradingEngine.stepMarketTick();
    for (const client of clients) {
      if (client.ws.readyState === WebSocket.OPEN) {
        const user = db.getUserById(client.userId);
        if (user) {
          client.ws.send(
            JSON.stringify({
              type: 'snapshot',
              data: tradingEngine.getDashboardSnapshot(user, client.timeframe, client.symbol),
            })
          );
        }
      }
    }
  }, 1000);

  let listenRetries = 0;
  server.on('error', (err: NodeJS.ErrnoException) => {
    if (err.code === 'EADDRINUSE' && listenRetries < 2) {
      listenRetries += 1;
      console.warn(`Port ${PORT} in use, retrying (${listenRetries}/2)...`);
      setTimeout(() => {
        server.listen(PORT, '0.0.0.0');
      }, 1000);
      return;
    }
    console.error('HTTP server error:', err);
    clearInterval(tickInterval);
    process.exit(1);
  });

  const shutdown = async () => {
    clearInterval(tickInterval);
    for (const client of clients) {
      client.ws.close();
    }
    wss.close();
    if (viteClose) {
      await viteClose().catch(() => {});
    }
    server.close(() => process.exit(0));
  };

  process.once('SIGINT', () => void shutdown());
  process.once('SIGTERM', () => void shutdown());

  server.listen(PORT, '0.0.0.0', () => {
    console.log(`AI SCALPING BOT server running on http://0.0.0.0:${PORT}`);
  });
}

startServer().catch((err) => {
  console.error('Failed to start server:', err);
  process.exit(1);
});
