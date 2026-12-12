'use client';

import { useEffect, useState } from 'react';
import OwlMark from './OwlMark';
import { director, THEMES } from '@/lib/director';
import { site } from '@/lib/site';

/** Takes its ink from whatever it is floating over. */
export default function Nav() {
  const [theme, setTheme] = useState<string>('graphite');
  // Clear over the 3D stage, solid over the flat sections so text can't run into it.
  const [solid, setSolid] = useState(false);

  useEffect(() => {
    let raf = 0;
    const check = () => {
      raf = 0;
      const els = document.querySelectorAll<HTMLElement>('[data-theme]');
      let found = 'graphite';
      let flat = false;
      els.forEach((el) => {
        const r = el.getBoundingClientRect();
        if (r.top <= 40 && r.bottom > 40) {
          flat = el.dataset.theme !== 'stage';
          found = flat ? el.dataset.theme! : THEMES[Math.round(director.p)];
        }
      });
      setTheme(found);
      setSolid(flat);
    };
    const on = () => (raf ||= requestAnimationFrame(check));
    check();
    window.addEventListener('scroll', on, { passive: true });
    window.addEventListener('resize', on);
    window.addEventListener('scenechange', on);
    return () => {
      window.removeEventListener('scroll', on);
      window.removeEventListener('resize', on);
      window.removeEventListener('scenechange', on);
      cancelAnimationFrame(raf);
    };
  }, []);

  return (
    <header className={`nav on-${theme}${solid ? ' solid' : ''}`}>
      <a className="brand" href="#top" aria-label="KaasuWise, back to top">
        <OwlMark size={44} />
        <span>
          <b>Kaasu</b>Wise
        </span>
      </a>
      <nav aria-label="Main">
        <a href="#safe">How it works</a>
        <a href="#try">Try it</a>
        <a href="#private">Privacy</a>
        <a href={site.github}>GitHub</a>
      </nav>
      <a className="btn small" href="#get">
        Get the app
      </a>
    </header>
  );
}
