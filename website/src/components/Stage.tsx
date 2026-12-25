'use client';

import dynamic from 'next/dynamic';
import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { DAYS_LEFT, MONTH, QUICK, limits, useDemo, type Screen } from '@/lib/demo';
import { director, SCENE_SCREENS, THEMES } from '@/lib/director';
import { itemFor } from '@/lib/item';
import { money, smooth, workHours } from '@/lib/money';
import { ICONS, type IconName } from '@/phone/icons';
import LivePhone from './LivePhone';
import { useOwl } from '@/three/owl-store';

const StageScene = dynamic(() => import('@/three/StageScene'), { ssr: false });

const COLORS = { graphite: [28, 29, 32], cloud: [242, 244, 241] } as const;

export const Icon = ({ name, size = 20 }: { name: IconName; size?: number }) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
    <path d={ICONS[name]} />
  </svg>
);

/** Shows the touch on the phone's own button too. */
const pulse = (id: string) => {
  if (!matchMedia('(max-width: 767px) and (prefers-reduced-motion: reduce)').matches) import('@/phone/renderer').then(({ phone }) => phone().pulse(id));
};

const hasWebGL = () => {
  try {
    const c = document.createElement('canvas');
    return !!(c.getContext('webgl2') || c.getContext('webgl'));
  } catch {
    return false;
  }
};

export default function Stage() {
  const stage = useRef<HTMLDivElement>(null);
  const back = useRef<HTMLDivElement>(null);
  const [active, setActive] = useState(true);
  const [ready, setReady] = useState(false);
  const [webgl, setWebgl] = useState<boolean | null>(null);
  const [mobile, setMobile] = useState<boolean | null>(null);

  useEffect(() => {
    const compact = matchMedia('(max-width: 767px) and (prefers-reduced-motion: reduce)');
    const syncViewport = () => {
      setMobile(compact.matches);
      setWebgl(compact.matches ? null : hasWebGL());
    };
    syncViewport();
    compact.addEventListener('change', syncViewport);
    // Kept up to date, so switching Reduce Motion off brings the coins back without a reload.
    const calm = matchMedia('(prefers-reduced-motion: reduce)');
    const sync = () => void (director.reduced = calm.matches);
    sync();
    calm.addEventListener('change', sync);
    return () => { calm.removeEventListener('change', sync); compact.removeEventListener('change', syncViewport); };
  }, []);

  // Scroll → director.p, background colour, and how visible each scene's words are.
  useEffect(() => {
    if (mobile !== false) return;
    const root = stage.current!;
    const scenes = [...root.querySelectorAll<HTMLElement>('.scene')];
    director.scenes = scenes;
    let raf = 0;
    let scene = -1;
    const update = () => {
      raf = 0;
      const mid = innerHeight / 2;
      const centres = scenes.map((s) => {
        const r = s.getBoundingClientRect();
        // The tall last scene pins its contents, so it counts from its first screenful.
        return s.dataset.pin ? Math.max(r.top + mid, Math.min(mid, r.bottom - mid)) : (r.top + r.bottom) / 2;
      });
      let p = 0;
      for (let i = 0; i < centres.length - 1; i++) {
        const a = centres[i];
        const b = centres[i + 1];
        if (mid >= b) p = i + 1;
        else if (mid > a) {
          p = i + (mid - a) / (b - a);
          break;
        } else break;
      }
      director.p = p;
      const now = Math.round(p);
      if (now !== scene) {
        // The phone opens whatever this part of the page is talking about.
        if (scene >= 0 && !director.swaps) useDemo.getState().go(SCENE_SCREENS[now]);
        scene = now;
        dispatchEvent(new Event('scenechange'));
      }
      const i = Math.min(Math.floor(p), THEMES.length - 2);
      const t = smooth(0.4, 0.6, p - i);
      const A = COLORS[THEMES[i]];
      const B = COLORS[THEMES[i + 1]];
      back.current!.style.backgroundColor = `rgb(${A.map((v, k) => Math.round(v + (B[k] - v) * t)).join(',')})`;
      scenes.forEach((s, k) => s.style.setProperty('--seen', String(1 - smooth(0.26, 0.46, Math.abs(p - k)))));
      scenes.forEach((s, k) => s.toggleAttribute('data-off', Math.abs(p - k) > 0.46));
    };
    const on = () => (raf ||= requestAnimationFrame(update));
    update();
    addEventListener('scroll', on, { passive: true });
    addEventListener('resize', on);
    const io = new IntersectionObserver(([e]) => setActive(e.isIntersecting), { rootMargin: '10%' });
    io.observe(root);
    return () => {
      removeEventListener('scroll', on);
      removeEventListener('resize', on);
      cancelAnimationFrame(raf);
      io.disconnect();
    };
  }, [mobile]);

  // Let the owl introduce itself once.
  const onReady = useCallback(() => {
    setReady(true);
    setTimeout(() => useOwl.getState().pokes === 0 && useOwl.getState().say('Go on, poke me.'), 2600);
  }, []);

  return (
    <div ref={stage} id="top" className="stage" data-theme="stage">
      <div ref={back} className={`stage-back${ready ? ' ready' : ''}`} role="img" aria-label="A 3D phone running the KaasuWise app, with the KaasuWise owl sitting on top.">
        <div className="sun" aria-hidden="true" />
        {webgl && <StageScene source={stage} active={active} onReady={onReady} />}
        {webgl === false && <FlatPhone />}
        {!mobile && <OwlBubble />}
      </div>
      <div className="stage-front">
        <Hero />
        <Safe />
        <Hours />
        <Scan />
        <TryIt />
      </div>
    </div>
  );
}

