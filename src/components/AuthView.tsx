import { useState } from 'react';
import { Eye, EyeOff, KeyRound, Lock, Mail, ShieldCheck, User } from 'lucide-react';
import { api } from '../api/client.ts';
import type { DashboardSnapshot, UserProfile } from '../types/trading.ts';
import { BrandMark } from './BrandMark.tsx';

interface AuthViewProps {
  onAuthenticated: (token: string, user: UserProfile, snapshot: DashboardSnapshot) => void;
}

type AuthMode = 'LOGIN' | 'REGISTER' | 'FORGOT';

export function AuthView({ onAuthenticated }: AuthViewProps) {
  const [mode, setMode] = useState<AuthMode>('LOGIN');
  const [fullName, setFullName] = useState('');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [recoveryCode, setRecoveryCode] = useState('');
  const [newPassword, setNewPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setNotice(null);
    setLoading(true);
    try {
      if (mode === 'LOGIN') {
        const res = await api.login({ email, password });
        api.setToken(res.token);
        onAuthenticated(res.token, res.user, res.snapshot);
      } else if (mode === 'REGISTER') {
        const res = await api.register({ fullName, email, password, recoveryCode });
        api.setToken(res.token);
        onAuthenticated(res.token, res.user, res.snapshot);
      } else {
        const res = await api.forgotPassword({ email, recoveryCode, newPassword });
        setNotice(res.message);
        setMode('LOGIN');
        setPassword('');
        setNewPassword('');
      }
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Authentication failed');
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="min-h-screen bg-[#09090B] text-[#F5F2EB] flex items-center justify-center px-4 py-8">
      <div className="w-full max-w-5xl grid grid-cols-1 lg:grid-cols-12 border border-[#24242D] rounded-2xl bg-[#101014] overflow-hidden">
        {/* Left editorial trading overview */}
        <div className="lg:col-span-6 p-8 lg:p-10 flex flex-col justify-between border-b lg:border-b-0 lg:border-r border-[#24242D] bg-[#0D0D11]">
          <div>
            <div className="flex items-center gap-3">
              <BrandMark size={42} />
              <div>
                <h1 className="font-['Outfit'] text-2xl font-bold tracking-tight text-[#F5F2EB]">
                  AI SCALPING BOT
                </h1>
                <p className="text-xs text-[#D4AF37] font-medium tracking-wide">
                  Dafee Bana – Dafee Cufa
                </p>
              </div>
            </div>

            <h2 className="font-['Outfit'] text-3xl font-semibold text-[#F5F2EB] mt-8 leading-tight [text-wrap:balance]">
              XAUUSD AI Hedging Scalping Terminal & MT5 Bridge
            </h2>
            <p className="text-sm text-[#A1A1AA] mt-3 leading-relaxed">
              Multi-timeframe M1 scalping confirmed by M5 and M15 market structure, ATR-calibrated dynamic Stop Loss and Take Profit, simultaneous hedging, and secure Windows VPS MetaTrader 5 Expert Advisor execution.
            </p>
          </div>

          <div className="mt-8 pt-6 border-t border-[#1F1F27] grid grid-cols-2 gap-6">
            <div>
              <p className="text-xs text-[#8E8E98]">Default Broker Profile</p>
              <p className="font-mono text-sm font-semibold text-[#D4AF37] mt-1 tabular-nums">
                EXNESS DEMO
              </p>
            </div>
            <div>
              <p className="text-xs text-[#8E8E98]">Risk Discipline</p>
              <p className="font-mono text-sm font-semibold text-[#F5F2EB] mt-1 tabular-nums">
                0.01 Lot · Max 10 Pos
              </p>
            </div>
            <div>
              <p className="text-xs text-[#8E8E98]">Supported Timeframes</p>
              <p className="font-mono text-xs text-[#C8C8D0] mt-1">
                M1 · M5 · M15 · M30 · H1 · H4 · D1 · W1 · MN1
              </p>
            </div>
            <div>
              <p className="text-xs text-[#8E8E98]">Mobile Target</p>
              <p className="font-mono text-xs text-[#C8C8D0] mt-1">
                Android (Galaxy S9) · Flutter
              </p>
            </div>
          </div>
        </div>

        {/* Right authentication form */}
        <div className="lg:col-span-6 p-8 lg:p-10 flex flex-col justify-center">
          <div className="flex items-center gap-1 p-1 bg-[#16161C] border border-[#24242D] rounded-xl mb-6">
            {(['LOGIN', 'REGISTER', 'FORGOT'] as AuthMode[]).map((tab) => (
              <button
                key={tab}
                type="button"
                onClick={() => {
                  setMode(tab);
                  setError(null);
                  setNotice(null);
                }}
                className={`flex-1 min-h-[40px] px-3 py-2 text-xs font-semibold rounded-lg transition-colors whitespace-nowrap shrink-0 ${
                  mode === tab
                    ? 'bg-[#D4AF37] text-[#09090B]'
                    : 'text-[#A1A1AA] hover:text-[#F5F2EB]'
                }`}
              >
                {tab === 'LOGIN' ? 'Sign In' : tab === 'REGISTER' ? 'Create Account' : 'Reset Password'}
              </button>
            ))}
          </div>

          {error && (
            <div className="mb-4 px-4 py-3 rounded-xl bg-[#DC2626]/10 border border-[#DC2626]/40 text-xs text-[#FCA5A5]">
              {error}
            </div>
          )}
          {notice && (
            <div className="mb-4 px-4 py-3 rounded-xl bg-[#16A34A]/10 border border-[#16A34A]/40 text-xs text-[#86EFAC]">
              {notice}
            </div>
          )}

          <form onSubmit={handleSubmit} className="space-y-4">
            {mode === 'REGISTER' && (
              <div>
                <label className="block text-xs font-medium text-[#C8C8D0] mb-1.5">
                  Full Name
                </label>
                <div className="relative">
                  <User className="w-4 h-4 text-[#71717A] absolute left-3.5 top-1/2 -translate-y-1/2" />
                  <input
                    type="text"
                    required
                    minLength={2}
                    value={fullName}
                    onChange={(e) => setFullName(e.target.value)}
                    placeholder="Trader Name"
                    className="w-full min-h-[44px] pl-10 pr-4 bg-[#16161C] border border-[#282832] rounded-xl text-sm text-[#F5F2EB] placeholder:text-[#52525B] focus:outline-none focus:border-[#D4AF37]"
                  />
                </div>
              </div>
            )}

            <div>
              <label className="block text-xs font-medium text-[#C8C8D0] mb-1.5">
                Email Address
              </label>
              <div className="relative">
                <Mail className="w-4 h-4 text-[#71717A] absolute left-3.5 top-1/2 -translate-y-1/2" />
                <input
                  type="email"
                  required
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                  placeholder="trader@example.com"
                  className="w-full min-h-[44px] pl-10 pr-4 bg-[#16161C] border border-[#282832] rounded-xl text-sm text-[#F5F2EB] placeholder:text-[#52525B] focus:outline-none focus:border-[#D4AF37]"
                />
              </div>
            </div>

            {mode !== 'FORGOT' && (
              <div>
                <label className="block text-xs font-medium text-[#C8C8D0] mb-1.5">
                  Password
                </label>
                <div className="relative">
                  <Lock className="w-4 h-4 text-[#71717A] absolute left-3.5 top-1/2 -translate-y-1/2" />
                  <input
                    type={showPassword ? 'text' : 'password'}
                    required
                    minLength={8}
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                    placeholder="Minimum 8 characters"
                    className="w-full min-h-[44px] pl-10 pr-11 bg-[#16161C] border border-[#282832] rounded-xl text-sm text-[#F5F2EB] placeholder:text-[#52525B] focus:outline-none focus:border-[#D4AF37]"
                  />
                  <button
                    type="button"
                    onClick={() => setShowPassword((v) => !v)}
                    aria-label={showPassword ? 'Hide password' : 'Show password'}
                    className="absolute right-2 top-1/2 -translate-y-1/2 p-2 text-[#71717A] hover:text-[#F5F2EB]"
                  >
                    {showPassword ? <EyeOff className="w-4 h-4" /> : <Eye className="w-4 h-4" />}
                  </button>
                </div>
              </div>
            )}

            {(mode === 'REGISTER' || mode === 'FORGOT') && (
              <div>
                <label className="block text-xs font-medium text-[#C8C8D0] mb-1.5">
                  {mode === 'REGISTER'
                    ? 'Security Recovery PIN / Phrase (used for Forgot Password)'
                    : 'Security Recovery PIN / Phrase'}
                </label>
                <div className="relative">
                  <KeyRound className="w-4 h-4 text-[#71717A] absolute left-3.5 top-1/2 -translate-y-1/2" />
                  <input
                    type="text"
                    required
                    minLength={4}
                    value={recoveryCode}
                    onChange={(e) => setRecoveryCode(e.target.value)}
                    placeholder="At least 4 characters (e.g. 4920 or secret phrase)"
                    className="w-full min-h-[44px] pl-10 pr-4 bg-[#16161C] border border-[#282832] rounded-xl text-sm text-[#F5F2EB] placeholder:text-[#52525B] focus:outline-none focus:border-[#D4AF37]"
                  />
                </div>
              </div>
            )}

            {mode === 'FORGOT' && (
              <div>
                <label className="block text-xs font-medium text-[#C8C8D0] mb-1.5">
                  New Password
                </label>
                <div className="relative">
                  <Lock className="w-4 h-4 text-[#71717A] absolute left-3.5 top-1/2 -translate-y-1/2" />
                  <input
                    type={showPassword ? 'text' : 'password'}
                    required
                    minLength={8}
                    value={newPassword}
                    onChange={(e) => setNewPassword(e.target.value)}
                    placeholder="Minimum 8 characters"
                    className="w-full min-h-[44px] pl-10 pr-4 bg-[#16161C] border border-[#282832] rounded-xl text-sm text-[#F5F2EB] placeholder:text-[#52525B] focus:outline-none focus:border-[#D4AF37]"
                  />
                </div>
              </div>
            )}

            <button
              type="submit"
              disabled={loading}
              className="w-full min-h-[48px] mt-2 px-6 py-3 rounded-xl bg-[#D4AF37] hover:bg-[#E2BE4A] active:scale-[0.99] text-[#09090B] font-semibold text-sm transition-all disabled:opacity-50"
            >
              {loading
                ? 'Verifying...'
                : mode === 'LOGIN'
                  ? 'Sign In to Terminal'
                  : mode === 'REGISTER'
                    ? 'Create Trading Account (EXNESS DEMO)'
                    : 'Verify & Reset Password'}
            </button>
          </form>

          <div className="mt-6 pt-5 border-t border-[#1F1F27] flex items-center gap-2 text-xs text-[#71717A]">
            <ShieldCheck className="w-4 h-4 text-[#D4AF37] shrink-0" />
            <span>
              Passwords hashed with scrypt. MT5 credentials encrypted with AES-256-GCM on server.
            </span>
          </div>
        </div>
      </div>
    </div>
  );
}
