import { ICONS, type IconName } from './icons';
import { clamp } from '@/lib/money';

export const W = 360;
export const H = 783;

// Straight from the app: lib/core/theme.dart
export const C = {
  bg: '#000000',
  surface: '#0E0E0E',
  surface2: '#1A1A1A',
  border: 'rgba(255,255,255,0.13)',
  text: '#FFFFFF',
  muted: '#979797',
  track: 'rgba(255,255,255,0.12)',
};

export interface Hit {
  id: string;
  x: number;
  y: number;
  w: number;
  h: number;
  act: () => void;
}

export interface TextOpts {
  size?: number;
  weight?: number;
  color?: string;
  align?: CanvasTextAlign;
  ls?: number;
  max?: number;
}

const paths = new Map<string, Path2D>();
const iconPath = (n: IconName) => {
  let p = paths.get(n);
  if (!p) paths.set(n, (p = new Path2D(ICONS[n])));
  return p;
};

export const easeOut = (t: number) => 1 - Math.pow(1 - clamp(t), 3);
export const easeInOut = (t: number) => {
  t = clamp(t);
  return t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2;
};
export const easeIn = (t: number) => clamp(t) ** 2;

export function rng(seed: number) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

/** A tiny canvas toolkit that mirrors the app's widgets (GlassCard, IconBadge…). */
export class Painter {
  now = 0;
  hits: Hit[] = [];
  /** Off while drawing a screen that is only there for a transition. */
  live = true;
  private tweens = new Map<string, { from: number; to: number; t0: number }>();

  constructor(
    public ctx: CanvasRenderingContext2D,
    public font: string,
  ) {}

  hit(id: string, x: number, y: number, w: number, h: number, act: () => void) {
    if (this.live) this.hits.push({ id, x, y, w, h, act });
  }

  /** A number that glides to [target], like the app's AnimatedMoney. */
  tween(id: string, target: number, ms = 900) {
    let t = this.tweens.get(id);
    if (!t) this.tweens.set(id, (t = { from: target, to: target, t0: -1e6 }));
    const at = () => t!.from + (t!.to - t!.from) * easeOut((this.now - t!.t0) / ms);
    if (t.to !== target) {
      t.from = at();
      t.to = target;
      t.t0 = this.now;
    }
    return at();
  }

  rr(x: number, y: number, w: number, h: number, r: number, fill?: string | CanvasGradient, stroke?: string, lw = 1) {
    const c = this.ctx;
    c.beginPath();
    c.roundRect(x, y, Math.max(0, w), Math.max(0, h), Math.max(0, Math.min(r, w / 2, h / 2)));
    if (fill) {
      c.fillStyle = fill;
      c.fill();
    }
    if (stroke) {
      c.strokeStyle = stroke;
      c.lineWidth = lw;
      c.stroke();
    }
  }

  circle(x: number, y: number, r: number, fill?: string, stroke?: string, lw = 1) {
    const c = this.ctx;
    c.beginPath();
    c.arc(x, y, Math.max(0, r), 0, Math.PI * 2);
    if (fill) {
      c.fillStyle = fill;
      c.fill();
    }
    if (stroke) {
      c.strokeStyle = stroke;
      c.lineWidth = lw;
      c.stroke();
    }
  }

  private setFont(o: TextOpts) {
    const c = this.ctx;
    c.font = `${o.weight ?? 400} ${o.size ?? 13}px ${this.font}`;
    if ('letterSpacing' in c) c.letterSpacing = `${o.ls ?? 0}px`;
    c.textAlign = o.align ?? 'left';
    c.textBaseline = 'alphabetic';
  }

  measure(s: string, o: TextOpts = {}) {
    this.setFont(o);
    return this.ctx.measureText(s).width;
  }

  /** Draws [s] with its baseline at [y]. Returns its width. */
  text(s: string, x: number, y: number, o: TextOpts = {}) {
    this.setFont(o);
    const c = this.ctx;
    if (o.max && c.measureText(s).width > o.max) {
      while (s.length > 1 && c.measureText(`${s}…`).width > o.max) s = s.slice(0, -1);
      s = `${s.trimEnd()}…`;
    }
    c.fillStyle = o.color ?? C.text;
    c.fillText(s, x, y);
    return c.measureText(s).width;
  }