/** Same app, no 3D, for browsers without WebGL. */
function FlatPhone() {
  const box = useRef<HTMLDivElement>(null);
  useEffect(() => {
    let raf = 0;
    let dead = false;
    import('@/phone/renderer').then(({ phone }) => {
      if (dead) return;
      const ui = phone();
      ui.canvas.onclick = (e) => {
        const r = ui.canvas.getBoundingClientRect();
        ui.tap(((e.clientX - r.left) / r.width) * 360, ((e.clientY - r.top) / r.height) * 783);
      };
      box.current?.append(ui.canvas);
      const loop = () => {
        ui.draw(performance.now());
        raf = requestAnimationFrame(loop);
      };
      loop();
    });
    return () => {
      dead = true;
      cancelAnimationFrame(raf);
    };
  }, []);
  return <div ref={box} className="flat-phone" />;
}

function OwlBubble() {
  const line = useOwl((s) => s.line);
  return (
    <div className="owl-bubble-anchor" ref={(el) => useOwl.setState({ el })}>
      <div className={`owl-bubble${line ? ' on' : ''}`} role="status">
        {line}
      </div>
    </div>
  );
}

/* ───────────────────────── Scenes ───────────────────────── */

function Hero() {
  return (
    <section className="scene hero on-graphite">
      <h1>
        <span>
          Know <br />
          what’s <br />
          safe
        </span>{' '}
        <span>
          to <br />
          spend <br />
          today.
        </span>
      </h1>
      <LivePhone screen="home" crop />
      <div className="hero-foot">
        <div>
          <p>KaasuWise turns the rest of your month into one number for today. Spend something and watch it move.</p>
          <a className="btn" href="#try">
            Try the app right here
          </a>
        </div>
        <p className="hint">
          The phone is live. Tap it, spin it, <br />
          or bother the owl.
        </p>
      </div>
    </section>
  );
}

function Safe() {
  const spent = useDemo((s) => s.spentToday);
  const l = limits(spent);
  const over = l.left < 0;
  const spend = (i: number) => {
    const q = QUICK[i];
    const s = useDemo.getState();
    if (s.screen !== 'home') s.go('home');
    pulse(`quick:${i}`);
    s.spend(q.amount, q.note, q.icon);
  };
  return (
    <section id="safe" className="scene left on-cloud">
      <div className="words">
        <h2>One number, every morning</h2>
        <p>
          Your budget, minus what’s gone, split over the {DAYS_LEFT} days left. Spend less today and tomorrow’s number
          grows by itself.
        </p>
        <div className="panel">
          <div className="read">
            <span>{over ? 'Over today by' : 'Safe today'}</span>
            <strong aria-live="polite">{money(Math.abs(l.left))}</strong>
            <span>Tomorrow {money(l.tomorrow)}</span>
          </div>
          <div className="chips">
            {QUICK.map((q, i) => (
              <button key={q.note} type="button" className="chip" onClick={() => spend(i)}>
                <Icon name={q.icon} /> {q.note} {money(q.amount)}
              </button>
            ))}
            <button type="button" className="chip plain" onClick={() => useDemo.getState().resetDay()}>
              Start the day over
            </button>
          </div>
        </div>
      </div>
    </section>
  );
}

/** Prices feel even on a slider when each step multiplies instead of adds. */
const LO = 20;
const HI = 80000;
const toPrice = (t: number) => {
  const v = LO * Math.pow(HI / LO, t / 1000);
  const step = v < 500 ? 10 : v < 5000 ? 100 : v < 20000 ? 500 : 1000;
  return Math.round(v / step) * step - (v >= 1000 ? 1 : 0);
};
const toSlider = (v: number) => (Math.log(v / LO) / Math.log(HI / LO)) * 1000;

