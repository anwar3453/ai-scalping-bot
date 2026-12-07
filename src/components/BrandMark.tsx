export function BrandMark({ size = 36 }: { size?: number }) {
  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 40 40"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      aria-hidden="true"
      className="shrink-0"
    >
      <rect x="1.5" y="1.5" width="37" height="37" rx="9" fill="#121216" stroke="#D4AF37" strokeWidth="1.5" />
      <path d="M12 26V17M12 14V11" stroke="#22C55E" strokeWidth="2.2" strokeLinecap="round" />
      <rect x="9.5" y="15" width="5" height="8" rx="1" fill="#22C55E" />
      <path d="M20 29V21M20 13V9" stroke="#D4AF37" strokeWidth="2.2" strokeLinecap="round" />
      <rect x="17.5" y="13" width="5" height="9" rx="1" fill="#D4AF37" />
      <path d="M28 28V23M28 16V12" stroke="#EF4444" strokeWidth="2.2" strokeLinecap="round" />
      <rect x="25.5" y="16" width="5" height="7" rx="1" fill="#EF4444" />
    </svg>
  );
}
