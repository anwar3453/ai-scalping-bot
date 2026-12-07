import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import type {
  AccountMode,
  BrokerSymbol,
  DemoTestReport,
  MT5ConnectionInfo,
  RiskSettings,
  SymbolSettings,
  TradeRecord,
  UserProfile,
} from '../src/types/trading.ts';
import {
  EXNESS_DEMO_DEFAULT_CATALOG,
  categorizeMt5Symbol,
  createDefaultSymbolSettings,
} from './symbolCatalog.ts';

export interface StoredMT5State {
  brokerName: string;
  server: string;
  login: string;
  encryptedPassword: string | null;
  accountMode: AccountMode;
  status: 'DISCONNECTED' | 'SIMULATED_DEMO' | 'EA_CONNECTED';
  eaToken: string;
  lastHeartbeat: number | null;
  terminalInfo: string | null;
  liveBalance: number | null;
  liveEquity: number | null;
  livePositions: TradeRecord[];
  liveHistory: TradeRecord[];
  symbolCatalogSource: 'EXNESS_DEMO_CATALOG' | 'MT5_BROKER_LIVE';
  symbolsLastSyncedAt: number | null;
}

export interface StoredEaCommand {
  id: string;
  action:
    | 'BUY'
    | 'SELL'
    | 'CLOSE_ALL'
    | 'CLOSE_TICKET'
    | 'SET_AUTO'
    | 'EMERGENCY_STOP'
    | 'REFRESH_SYMBOLS';
  symbol?: string;
  lotSize?: number;
  stopLoss?: number;
  takeProfit?: number;
  ticket?: string;
  autoTrading?: boolean;
  createdAt: number;
}

export interface StoredUserRecord {
  id: string;
  fullName: string;
  email: string;
  passwordHash: string;
  recoveryCodeHash: string;
  createdAt: number;
  demoBalance: number;
  activeSymbol: string;
  availableSymbols: BrokerSymbol[];
  symbolSettings: Record<string, SymbolSettings>;
  demoTestReport: DemoTestReport | null;
  mt5: StoredMT5State;
  risk: RiskSettings;
  trades: TradeRecord[];
  pendingEaCommands: StoredEaCommand[];
}

interface DatabaseSchema {
  users: Record<string, StoredUserRecord>;
  emailIndex: Record<string, string>;
}

const DATA_DIR = path.resolve(process.cwd(), 'data');
const DB_FILE = path.join(DATA_DIR, 'bot_db.json');

const SESSION_SECRET =
  process.env.AUTH_SESSION_SECRET && process.env.AUTH_SESSION_SECRET.trim().length > 0
    ? process.env.AUTH_SESSION_SECRET.trim()
    : crypto.randomBytes(32).toString('hex');

const MT5_KEY_SOURCE =
  process.env.MT5_CREDENTIAL_KEY && process.env.MT5_CREDENTIAL_KEY.trim().length > 0
    ? process.env.MT5_CREDENTIAL_KEY.trim()
    : crypto.randomBytes(32).toString('hex');

const MT5_AES_KEY = crypto.scryptSync(MT5_KEY_SOURCE, 'ai-scalping-bot-mt5-salt', 32);

export function hashSecret(value: string): string {
  const salt = crypto.randomBytes(16).toString('hex');
  const derived = crypto.scryptSync(value, salt, 64).toString('hex');
  return `${salt}:${derived}`;
}

export function verifySecret(value: string, storedHash: string): boolean {
  const parts = storedHash.split(':');
  if (parts.length !== 2) return false;
  const [salt, hexHash] = parts;
  if (!salt || !hexHash) return false;
  const expected = Buffer.from(hexHash, 'hex');
  const actual = crypto.scryptSync(value, salt, 64);
  if (expected.length !== actual.length) return false;
  return crypto.timingSafeEqual(expected, actual);
}

export function encryptMT5Password(plainPassword: string): string {
  const iv = crypto.randomBytes(12);
  const cipher = crypto.createCipheriv('aes-256-gcm', MT5_AES_KEY, iv);
  const encrypted = Buffer.concat([cipher.update(plainPassword, 'utf8'), cipher.final()]);
  const authTag = cipher.getAuthTag();
  return `${iv.toString('hex')}:${authTag.toString('hex')}:${encrypted.toString('hex')}`;
}

export function decryptMT5Password(payload: string): string | null {
  try {
    const parts = payload.split(':');
    if (parts.length !== 3) return null;
    const iv = Buffer.from(parts[0], 'hex');
    const authTag = Buffer.from(parts[1], 'hex');
    const ciphertext = Buffer.from(parts[2], 'hex');
    const decipher = crypto.createDecipheriv('aes-256-gcm', MT5_AES_KEY, iv);
    decipher.setAuthTag(authTag);
    const decrypted = Buffer.concat([decipher.update(ciphertext), decipher.final()]);
    return decrypted.toString('utf8');
  } catch {
    return null;
  }
}

