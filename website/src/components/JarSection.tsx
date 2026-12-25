'use client';

import dynamic from 'next/dynamic';
import { useEffect, useRef, useState } from 'react';
import type { JarApi } from '@/three/JarScene';
import { money } from '@/lib/money';

const JarScene = dynamic(() => import('@/three/JarScene'), { ssr: false });

const COINS = 60;
const EACH = 100;

export default function JarSection() {
  const root = useRef<HTMLElement>(null);
  const api = useRef<JarApi | null>(null);
  const [mobile, setMobile] = useState<boolean | null>(null);
  const [near, setNear] = useState(false);
  const [active, setActive] = useState(false);
  const [count, setCount] = useState(0);
  const full = count >= COINS;
  const lastTap = useRef(0);

  // The reset button takes the place of "Drop", so someone tapping fast would
  // empty the jar they just filled. It only listens after a pause.
  useEffect(() => {
    if (full) lastTap.current = performance.now();
  }, [full]);

  const drop = (spread = 0.8) => {
    if (mobile) setCount((n) => Math.min(COINS, n + 1));
    else api.current?.drop((Math.random() - 0.5) * spread);
  };

  const startAgain = () => {
    const now = performance.now();
    if (now - lastTap.current > 900) {
      if (mobile) setCount(0);
      else api.current?.empty();
    }
    lastTap.current = now;
  };

  useEffect(() => {
    const compact = matchMedia('(max-width: 767px) and (prefers-reduced-motion: reduce)');
    const sync = () => setMobile(compact.matches);
    sync();
    compact.addEventListener('change', sync);
    return () => compact.removeEventListener('change', sync);
  }, []);

  useEffect(() => {
    const load = new IntersectionObserver(([e]) => e.isIntersecting && setNear(true), { rootMargin: '60%' });
    const run = new IntersectionObserver(([e]) => setActive(e.isIntersecting), { rootMargin: '5%' });
    load.observe(root.current!);
    run.observe(root.current!);
    return () => {
      load.disconnect();
      run.disconnect();
    };
  }, []);

  // The flat jar also has a few coins in it when you arrive.
  useEffect(() => {
    if (!mobile || !near) return;
    setCount(0);
    let n = 0;
    const id = setInterval(() => {
      if (n++ < 14) setCount((c) => Math.min(COINS, c + 1));
      else clearInterval(id);
    }, 60);
    return () => clearInterval(id);
  }, [mobile, near]);

  const pour = () => {
    for (let i = 0; i < 10; i++) setTimeout(() => drop(1.1), i * 70);
  };

  return (
    <section ref={root} id="jar" className="jar on-cloud" data-theme="cloud">
      <div className="jar-words">
        <h2>Small coins fill big jars</h2>
        <p>Every plan in KaasuWise gets its own jar. This one’s for Goa. Tap it and drop in ₹{EACH}.</p>
        <div className="panel">
          <div className="read">
            <span>Goa trip</span>
            <strong aria-live="polite">{money(count * EACH)}</strong>
            <span>{full ? 'Goa trip is fully funded. Pack a bag.' : `of ${money(COINS * EACH)}`}</span>
          </div>
          <div className="meter" aria-hidden="true">
            <i style={{ transform: `scaleX(${count / COINS})` }} />
          </div>
          <div className="chips">
            {full ? (
              <button type="button" className="btn" onClick={startAgain}>
                Take the trip, start again
              </button>
            ) : (
              <>
                <button type="button" className="btn" onClick={() => drop()}>
                  Drop ₹{EACH}
                </button>
                <button type="button" className="chip" onClick={pour}>
                  Drop ₹1,000
                </button>
              </>
            )}
            {!mobile && (
              <button type="button" className="chip" onClick={() => api.current?.shake()}>
                Shake the jar
              </button>
            )}
          </div>
        </div>
      </div>
      <div className="jar-view">
        {mobile && <FlatJar count={count} onDrop={() => drop()} />}
        {mobile === false && near && <JarScene api={api} onCount={setCount} active={active} />}
      </div>
    </section>
  );
}

const ROW = 5;

/** The jar without 3D, for phones: each coin falls in and settles on the pile. */
function FlatJar({ count, onDrop }: { count: number; onDrop: () => void }) {
  return (
    <button type="button" className="mobile-jar" aria-label={`Drop ₹${EACH} in the jar`} onClick={onDrop}>
      <span className="mobile-jar-glass">
        {Array.from({ length: count }, (_, i) => {
          const row = Math.floor(i / ROW);
          // Fills each row out of order, with a little unevenness, so it looks poured.
          const slot = (i * 2 + row) % ROW;
          const x = slot * 18.4 + (row % 2 ? 6.4 : 0);
          return (
            <i key={i} style={{ left: `${x}%`, bottom: `${row * 6.6 + ((i * 7) % 3) * 0.6}%`, rotate: `${((i * 47) % 50) - 25}deg` }}>
              ₹
            </i>
          );
        })}
      </span>
    </button>
  );
}