function hoursWords(h: number) {
  if (h < 1) return [String(Math.max(1, Math.round(h * 60))), 'minutes of your work'];
  if (h < 10) return [h.toFixed(1), 'hours of your work'];
  if (h < 40) return [String(Math.round(h)), 'hours of your work'];
  return [(h / 40).toFixed(1), 'weeks of your work'];
}

function Hours() {
  const price = useDemo((s) => s.price);
  const income = useDemo((s) => s.income);
  const [n, unit] = hoursWords(workHours(price, income));
  const start = useMemo(() => toSlider(2500), []);
  const [pos, setPos] = useState(start);
  const show = () => useDemo.getState().screen !== 'spend' && useDemo.getState().go('spend');
  return (
    <section id="hours" className="scene right on-cloud">
      <div className="words">
        <h2>See the price in hours</h2>
        <p>
          KaasuWise knows what an hour of your work earns, so every price comes with the time it takes to pay for it.
          You see both before you save.
        </p>
        <div className="panel">
          <div className="read">
            <span>
              {itemFor(price).name}, {money(price)}
            </span>
            <strong aria-live="polite">{n}</strong>
            <span>{unit}</span>
          </div>
          <label className="slide">
            <span>Price</span>
            <input
              type="range"
              min={0}
              max={1000}
              step={1}
              value={pos}
              style={{ '--v': pos / 1000 } as React.CSSProperties}
              aria-valuetext={money(price)}
              onChange={(e) => {
                const t = +e.target.value;
                setPos(t);
                show();
                useDemo.getState().setPrice(toPrice(t));
              }}
            />
            <output>{money(price)}</output>
          </label>
          <label className="slide">
            <span>You earn</span>
            <input
              type="range"
              min={12000}
              max={200000}
              step={1000}
              value={income}
              style={{ '--v': (income - 12000) / 188000 } as React.CSSProperties}
              aria-valuetext={`${money(income)} a month`}
              onChange={(e) => {
                show();
                useDemo.getState().setIncome(+e.target.value);
              }}
            />
            <output>{money(income)}</output>
          </label>
        </div>
      </div>
    </section>
  );
}

function Scan() {
  return (
    <section id="scan" className="scene left on-graphite">
      <div className="words">
        <h2>Scan, pay, logged</h2>
        <p>
          Point it at any UPI QR. KaasuWise fills in the shop, hands you to your UPI app, and writes the spend down when
          you’re back.
        </p>
        <button type="button" className="btn" onClick={() => useDemo.getState().runScan()}>
          Pay for a tea
        </button>
        <LivePhone screen="scan" />
      </div>
    </section>
  );
}

const MODULES: { screen: Screen; icon: IconName; name: string; text: string }[] = [
  { screen: 'home', icon: 'space_dashboard', name: 'Home', text: 'Coins left, safe today, and one tap for the things you always buy.' },
  { screen: 'spend', icon: 'north_east', name: 'Add a spend', text: 'Type the amount, tap a category. Two taps and it’s saved.' },
  { screen: 'stats', icon: 'insights', name: 'Stats', text: 'Where it went, day by day, and how it compares with last month.' },
  { screen: 'jars', icon: 'savings', name: 'Savings jars', text: 'A jar for every plan. Tap one to drop in ₹500.' },
  { screen: 'cards', icon: 'credit_card', name: 'Credit cards', text: 'What you owe, when it’s due, and how much limit is left.' },
  { screen: 'bills', icon: 'receipt_long', name: 'Bills & EMIs', text: 'A nudge before rent, recharges and loans are due.' },
  { screen: 'split', icon: 'call_split', name: 'Split a bill', text: 'Friends scan your phone to take their share. No internet needed.' },
  { screen: 'wait', icon: 'hourglass_empty', name: 'Wait list', text: 'Impulse buys wait here for 48 hours. Still want it? Then buy it.' },
];

function TryIt() {
  const screen = useDemo((s) => s.screen);
  return (
    <section id="try" className="scene right tall on-graphite" data-pin="1">
      <div className="words pin">
        <h2>Go on, use it</h2>
        <p className="try-hint">Drag to spin the phone. Shake it hard to log a spend, same as the real one.</p>
        <p className="mobile-try-hint">Pick a screen, or tap around on the phone itself.</p>
        <ul className="modules">
          {MODULES.map((m) => (
            <li key={m.screen}>
              <button
                type="button"
                aria-pressed={screen === m.screen}
                onClick={() => useDemo.getState().go(m.screen, { flip: true })}
              >
                <Icon name={m.icon} size={24} />
                <span>{m.name}</span>
                <small>
                  <span>{m.text}</span>
                </small>
              </button>
            </li>
          ))}
        </ul>
        <p className="mobile-module-description" aria-live="polite">{MODULES.find((m) => m.screen === screen)?.text}</p>
        <LivePhone screen="home" replaces="scan" />
      </div>
    </section>
  );
}