export function signSessionToken(userId: string, email: string): string {
  const header = Buffer.from(JSON.stringify({ alg: 'HS256', typ: 'JWT' })).toString('base64url');
  const exp = Date.now() + 1000 * 60 * 60 * 24 * 7;
  const payload = Buffer.from(JSON.stringify({ sub: userId, email, exp })).toString('base64url');
  const sig = crypto
    .createHmac('sha256', SESSION_SECRET)
    .update(`${header}.${payload}`)
    .digest('base64url');
  return `${header}.${payload}.${sig}`;
}

export function verifySessionToken(token: string): { userId: string; email: string } | null {
  try {
    const parts = token.split('.');
    if (parts.length !== 3) return null;
    const [header, payload, sig] = parts;
    const expectedSig = crypto
      .createHmac('sha256', SESSION_SECRET)
      .update(`${header}.${payload}`)
      .digest('base64url');
    const sigBuf = Buffer.from(sig);
    const expectedBuf = Buffer.from(expectedSig);
    if (sigBuf.length !== expectedBuf.length || !crypto.timingSafeEqual(sigBuf, expectedBuf)) {
      return null;
    }
    const parsed = JSON.parse(Buffer.from(payload, 'base64url').toString('utf8')) as {
      sub?: string;
      email?: string;
      exp?: number;
    };
    if (!parsed.sub || !parsed.email || !parsed.exp || parsed.exp < Date.now()) {
      return null;
    }
    return { userId: parsed.sub, email: parsed.email };
  } catch {
    return null;
  }
}

export function createDefaultRiskSettings(): RiskSettings {
  return {
    autoTrading: false,
    allowSimultaneousHedging: true,
    lotSize: 0.01,
    maxPositions: 10,
    useDynamicAtr: true,
    atrPeriod: 14,
    atrSlMultiplier: 1.5,
    atrTpMultiplier: 2.4,
    fixedSlPoints: 250,
    fixedTpPoints: 400,
    useBreakEven: true,
    breakEvenTriggerPoints: 150,
    useTrailingStop: true,
    trailingStopPoints: 120,
    maxDrawdownPercent: 10,
    dailyLossLimit: 500,
    maxSpreadPoints: 35,
    minAtrVolatility: 0.35,
    timeframe: 'M1',
    emergencyStopTriggered: false,
    autoPausedReason: null,
    neverIncreaseLotAfterLoss: true,
  };
}

export function createDefaultMT5State(): StoredMT5State {
  return {
    brokerName: 'EXNESS DEMO',
    server: 'Exness-MT5Trial',
    login: 'EXNESS-DEMO-1001',
    encryptedPassword: null,
    accountMode: 'DEMO',
    status: 'SIMULATED_DEMO',
    eaToken: `ea_${crypto.randomBytes(18).toString('hex')}`,
    lastHeartbeat: null,
    terminalInfo: null,
    liveBalance: null,
    liveEquity: null,
    livePositions: [],
    liveHistory: [],
    symbolCatalogSource: 'EXNESS_DEMO_CATALOG',
    symbolsLastSyncedAt: Date.now(),
  };
}

const DEFAULT_MONITORED_SET = new Set(['XAUUSD', 'BTCUSD', 'ETHUSD', 'EURUSD']);

export function createDefaultSymbolMap(catalog: BrokerSymbol[]): Record<string, SymbolSettings> {
  const map: Record<string, SymbolSettings> = {};
  for (const sym of catalog) {
    map[sym.symbol] = createDefaultSymbolSettings(sym, DEFAULT_MONITORED_SET.has(sym.symbol));
  }
  return map;
}

class PersistentDatabase {
  private data: DatabaseSchema = { users: {}, emailIndex: {} };

  constructor() {
    this.load();
  }

  private normalizeUser(user: StoredUserRecord): StoredUserRecord {
    if (!Array.isArray(user.availableSymbols) || user.availableSymbols.length === 0) {
      user.availableSymbols = EXNESS_DEMO_DEFAULT_CATALOG.map((s) => ({ ...s }));
    }
    if (!user.symbolSettings || typeof user.symbolSettings !== 'object') {
      user.symbolSettings = createDefaultSymbolMap(user.availableSymbols);
    } else {
      for (const sym of user.availableSymbols) {
        if (!user.symbolSettings[sym.symbol]) {
          user.symbolSettings[sym.symbol] = createDefaultSymbolSettings(
            sym,
            DEFAULT_MONITORED_SET.has(sym.symbol)
          );
        }
      }
    }
    if (!user.activeSymbol || !user.availableSymbols.some((s) => s.symbol === user.activeSymbol)) {
      user.activeSymbol = user.availableSymbols.some((s) => s.symbol === 'XAUUSD')
        ? 'XAUUSD'
        : user.availableSymbols[0]?.symbol ?? 'XAUUSD';
    }
    if (!user.mt5.symbolCatalogSource) {
      user.mt5.symbolCatalogSource = 'EXNESS_DEMO_CATALOG';
    }
    if (user.mt5.symbolsLastSyncedAt === undefined) {
      user.mt5.symbolsLastSyncedAt = Date.now();
    }
    if (user.demoTestReport === undefined) {
      user.demoTestReport = null;
    }
    user.trades = (user.trades ?? []).map((t) => ({
      ...t,
      symbol: t.symbol || 'XAUUSD',
      category: t.category || categorizeMt5Symbol(t.symbol || 'XAUUSD'),
    }));
    return user;
  }