  /** Word-wrapped text; returns the y below the last line. */
  para(s: string, x: number, y: number, w: number, lh: number, o: TextOpts = {}) {
    this.setFont(o);
    const c = this.ctx;
    let line = '';
    const out: string[] = [];
    for (const word of s.split(' ')) {
      const next = line ? `${line} ${word}` : word;
      if (c.measureText(next).width > w && line) {
        out.push(line);
        line = word;
      } else line = next;
    }
    out.push(line);
    c.fillStyle = o.color ?? C.muted;
    for (const l of out) {
      c.fillText(l, x, y);
      y += lh;
    }
    return y;
  }

  /** [x, y] is the icon's centre. */
  icon(name: IconName, x: number, y: number, size: number, color: string = C.text, alpha = 1) {
    const c = this.ctx;
    c.save();
    c.globalAlpha *= alpha;
    c.translate(x - size / 2, y - size / 2);
    c.scale(size / 24, size / 24);
    c.fillStyle = color;
    c.fill(iconPath(name));
    c.restore();
  }

  card(x: number, y: number, w: number, h: number, r = 24, fill: string = C.surface) {
    this.rr(x + 0.5, y + 0.5, w - 1, h - 1, r, fill, C.border);
  }

  badge(name: IconName, x: number, y: number, size = 44, filled = false) {
    this.rr(x + 0.5, y + 0.5, size - 1, size - 1, size * 0.3, filled ? '#fff' : '#161616', filled ? '#fff' : 'rgba(255,255,255,.14)');
    this.icon(name, x + size / 2, y + size / 2, size * 0.48, filled ? '#000' : '#fff');
  }

  bar(x: number, y: number, w: number, h: number, v: number, color = '#fff', track: string = C.track) {
    this.rr(x, y, w, h, h / 2, track);
    if (v > 0.004) this.rr(x, y, Math.max(h, w * clamp(v)), h, h / 2, color);
  }

  label(s: string, x: number, y: number, o: TextOpts = {}) {
    return this.text(s, x, y, { size: 9.5, weight: 700, color: C.muted, ls: 1.4, ...o });
  }

  button(id: string, label: string, x: number, y: number, w: number, h: number, act: () => void, icon?: IconName, filled = true) {
    const c = this.ctx;
    let fill: string | CanvasGradient = 'transparent';
    if (filled) {
      const g = c.createLinearGradient(x, y, x + w, y + h);
      g.addColorStop(0, '#fff');
      g.addColorStop(1, '#DADADA');
      fill = g;
    }
    this.rr(x, y, w, h, Math.min(18, h * 0.34), fill, filled ? undefined : 'rgba(255,255,255,.2)');
    const fg = filled ? '#000' : '#fff';
    const o: TextOpts = { size: h > 44 ? 15 : 12.5, weight: 700, color: fg };
    const tw = this.measure(label, o);
    const total = tw + (icon ? 26 : 0);
    let tx = x + (w - total) / 2;
    if (icon) {
      this.icon(icon, tx + 9, y + h / 2, 19, fg);
      tx += 26;
    }
    this.text(label, tx, y + h / 2 + 5, o);
    this.hit(id, x, y, w, h, act);
  }

  pill(s: string, x: number, y: number, icon?: IconName, align: 'left' | 'center' = 'left') {
    const o: TextOpts = { size: 11, weight: 600, color: '#D6D6D6' };
    const w = this.measure(s, o) + 22 + (icon ? 17 : 0);
    if (align === 'center') x -= w / 2;
    this.rr(x, y, w, 25, 13, 'rgba(255,255,255,.08)', 'rgba(255,255,255,.25)');
    if (icon) this.icon(icon, x + 17, y + 12.5, 13, '#D6D6D6');
    this.text(s, x + 11 + (icon ? 17 : 0), y + 16.5, o);
    return w;
  }
}
