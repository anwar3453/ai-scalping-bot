import { useState } from 'react';
import { Check, Copy, FlaskConical, LogOut, RefreshCw, Server, Shield, Smartphone } from 'lucide-react';
import { api } from '../api/client.ts';
import type { AccountMode, DashboardSnapshot, UserProfile } from '../types/trading.ts';
import { RealModeConfirmModal } from './RealModeConfirmModal.tsx';

interface SettingsViewProps {
  snapshot: DashboardSnapshot;
  onSnapshotUpdated: (snap: DashboardSnapshot) => void;
  onUserUpdated: (user: UserProfile) => void;
  onLogout: () => void;
  onRefreshSymbols: () => Promise<void>;
  onRunExnessDemoTests: () => Promise<void>;
}

export function SettingsView({
  snapshot,
  onSnapshotUpdated,
  onUserUpdated,
  onLogout,
  onRefreshSymbols,
  onRunExnessDemoTests,
}: SettingsViewProps) {
  const { mt5, user, demoTestReport } = snapshot;

  const [brokerName, setBrokerName] = useState(mt5.brokerName);
  const [server, setServer] = useState(mt5.server);
  const [login, setLogin] = useState(mt5.login);
  const [mt5Password, setMt5Password] = useState('');
  const [accountMode, setAccountMode] = useState<AccountMode>(mt5.accountMode);
  const [confirmRealOpen, setConfirmRealOpen] = useState(false);
  const [mt5Saving, setMt5Saving] = useState(false);
  const [mt5Msg, setMt5Msg] = useState<string | null>(null);
  const [mt5Err, setMt5Err] = useState<string | null>(null);
  const [copiedToken, setCopiedToken] = useState(false);
  const [syncingSymbols, setSyncingSymbols] = useState(false);
  const [testingSymbols, setTestingSymbols] = useState(false);

  const [fullName, setFullName] = useState(user.fullName);
  const [currentPassword, setCurrentPassword] = useState('');
  const [newPassword, setNewPassword] = useState('');
  const [profileSaving, setProfileSaving] = useState(false);
  const [profileMsg, setProfileMsg] = useState<string | null>(null);
  const [profileErr, setProfileErr] = useState<string | null>(null);

  const saveMt5Config = async (confirmRealTrading = false) => {
    setMt5Saving(true);
    setMt5Err(null);
    setMt5Msg(null);
    try {
      const res = await api.updateMt5Config({
        brokerName,
        server,
        login,
        password: mt5Password || undefined,
        accountMode,
        confirmRealTrading,
      });
      setMt5Password('');
      onSnapshotUpdated(res.snapshot);
      setMt5Msg('MetaTrader 5 connection configuration saved securely (AES-256-GCM encrypted).');
    } catch (err) {
      setMt5Err(err instanceof Error ? err.message : 'Failed to update MT5 settings');
    } finally {
      setMt5Saving(false);
    }
  };

  const handleMt5Submit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (accountMode === 'REAL' && mt5.accountMode !== 'REAL') {
      setConfirmRealOpen(true);
      return;
    }
    await saveMt5Config(false);
  };

  const handleRotateToken = async () => {
    const res = await api.regenerateEaToken();
    onSnapshotUpdated({ ...snapshot, mt5: res.mt5 });
  };

  const handleCopyToken = async () => {
    await navigator.clipboard.writeText(mt5.eaToken);
    setCopiedToken(true);
    setTimeout(() => setCopiedToken(false), 2000);
  };

  const handleProfileSave = async (e: React.FormEvent) => {
    e.preventDefault();
    setProfileSaving(true);
    setProfileErr(null);
    setProfileMsg(null);
    try {
      const res = await api.updateProfile({
        fullName,
        currentPassword: currentPassword || undefined,
        newPassword: newPassword || undefined,
      });
      setCurrentPassword('');
      setNewPassword('');
      onUserUpdated(res.user);
      setProfileMsg('Profile updated.');
    } catch (err) {
      setProfileErr(err instanceof Error ? err.message : 'Failed to update profile');
    } finally {
      setProfileSaving(false);
    }
  };

  const backendOrigin = typeof window !== 'undefined' ? window.location.origin : '';

  return (
    <div className="space-y-6">
      <div className="grid grid-cols-1 lg:grid-cols-12 gap-6">
        <form
          onSubmit={handleMt5Submit}
          className="lg:col-span-7 rounded-2xl bg-[#101014] border border-[#22222B] p-5 space-y-4"
        >
          <div className="flex items-center gap-2.5">
            <Server className="w-5 h-5 text-[#D4AF37]" />
            <div>
              <h2 className="font-['Outfit'] text-base font-semibold text-[#F5F2EB]">
                MetaTrader 5 Account & Dynamic Symbol Sync
              </h2>
              <p className="text-xs text-[#8E8E98]">
                Defaults to EXNESS DEMO · Automatically retrieves all broker-supported symbols from MT5
              </p>
            </div>
          </div>

          {mt5Msg && (
            <div className="px-3.5 py-2.5 rounded-xl bg-[#16A34A]/10 border border-[#16A34A]/40 text-xs text-[#86EFAC]">
              {mt5Msg}
            </div>
          )}
          {mt5Err && (
            <div className="px-3.5 py-2.5 rounded-xl bg-[#DC2626]/10 border border-[#DC2626]/40 text-xs text-[#FCA5A5]">
              {mt5Err}
            </div>
          )}

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <div>
              <label className="block text-xs text-[#C8C8D0] mb-1.5">Broker Name</label>
              <input
                type="text"
                required
                value={brokerName}
                onChange={(e) => setBrokerName(e.target.value)}
                className="w-full min-h-[44px] px-3.5 rounded-xl bg-[#16161C] border border-[#282832] text-xs text-[#F5F2EB] focus:outline-none focus:border-[#D4AF37]"
              />
            </div>

            <div>
              <label className="block text-xs text-[#C8C8D0] mb-1.5">MT5 Broker Server</label>
              <select
                value={server}
                onChange={(e) => setServer(e.target.value)}
                className="w-full min-h-[44px] px-3.5 rounded-xl bg-[#16161C] border border-[#282832] text-xs text-[#F5F2EB] focus:outline-none focus:border-[#D4AF37]"
              >
                <option value="Exness-MT5Trial">Exness-MT5Trial (EXNESS DEMO)</option>
                <option value="Exness-MT5Trial6">Exness-MT5Trial6 (EXNESS DEMO)</option>
                <option value="Exness-MT5Real">Exness-MT5Real (EXNESS REAL)</option>
                <option value="Exness-MT5Real12">Exness-MT5Real12 (EXNESS REAL)</option>
                <option value="ICMarketsSC-Demo">ICMarketsSC-Demo</option>
                <option value="ICMarketsSC-MT5">ICMarketsSC-MT5</option>
              </select>
            </div>

            <div>
              <label className="block text-xs text-[#C8C8D0] mb-1.5">MT5 Login ID</label>
              <input
                type="text"
                required
                value={login}
                onChange={(e) => setLogin(e.target.value)}
                className="w-full min-h-[44px] px-3.5 rounded-xl bg-[#16161C] border border-[#282832] font-mono text-xs text-[#F5F2EB] focus:outline-none focus:border-[#D4AF37]"
              />
            </div>

            <div>
              <label className="block text-xs text-[#C8C8D0] mb-1.5">
                MT5 Password {mt5.hasSavedPassword ? '(Encrypted & Saved)' : '(Optional for EA)'}
              </label>
              <input
                type="password"
                value={mt5Password}
                onChange={(e) => setMt5Password(e.target.value)}
                placeholder={mt5.hasSavedPassword ? '•••••••••••• (leave blank to keep)' : 'Enter MT5 password'}
                className="w-full min-h-[44px] px-3.5 rounded-xl bg-[#16161C] border border-[#282832] text-xs text-[#F5F2EB] focus:outline-none focus:border-[#D4AF37]"
              />
            </div>
          </div>

          <div>
            <label className="block text-xs text-[#C8C8D0] mb-1.5">Account Mode</label>
            <div className="grid grid-cols-2 gap-2 p-1 rounded-xl bg-[#16161C] border border-[#262630]">
              <button
                type="button"
                onClick={() => setAccountMode('DEMO')}
                className={`min-h-[40px] rounded-lg text-xs font-semibold ${
                  accountMode === 'DEMO' ? 'bg-[#D4AF37] text-[#09090B]' : 'text-[#A1A1AA]'
                }`}
              >
                DEMO
              </button>
              <button
                type="button"
                onClick={() => setAccountMode('REAL')}
                className={`min-h-[40px] rounded-lg text-xs font-semibold ${
                  accountMode === 'REAL' ? 'bg-[#DC2626] text-white' : 'text-[#A1A1AA]'
                }`}
              >
                REAL
              </button>
            </div>
          </div>

          <div className="flex flex-wrap items-center gap-3">
            <button
              type="submit"
              disabled={mt5Saving}
              className="min-h-[44px] px-6 py-2 rounded-xl bg-[#D4AF37] hover:bg-[#E2BE4A] text-[#09090B] font-semibold text-xs"
            >
              {mt5Saving ? 'Saving...' : 'Save MT5 Configuration'}
            </button>

            <button
              type="button"
              disabled={syncingSymbols}
              onClick={async () => {
                setSyncingSymbols(true);
                try {
                  await onRefreshSymbols();
                } finally {
                  setSyncingSymbols(false);
                }
              }}
              className="min-h-[44px] px-4 py-2 rounded-xl bg-[#17171F] border border-[#2C2C38] text-xs font-semibold text-[#D4AF37] flex items-center gap-1.5"
            >
              <RefreshCw className={`w-3.5 h-3.5 ${syncingSymbols ? 'animate-spin' : ''}`} />
              Sync Broker Symbols ({mt5.totalAvailableSymbols})
            </button>

            <button
              type="button"
              disabled={testingSymbols}
              onClick={async () => {
                setTestingSymbols(true);
                try {
                  await onRunExnessDemoTests();
                } finally {
                  setTestingSymbols(false);
                }
              }}
              className="min-h-[44px] px-4 py-2 rounded-xl bg-[#17171F] border border-[#D4AF37]/40 text-xs font-semibold text-[#F5F2EB] flex items-center gap-1.5"
            >
              <FlaskConical className="w-3.5 h-3.5 text-[#D4AF37]" />
              {testingSymbols ? 'Testing...' : 'Test All Symbols (DEMO)'}
            </button>
          </div>

          <div className="mt-4 pt-4 border-t border-[#1E1E26] space-y-2.5">
            <div className="flex items-center justify-between">
              <span className="text-xs font-semibold text-[#F5F2EB]">
                Windows VPS Expert Advisor (MQL5) Bridge
              </span>
              <span className="font-mono text-[11px] text-[#D4AF37]">
                {mt5.status === 'EA_CONNECTED'
                  ? `Connected · ${mt5.terminalInfo ?? 'MT5 Terminal'}`
                  : 'Awaiting VPS EA Heartbeat'}
              </span>
            </div>
            <p className="text-[11px] text-[#8E8E98] leading-relaxed">
              Attach <code className="text-[#D4AF37]">mt5_ea/AI_Scalping_Bot.mq5</code> in MetaTrader 5 on your Windows VPS. The EA automatically discovers all broker symbols across Forex, Metals, Crypto, Commodities, Indices, and Other categories and posts them to this API:
            </p>
            <div className="p-3 rounded-xl bg-[#0B0B0F] border border-[#22222C] space-y-2 font-mono text-[11px]">
              <div className="text-[#A1A1AA] break-all">
                API URL: <span className="text-[#F5F2EB]">{backendOrigin}/api/mt5/ea</span>
              </div>
              <div className="flex items-center justify-between gap-2">
                <span className="text-[#A1A1AA] truncate">
                  EA Token: <span className="text-[#D4AF37]">{mt5.eaToken}</span>
                </span>
                <div className="flex items-center gap-1.5 shrink-0">
                  <button
                    type="button"
                    onClick={handleCopyToken}
                    className="min-h-[32px] px-2.5 rounded-lg bg-[#1A1A22] border border-[#2C2C38] text-[#F5F2EB] flex items-center gap-1"
                  >
                    {copiedToken ? <Check className="w-3 h-3 text-[#22C55E]" /> : <Copy className="w-3 h-3" />}
                    {copiedToken ? 'Copied' : 'Copy'}
                  </button>
                  <button
                    type="button"
                    onClick={handleRotateToken}
                    aria-label="Regenerate EA token"
                    className="min-h-[32px] px-2.5 rounded-lg bg-[#1A1A22] border border-[#2C2C38] text-[#C8C8D0]"
                  >
                    <RefreshCw className="w-3 h-3" />
                  </button>
                </div>
              </div>
            </div>
          </div>
        </form>

        <div className="lg:col-span-5 space-y-6">
          <form
            onSubmit={handleProfileSave}
            className="rounded-2xl bg-[#101014] border border-[#22222B] p-5 space-y-4"
          >
            <div className="flex items-center gap-2.5">
              <Shield className="w-5 h-5 text-[#D4AF37]" />
              <div>
                <h2 className="font-['Outfit'] text-base font-semibold text-[#F5F2EB]">
                  User Profile & Account Security
                </h2>
                <p className="text-xs text-[#8E8E98]">{user.email}</p>
              </div>
            </div>

            {profileMsg && (
              <div className="px-3 py-2 rounded-xl bg-[#16A34A]/10 border border-[#16A34A]/40 text-xs text-[#86EFAC]">
                {profileMsg}
              </div>
            )}
            {profileErr && (
              <div className="px-3 py-2 rounded-xl bg-[#DC2626]/10 border border-[#DC2626]/40 text-xs text-[#FCA5A5]">
                {profileErr}
              </div>
            )}

            <div>
              <label className="block text-xs text-[#C8C8D0] mb-1.5">Full Name</label>
              <input
                type="text"
                required
                minLength={2}
                value={fullName}
                onChange={(e) => setFullName(e.target.value)}
                className="w-full min-h-[44px] px-3.5 rounded-xl bg-[#16161C] border border-[#282832] text-xs text-[#F5F2EB]"
              />
            </div>

            <div>
              <label className="block text-xs text-[#C8C8D0] mb-1.5">
                Current Password (only to change password)
              </label>
              <input
                type="password"
                value={currentPassword}
                onChange={(e) => setCurrentPassword(e.target.value)}
                className="w-full min-h-[44px] px-3.5 rounded-xl bg-[#16161C] border border-[#282832] text-xs text-[#F5F2EB]"
              />
            </div>

            <div>
              <label className="block text-xs text-[#C8C8D0] mb-1.5">New Password (min 8 chars)</label>
              <input
                type="password"
                value={newPassword}
                onChange={(e) => setNewPassword(e.target.value)}
                className="w-full min-h-[44px] px-3.5 rounded-xl bg-[#16161C] border border-[#282832] text-xs text-[#F5F2EB]"
              />
            </div>

            <div className="flex items-center justify-between gap-3 pt-1">
              <button
                type="submit"
                disabled={profileSaving}
                className="min-h-[44px] px-5 py-2 rounded-xl bg-[#D4AF37] hover:bg-[#E2BE4A] text-[#09090B] text-xs font-semibold"
              >
                {profileSaving ? 'Saving...' : 'Update Profile'}
              </button>

              <button
                type="button"
                onClick={onLogout}
                className="min-h-[44px] px-4 py-2 rounded-xl bg-[#181820] border border-[#2C2C38] text-xs font-semibold text-[#EF4444] hover:bg-[#DC2626]/10 flex items-center gap-1.5"
              >
                <LogOut className="w-4 h-4" />
                Logout
              </button>
            </div>
          </form>

          <div className="rounded-2xl bg-[#101014] border border-[#22222B] p-5 space-y-2.5">
            <div className="flex items-center gap-2.5">
              <Smartphone className="w-5 h-5 text-[#D4AF37]" />
              <h3 className="font-['Outfit'] text-sm font-semibold text-[#F5F2EB]">
                Samsung Galaxy S9 Android App & APK
              </h3>
            </div>
            <p className="text-xs text-[#A1A1AA] leading-relaxed">
              Multi-symbol Flutter/Dart Android project (<code className="text-[#D4AF37]">flutter_app/</code>), MQL5 multi-symbol Expert Advisor (<code className="text-[#D4AF37]">mt5_ea/AI_Scalping_Bot.mq5</code>), SQL schema (<code className="text-[#D4AF37]">database/schema.sql</code>), and GitHub Actions APK pipeline (<code className="text-[#D4AF37]">.github/workflows/build-apk.yml</code>) build <code className="text-[#F5F2EB]">AI_SCALPING_BOT.apk</code>.
            </p>
          </div>
        </div>
      </div>

      {/* Exness DEMO All-Symbol Verification Report */}
      {demoTestReport && (
        <div className="rounded-2xl bg-[#101014] border border-[#22222B] overflow-hidden">
          <div className="px-5 py-3.5 border-b border-[#1E1E26] flex flex-wrap items-center justify-between gap-2">
            <div>
              <h3 className="font-['Outfit'] text-sm font-semibold text-[#F5F2EB]">
                EXNESS DEMO Pre-Live Verification Report
              </h3>
              <p className="text-xs text-[#8E8E98]">
                {demoTestReport.passedCount} / {demoTestReport.totalTested} symbols passed quote, spread & ATR volatility checks
              </p>
            </div>
            <span className="font-mono text-xs text-[#8E8E98]">
              {new Date(demoTestReport.testedAt).toLocaleString()}
            </span>
          </div>
          <div className="overflow-x-auto max-h-[320px] overflow-y-auto">
            <table className="w-full text-left border-collapse min-w-[680px]">
              <thead>
                <tr className="border-b border-[#1E1E26] text-[11px] text-[#8E8E98]">
                  <th className="py-2.5 px-4 font-medium">Symbol</th>
                  <th className="py-2.5 px-3 font-medium">Category</th>
                  <th className="py-2.5 px-3 font-medium text-right">Bid / Ask</th>
                  <th className="py-2.5 px-3 font-medium text-right">Spread</th>
                  <th className="py-2.5 px-3 font-medium text-right">ATR(14)</th>
                  <th className="py-2.5 px-3 font-medium">Status</th>
                  <th className="py-2.5 px-4 font-medium">Details</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#1A1A22] text-xs">
                {demoTestReport.results.map((r) => (
                  <tr key={r.symbol}>
                    <td className="py-2 px-4 font-mono font-bold text-[#F5F2EB]">{r.symbol}</td>
                    <td className="py-2 px-3 text-[#A1A1AA]">{r.category}</td>
                    <td className="py-2 px-3 text-right font-mono tabular-nums text-[#D4AF37]">
                      {r.bid.toFixed(r.digits)} / {r.ask.toFixed(r.digits)}
                    </td>
                    <td className="py-2 px-3 text-right font-mono tabular-nums text-[#F5F2EB]">
                      {r.spreadPoints} pts
                    </td>
                    <td className="py-2 px-3 text-right font-mono tabular-nums text-[#F5F2EB]">
                      {r.atr14.toFixed(Math.min(r.digits + 1, 5))}
                    </td>
                    <td className="py-2 px-3 font-mono font-bold">
                      <span
                        className={
                          r.status === 'PASS'
                            ? 'text-[#22C55E]'
                            : r.status === 'WARN'
                              ? 'text-[#D4AF37]'
                              : 'text-[#EF4444]'
                        }
                      >
                        {r.status}
                      </span>
                    </td>
                    <td className="py-2 px-4 text-[#A1A1AA]">{r.message}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}

      <RealModeConfirmModal
        open={confirmRealOpen}
        onCancel={() => {
          setConfirmRealOpen(false);
          setAccountMode('DEMO');
        }}
        onConfirm={async () => {
          setConfirmRealOpen(false);
          await saveMt5Config(true);
        }}
      />
    </div>
  );
}