  private load(): void {
    try {
      if (!fs.existsSync(DATA_DIR)) {
        fs.mkdirSync(DATA_DIR, { recursive: true });
      }
      if (fs.existsSync(DB_FILE)) {
        const raw = fs.readFileSync(DB_FILE, 'utf8');
        const parsed = JSON.parse(raw) as Partial<DatabaseSchema>;
        if (parsed && parsed.users && parsed.emailIndex) {
          const normalizedUsers: Record<string, StoredUserRecord> = {};
          for (const [id, u] of Object.entries(parsed.users)) {
            normalizedUsers[id] = this.normalizeUser(u);
          }
          this.data = {
            users: normalizedUsers,
            emailIndex: parsed.emailIndex,
          };
        }
      }
    } catch {
      this.data = { users: {}, emailIndex: {} };
    }
  }

  public save(): void {
    if (!fs.existsSync(DATA_DIR)) {
      fs.mkdirSync(DATA_DIR, { recursive: true });
    }
    const tmpPath = `${DB_FILE}.${process.pid}.tmp`;
    fs.writeFileSync(tmpPath, JSON.stringify(this.data, null, 2), 'utf8');
    fs.renameSync(tmpPath, DB_FILE);
  }

  public getUserById(userId: string): StoredUserRecord | null {
    return this.data.users[userId] ?? null;
  }

  public getUserByEmail(email: string): StoredUserRecord | null {
    const normalized = email.trim().toLowerCase();
    const id = this.data.emailIndex[normalized];
    if (!id) return null;
    return this.data.users[id] ?? null;
  }

  public getUserByEaToken(eaToken: string): StoredUserRecord | null {
    if (!eaToken) return null;
    for (const user of Object.values(this.data.users)) {
      if (user.mt5.eaToken === eaToken) {
        return user;
      }
    }
    return null;
  }

  public getAllUsers(): StoredUserRecord[] {
    return Object.values(this.data.users);
  }

  public createUser(params: {
    fullName: string;
    email: string;
    password: string;
    recoveryCode: string;
  }): StoredUserRecord {
    const normalizedEmail = params.email.trim().toLowerCase();
    const id = `usr_${crypto.randomUUID()}`;
    const defaultCatalog = EXNESS_DEMO_DEFAULT_CATALOG.map((s) => ({ ...s }));
    const user: StoredUserRecord = {
      id,
      fullName: params.fullName.trim(),
      email: normalizedEmail,
      passwordHash: hashSecret(params.password),
      recoveryCodeHash: hashSecret(params.recoveryCode.trim()),
      createdAt: Date.now(),
      demoBalance: 10000.0,
      activeSymbol: 'XAUUSD',
      availableSymbols: defaultCatalog,
      symbolSettings: createDefaultSymbolMap(defaultCatalog),
      demoTestReport: null,
      mt5: createDefaultMT5State(),
      risk: createDefaultRiskSettings(),
      trades: [],
      pendingEaCommands: [],
    };
    this.data.users[id] = user;
    this.data.emailIndex[normalizedEmail] = id;
    this.save();
    return user;
  }

  public toPublicUser(user: StoredUserRecord): UserProfile {
    return {
      id: user.id,
      fullName: user.fullName,
      email: user.email,
      createdAt: user.createdAt,
    };
  }

  public toPublicMT5(user: StoredUserRecord): MT5ConnectionInfo {
    const eaStale =
      user.mt5.status === 'EA_CONNECTED' &&
      user.mt5.lastHeartbeat !== null &&
      Date.now() - user.mt5.lastHeartbeat > 30000;

    return {
      brokerName: user.mt5.brokerName,
      server: user.mt5.server,
      login: user.mt5.login,
      accountMode: user.mt5.accountMode,
      status: eaStale
        ? user.mt5.accountMode === 'DEMO'
          ? 'SIMULATED_DEMO'
          : 'DISCONNECTED'
        : user.mt5.status,
      eaToken: user.mt5.eaToken,
      lastHeartbeat: user.mt5.lastHeartbeat,
      terminalInfo: user.mt5.terminalInfo,
      hasSavedPassword: Boolean(user.mt5.encryptedPassword),
      symbolCatalogSource: user.mt5.symbolCatalogSource,
      symbolsLastSyncedAt: user.mt5.symbolsLastSyncedAt,
      totalAvailableSymbols: user.availableSymbols.filter((s) => s.available).length,
    };
  }
}

export const db = new PersistentDatabase();
