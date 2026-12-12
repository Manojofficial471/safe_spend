'use client';

import { useEffect, useRef } from 'react';

/** The KaasuWise mark. With [watch], its eyes follow the cursor. */
export default function OwlMark({ size = 40, watch = false, className }: { size?: number | string; watch?: boolean; className?: string }) {
  const svg = useRef<SVGSVGElement>(null);
  const eyes = useRef<SVGGElement>(null);

  useEffect(() => {
    if (!watch) return;
    let raf = 0;
    const move = (e: PointerEvent) => {
      cancelAnimationFrame(raf);
      raf = requestAnimationFrame(() => {
        const r = svg.current?.getBoundingClientRect();
        if (!r || !eyes.current) return;
        const dx = e.clientX - (r.left + r.width / 2);
        const dy = e.clientY - (r.top + r.height * 0.53);
        const d = Math.hypot(dx, dy) || 1;
        const k = Math.min(2.6, d / 60);
        eyes.current.style.transform = `translate(${(dx / d) * k}px, ${(dy / d) * k}px)`;
      });
    };
    window.addEventListener('pointermove', move, { passive: true });
    return () => {
      window.removeEventListener('pointermove', move);
      cancelAnimationFrame(raf);
    };
  }, [watch]);

  return (
    <svg ref={svg} className={className} width={size} height={size} viewBox="0 0 100 100" aria-hidden="true">
      <g fill="var(--owl, currentColor)">
        {[-1, 1].map((s) => (
          <g key={s}>
            <ellipse cx={50 + s * 7.8} cy={85.2} rx={3.9} ry={1.8} />
            <ellipse cx={50 + s * 24.9} cy={62.5} rx={6.8} ry={14.6} />
          </g>
        ))}
      </g>
      <circle cx="50" cy="57.1" r="28.3" fill="var(--owl-gap)" />
      <circle cx="50" cy="57.1" r="26.6" fill="var(--owl, currentColor)" />
      {[40, 60].map((x) => (
        <g key={x}>
          <circle cx={x} cy="52.7" r="9.4" fill="var(--owl-ink)" />
          <circle cx={x} cy="52.7" r="7.6" fill="var(--owl, currentColor)" />
        </g>
      ))}
      <g ref={eyes} className="owl-eyes">
        {[40, 60].map((x) => (
          <g key={x}>
            <circle cx={x} cy="53" r="4.7" fill="var(--owl-ink)" />
            <circle cx={x + 1.6} cy="51.1" r="1.5" fill="var(--owl, currentColor)" />
          </g>
        ))}
      </g>
      <path d="M47.5 59.8h5L50 64.6z" fill="var(--owl-ink)" />
      <text x="50" y="78" textAnchor="middle" fontSize="13.7" fontWeight="900" fill="var(--owl-ink)" fontFamily="var(--font-inter)">₹</text>
      <path d="M36.5 70.3l1.8 1.6 1.8-1.6M35.1 75.2l1.8 1.6 1.8-1.6M59.9 70.3l1.8 1.6 1.8-1.6M61.3 75.2l1.8 1.6 1.8-1.6" fill="none" stroke="var(--owl-ink)" strokeWidth=".9" strokeLinejoin="round" />
      <path d="M50 13.7l28.7 9.9L50 33.6 21.3 23.6zM38.3 27.3h23.4v7.1H38.3z" fill="var(--owl, currentColor)" />
      <path d="M38.3 34.4h23.4v1H38.3z" fill="var(--owl-ink)" />
      <g className="owl-tassel">
        <path d="M74.2 25.2v13" stroke="var(--owl-tassel)" strokeWidth="1.5" />
        <circle cx="74.2" cy="39.4" r="2.6" fill="var(--owl-tassel)" />
      </g>
    </svg>
  );
}
