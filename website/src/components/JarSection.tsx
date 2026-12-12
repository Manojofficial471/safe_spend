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

  const startAgain = () => {
    const now = performance.now();
    if (now - lastTap.current > 900) api.current?.empty();
    lastTap.current = now;
  };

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

  const pour = () => {
    for (let i = 0; i < 10; i++) setTimeout(() => api.current?.drop((Math.random() - 0.5) * 1.1), i * 70);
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
                <button type="button" className="btn" onClick={() => api.current?.drop((Math.random() - 0.5) * 0.8)}>
                  Drop ₹{EACH}
                </button>
                <button type="button" className="chip" onClick={pour}>
                  Drop ₹1,000
                </button>
              </>
            )}
            <button type="button" className="chip" onClick={() => api.current?.shake()}>
              Shake the jar
            </button>
          </div>
        </div>
      </div>
      <div className="jar-view">{near && <JarScene api={api} onCount={setCount} active={active} />}</div>
    </section>
  );
}
