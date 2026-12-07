import type {
  AccountMode,
  DashboardSnapshot,
  DemoTestReport,
  RiskSettings,
  SymbolPerformanceStats,
  SymbolSettings,
  Timeframe,
  TradeRecord,
  TradeSide,
  UserProfile,
} from '../types/trading.ts';

class ApiClient {
  private token: string | null = null;

  public setToken(token: string | null): void {
    this.token = token;
  }

  public getToken(): string | null {
    return this.token;
  }

  private async request<T>(path: string, options: RequestInit = {}): Promise<T> {
    const headers: Record<string, string> = {
      'Content-Type': 'application/json',
      ...((options.headers as Record<string, string>) ?? {}),
    };
    if (this.token) {
      headers['Authorization'] = `Bearer ${this.token}`;
    }

    const res = await fetch(path, { ...options, headers });
    const contentType = res.headers.get('content-type') ?? '';
    if (!contentType.includes('application/json')) {
      if (!res.ok) throw new Error(`Request failed (${res.status})`);
      return (await res.text()) as unknown as T;
    }

    const data = (await res.json()) as T & { error?: string };
    if (!res.ok) {
      throw new Error(data.error || `Request failed with status ${res.status}`);
    }
    return data;
  }

  public register(payload: {
    fullName: string;
    email: string;
    password: string;
    recoveryCode: string;
  }) {
    return this.request<{ token: string; user: UserProfile; snapshot: DashboardSnapshot }>(
      '/api/auth/register',
      { method: 'POST', body: JSON.stringify(payload) }
    );
  }

  public login(payload: { email: string; password: string }) {
    return this.request<{ token: string; user: UserProfile; snapshot: DashboardSnapshot }>(
      '/api/auth/login',
      { method: 'POST', body: JSON.stringify(payload) }
    );
  }

  public forgotPassword(payload: {
    email: string;
    recoveryCode: string;
    newPassword: string;
  }) {
    return this.request<{ ok: boolean; message: string }>('/api/auth/forgot-password', {
      method: 'POST',
      body: JSON.stringify(payload),
    });
  }

  public updateProfile(payload: {
    fullName: string;
    currentPassword?: string;
    newPassword?: string;
  }) {
    return this.request<{ user: UserProfile }>('/api/auth/profile', {
      method: 'PUT',
      body: JSON.stringify(payload),
    });
  }

  public logout() {
    return this.request<{ ok: boolean }>('/api/auth/logout', { method: 'POST' });
  }

  public getDashboard(timeframe?: Timeframe, symbol?: string) {
    const params = new URLSearchParams();
    if (timeframe) params.set('timeframe', timeframe);
    if (symbol) params.set('symbol', symbol);
    const q = params.toString() ? `?${params.toString()}` : '';
    return this.request<DashboardSnapshot>(`/api/dashboard${q}`);
  }

  public setActiveSymbol(symbol: string) {
    return this.request<{ snapshot: DashboardSnapshot }>('/api/symbols/active', {
      method: 'PUT',
      body: JSON.stringify({ symbol }),
    });
  }

  public updateSymbolSettings(symbol: string, patch: Partial<SymbolSettings>) {
    return this.request<{ symbolSettings: SymbolSettings; snapshot: DashboardSnapshot }>(
      `/api/symbols/${encodeURIComponent(symbol)}/settings`,
      { method: 'PUT', body: JSON.stringify(patch) }
    );
  }

  public refreshMt5Symbols() {
    return this.request<{ queuedForEa: boolean; message: string; snapshot: DashboardSnapshot }>(
      '/api/mt5/refresh-symbols',
      { method: 'POST' }
    );
  }

  public testAllDemoSymbols() {
    return this.request<{ report: DemoTestReport; snapshot: DashboardSnapshot }>(
      '/api/mt5/test-all-symbols',
      { method: 'POST' }
    );
  }

  public placeManualTrade(payload: { side: TradeSide; lotSize: number; symbol?: string }) {
    return this.request<{
      queuedForEa: boolean;
      message?: string;
      snapshot: DashboardSnapshot;
    }>('/api/trade/manual', {
      method: 'POST',
      body: JSON.stringify(payload),
    });
  }

  public closeTrade(tradeId: string) {
    return this.request<{ snapshot: DashboardSnapshot }>('/api/trade/close', {
      method: 'POST',
      body: JSON.stringify({ tradeId }),
    });
  }

  public closeAllTrades() {
    return this.request<{ snapshot: DashboardSnapshot }>('/api/trade/close-all', {
      method: 'POST',
    });
  }

  public emergencyStop() {
    return this.request<{ snapshot: DashboardSnapshot }>('/api/trade/emergency-stop', {
      method: 'POST',
    });
  }

  public resetEmergencyStop() {
    return this.request<{ snapshot: DashboardSnapshot }>('/api/trade/reset-emergency', {
      method: 'POST',
    });
  }

  public updateRisk(patch: Partial<RiskSettings>) {
    return this.request<{ risk: RiskSettings; snapshot: DashboardSnapshot }>('/api/risk', {
      method: 'PUT',
      body: JSON.stringify(patch),
    });
  }

  public updateMt5Config(payload: {
    brokerName: string;
    server: string;
    login: string;
    password?: string;
    accountMode: AccountMode;
    confirmRealTrading?: boolean;
  }) {
    return this.request<{ snapshot: DashboardSnapshot }>('/api/mt5/config', {
      method: 'PUT',
      body: JSON.stringify(payload),
    });
  }

  public regenerateEaToken() {
    return this.request<{ mt5: DashboardSnapshot['mt5'] }>('/api/mt5/regenerate-token', {
      method: 'POST',
    });
  }

  public getHistory(params: {
    symbol: string;
    filter: string;
    period: string;
    search: string;
    sortBy: string;
    sortDir: 'asc' | 'desc';
  }) {
    const qs = new URLSearchParams(params).toString();
    return this.request<{
      trades: TradeRecord[];
      symbolStats: SymbolPerformanceStats[];
      summary: {
        totalCount: number;
        closedCount: number;
        totalProfit: number;
        totalLoss: number;
        winRate: number;
      };
    }>(`/api/history?${qs}`);
  }

  public async downloadHistoryCsv(symbol = 'ALL'): Promise<void> {
    if (!this.token) throw new Error('Not authenticated');
    const res = await fetch(`/api/history/export?symbol=${encodeURIComponent(symbol)}`, {
      headers: { Authorization: `Bearer ${this.token}` },
    });
    if (!res.ok) throw new Error('Failed to export CSV');
    const blob = await res.blob();
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `ai_scalping_bot_${symbol.toLowerCase()}_history.csv`;
    document.body.appendChild(a);
    a.click();
    a.remove();
    URL.revokeObjectURL(url);
  }
}

export const api = new ApiClient();
