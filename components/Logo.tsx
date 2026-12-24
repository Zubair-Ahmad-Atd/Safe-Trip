export default function Logo({ size = 32, onDark = false }: { size?: number; onDark?: boolean }) {
  return (
    <svg width={size} height={size} viewBox="0 0 64 64" aria-hidden="true">
      <path d="M32 6 53 16v15c0 13-9 22-21 27C20 53 11 44 11 31V16Z" fill="none" stroke="#F5A623" strokeWidth="5" strokeLinejoin="round" />
      <path d="M18 31q14-13 28 0q-14 13-28 0Z" fill="none" stroke={onDark ? "#fff" : "#14213D"} strokeWidth="3.5" strokeLinejoin="round" />
      <circle cx="32" cy="31" r="6.5" fill="#F5A623" />
      <circle cx="32" cy="31" r="2.8" fill={onDark ? "#14213D" : "#fff"} />
    </svg>
  );
}
