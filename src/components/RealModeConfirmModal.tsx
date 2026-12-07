import { AlertTriangle, X } from 'lucide-react';

interface RealModeConfirmModalProps {
  open: boolean;
  onCancel: () => void;
  onConfirm: () => void;
}

export function RealModeConfirmModal({ open, onCancel, onConfirm }: RealModeConfirmModalProps) {
  if (!open) return null;

  return (
    <div
      className="fixed inset-0 z-50 bg-black/75 backdrop-blur-sm flex items-center justify-center p-4"
      role="dialog"
      aria-modal="true"
      aria-labelledby="real-mode-title"
    >
      <div className="w-full max-w-md rounded-2xl bg-[#111115] border border-[#D4AF37]/40 p-6">
        <div className="flex items-start justify-between gap-4">
          <div className="flex items-center gap-3">
            <div className="w-10 h-10 rounded-xl bg-[#DC2626]/15 border border-[#DC2626]/40 flex items-center justify-center shrink-0">
              <AlertTriangle className="w-5 h-5 text-[#EF4444]" />
            </div>
            <div>
              <h3 id="real-mode-title" className="font-['Outfit'] text-lg font-semibold text-[#F5F2EB]">
                Confirm REAL Trading Mode
              </h3>
              <p className="text-xs text-[#A1A1AA]">Live MetaTrader 5 Broker Execution</p>
            </div>
          </div>
          <button
            type="button"
            onClick={onCancel}
            aria-label="Close confirmation"
            className="p-2 text-[#A1A1AA] hover:text-[#F5F2EB]"
          >
            <X className="w-4 h-4" />
          </button>
        </div>

        <div className="mt-4 space-y-2.5 text-xs text-[#D4D4D8] leading-relaxed">
          <p>
            Switching from <strong className="text-[#D4AF37]">DEMO</strong> to{' '}
            <strong className="text-[#EF4444]">REAL</strong> disables all simulated fills.
          </p>
          <p>
            Orders in REAL mode execute exclusively through your connected{' '}
            <strong>MetaTrader 5 Expert Advisor</strong> running on Windows VPS using live broker funds.
          </p>
          <p className="text-[#A1A1AA]">
            Auto Trading will remain OFF until you verify your MT5 EA heartbeat and enable it manually.
          </p>
        </div>

        <div className="mt-6 flex items-center justify-end gap-3">
          <button
            type="button"
            onClick={onCancel}
            className="min-h-[44px] px-4 py-2 rounded-xl border border-[#2A2A34] text-xs font-medium text-[#D4D4D8] hover:bg-[#1B1B22]"
          >
            Keep DEMO Mode
          </button>
          <button
            type="button"
            onClick={onConfirm}
            className="min-h-[44px] px-4 py-2 rounded-xl bg-[#DC2626] hover:bg-[#EF4444] text-white text-xs font-semibold"
          >
            Confirm REAL Mode
          </button>
        </div>
      </div>
    </div>
  );
}
