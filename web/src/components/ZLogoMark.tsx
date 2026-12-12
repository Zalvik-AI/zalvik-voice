export default function ZLogoMark({ size = 32 }: { size?: number }) {
  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 512 512"
      fill="none"
      aria-hidden="true"
      className="shrink-0"
    >
      <rect
        x="24"
        y="24"
        width="464"
        height="464"
        rx="108"
        fill="var(--surface)"
        stroke="var(--border)"
        strokeWidth="12"
      />
      <path
        d="M117,129 L281,129 L322,195 L316,253 L310,228 L300,209 L290,195 L266,174 L176,287 L245,288 L279,342 L379,169 L440,169 L317,382 L271,382 L243,338 L72,338 L198,180 L81,180 Z"
        fill="var(--text)"
      />
      <path
        d="M241,234 L249,241 L254,250 L256,258 L255,271 L212,271 Z"
        fill="#84CC16"
      />
      <path
        d="M253,218 L260,222 L266,229 L272,238 L276,251 L276,273 L267,292 L263,286 L269,270 L269,254 L262,236 L250,223 Z"
        fill="var(--accent)"
      />
      <path
        d="M266,203 L270,205 L278,213 L287,226 L293,240 L296,255 L296,268 L293,283 L287,298 L279,310 L274,303 L281,294 L287,280 L289,269 L289,255 L285,239 L281,229 L272,217 L262,208 Z"
        fill="var(--accent)"
      />
    </svg>
  );
}
