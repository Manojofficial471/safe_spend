import { BURST_MS, useDemo } from '@/lib/demo';
import { C, H, Painter, W, easeOut, type Hit } from './painter';
import { SCREENS, drawBurst, drawHomeIndicator, drawNav, drawStatusBar, isTab } from './screens';

const SUN = '255,201,40';
const PUSH_MS = 420;

/**
 * Runs the app's interface on a 2D canvas. The 3D phone uses it as a texture
 * and turns clicks on the glass into taps here.
 */
export class PhoneRenderer {
  readonly canvas: HTMLCanvasElement;
  private p: Painter;
  private ripples: { x: number; y: number; at: number }[] = [];
  private lastDraw = 0;
  /** Goes up with every redraw, so each view of the phone knows when to copy it. */
  frame = 0;

  constructor(
    readonly scale: number,
    font: string,
  ) {
    this.canvas = document.createElement('canvas');
    this.canvas.width = Math.round(W * scale);
    this.canvas.height = Math.round(H * scale);
    this.p = new Painter(this.canvas.getContext('2d', { alpha: false })!, font);
  }

  set font(f: string) {
    this.p.font = f;
    this.lastDraw = 0;
  }

  private find(x: number, y: number): Hit | undefined {
    return this.p.hits.findLast((h) => x >= h.x && x <= h.x + h.w && y >= h.y && y <= h.y + h.h);
  }

  hovering = (x: number, y: number) => !!this.find(x, y);

  tap(x: number, y: number) {
    this.ripples.push({ x, y, at: performance.now() });
    if (useDemo.getState().burst) return useDemo.getState().endBurst();
    this.find(x, y)?.act();
  }

  /** Shows a touch on a control without pressing it (for buttons on the page). */
  pulse(id: string) {
    const h = this.p.hits.find((k) => k.id === id);
    if (h) this.ripples.push({ x: h.x + h.w / 2, y: h.y + h.h / 2, at: performance.now() });
  }

  /** Redraws if needed; true when the canvas changed. */
  draw(now: number, still = false): boolean {
    const s = useDemo.getState();
    if (s.burst && now - s.burst.at > BURST_MS) s.endBurst();
    const busy = now - s.changedAt < PUSH_MS + 600 || !!s.burst || this.ripples.length > 0;
    const gap = busy ? 0 : still ? 400 : 32;
    if (now - this.lastDraw < gap) return false;
    this.lastDraw = now;
    this.frame++;

    const { p } = this;
    const c = p.ctx;
    c.setTransform(this.scale, 0, 0, this.scale, 0, 0);
    p.now = now;
    p.hits = [];

    const t = easeOut((now - s.changedAt) / PUSH_MS);
    const moving = t < 1 && s.from !== s.screen;
    const sheet = s.screen === 'spend';
    const sheetOut = s.from === 'spend' && moving;

    const page = (screen: typeof s.screen, live: boolean, dx = 0) => {
      c.save();
      c.translate(dx, 0);
      p.live = live;
      c.fillStyle = C.bg;
      c.fillRect(0, 0, W, H);
      SCREENS[screen](p, s);
      p.live = true;
      c.restore();
    };

    if (sheet || sheetOut) {
      // Bottom sheet over Home.
      page(sheet ? 'home' : s.screen, !sheet);
      p.live = !sheet;
      drawNav(p, s);
      const k = sheet ? t : 1 - t;
      c.save();
      c.globalAlpha = Math.min(1, k * 2);
      c.translate(0, (1 - k) * 120);
      p.live = sheet;
      SCREENS.spend(p, s);
      p.live = true;
      c.restore();
    } else if (moving && (!isTab(s.screen) || !isTab(s.from))) {
      const back = isTab(s.screen);
      if (back) {
        page(s.screen, true, -W * 0.3 * (1 - t));
        page(s.from, false, W * t);
      } else {
        page(s.from, false, -W * 0.3 * t);
        page(s.screen, true, W * (1 - t));
      }
    } else {
      page(s.screen, true);
    }

    if (isTab(s.screen) && !sheetOut) drawNav(p, s);
    drawBurst(p, s);
    drawStatusBar(p);
    drawHomeIndicator(p);

    // Every touch leaves a drop of sunshine.
    this.ripples = this.ripples.filter((r) => now - r.at < 620);
    for (const r of this.ripples) {
      const k = (now - r.at) / 620;
      p.circle(r.x, r.y, 10 + 44 * easeOut(k), `rgba(${SUN},${0.5 * (1 - k)})`);
      p.circle(r.x, r.y, 13 * (1 - k * 0.4), `rgba(${SUN},${0.95 * (1 - k)})`);
    }
    return true;
  }
}

let shared: PhoneRenderer | null = null;

/** The one phone on the page. */
export function phone(): PhoneRenderer {
  if (!shared) {
    const inter = getComputedStyle(document.documentElement).getPropertyValue('--font-inter').trim();
    const family = inter || 'Inter, system-ui, sans-serif';
    const small = window.matchMedia('(max-width: 760px)').matches;
    shared = new PhoneRenderer(small ? 2 : 2.5, family);
    // Redraw once the real weights arrive.
    Promise.all(
      [400, 500, 600, 700, 800, 900].map((w) => document.fonts.load(`${w} 20px ${family}`, 'Aa₹0•')),
    ).then(() => shared && (shared.font = family));
  }
  return shared;
}
