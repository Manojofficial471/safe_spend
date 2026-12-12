import { Painter, rng, easeInOut } from './painter';

/* Ports of the app's own CustomPainters, so the site draws the same art. */

export interface OwlPose {
  blink?: number;
  look?: number;
  tilt?: number;
  swing?: number;
}

/** lib/core/kaasu_logo.dart → KaasuMarkPainter */
export function drawOwl(
  c: CanvasRenderingContext2D,
  x: number,
  y: number,
  size: number,
  { blink = 0, look = 0, tilt = 0, swing = 0 }: OwlPose = {},
  fg = '#fff',
  bg = '#000',
  tassel = fg,
) {
  const dot = (cx: number, cy: number, rx: number, ry = rx) => {
    c.beginPath();
    c.ellipse(cx, cy, rx, ry, 0, 0, Math.PI * 2);
    c.fill();
  };
  c.save();
  c.translate(x, y);
  c.scale(size / 100, size / 100);
  c.translate(50, 86);
  c.rotate(tilt);
  c.translate(-50, -86);

  c.fillStyle = fg;
  for (const s of [-1, 1]) {
    dot(50 + s * 7.8, 85.2, 3.9, 1.8);
    dot(50 + s * 24.9, 62.5, 6.8, 14.6);
  }
  c.fillStyle = bg;
  dot(50, 57.1, 28.3);
  c.fillStyle = fg;
  dot(50, 57.1, 26.6);

  for (const ex of [40, 60]) {
    c.fillStyle = bg;
    dot(ex, 52.7, 9.4);
    c.fillStyle = fg;
    dot(ex, 52.7, 7.6);
    c.fillStyle = bg;
    dot(ex + 0.6 + look * 2.4, 53.5, 4.7);
    c.fillStyle = fg;
    dot(ex + 2.2 + look * 2.4, 51.6, 1.5);
    if (blink > 0) {
      c.save();
      c.beginPath();
      c.arc(ex, 52.7, 7.7, 0, Math.PI * 2);
      c.clip();
      c.fillRect(ex - 8, 45, 16, 15.4 * blink);
      c.restore();
    }
  }

  c.fillStyle = bg;
  c.beginPath();
  c.moveTo(47.5, 59.8);
  c.lineTo(52.5, 59.8);
  c.lineTo(50, 64.6);
  c.fill();

  c.font = '900 13.7px Inter, system-ui, sans-serif';
  c.textAlign = 'center';
  c.textBaseline = 'middle';
  c.fillText('₹', 50, 73.8);
  c.strokeStyle = bg;
  c.lineWidth = 0.9;
  c.lineJoin = 'round';
  for (const s of [-1, 1])
    for (const [k, fy] of [[0, 70.3], [1, 75.2]]) {
      const fx = 50 + s * (11.7 + k * 1.4);
      c.beginPath();
      c.moveTo(fx - 1.8, fy);
      c.lineTo(fx, fy + 1.6);
      c.lineTo(fx + 1.8, fy);
      c.stroke();
    }

  c.fillStyle = fg;
  c.beginPath();
  c.moveTo(50, 13.7);
  c.lineTo(78.7, 23.6);
  c.lineTo(50, 33.6);
  c.lineTo(21.3, 23.6);
  c.fill();
  c.fillRect(38.3, 27.3, 23.4, 7.1);
  c.fillStyle = bg;
  c.fillRect(38.3, 34.4, 23.4, 1);
  c.translate(74.2, 25.2);
  c.rotate(swing);
  c.strokeStyle = tassel;
  c.lineWidth = 1.3;
  c.beginPath();
  c.moveTo(0, 0);
  c.lineTo(0, 13);
  c.stroke();
  c.fillStyle = tassel;
  dot(0, 14.2, 2.4);
  c.restore();
}

/** A ₹ coin seen face-on (silver, like the app). */
export function drawCoin(c: CanvasRenderingContext2D, x: number, y: number, r: number, squash = 1) {
  c.save();
  c.translate(x, y);
  c.scale(Math.max(0.12, squash), 1);
  c.fillStyle = '#5E5E5E';
  c.beginPath();
  c.arc(0, r * 0.1, r, 0, 7);
  c.fill();
  const g = c.createRadialGradient(-r * 0.45, -r * 0.55, 0, -r * 0.45, -r * 0.55, r * 1.8);
  g.addColorStop(0, '#fff');
  g.addColorStop(0.55, '#D2D2D2');
  g.addColorStop(1, '#8E8E8E');
  c.fillStyle = g;
  c.beginPath();
  c.arc(0, 0, r, 0, 7);
  c.fill();
  c.strokeStyle = '#7A7A7A';
  c.lineWidth = Math.max(1, r * 0.07);
  c.beginPath();
  c.arc(0, 0, r * 0.78, 0, 7);
  c.stroke();
  c.font = `900 ${r * 1.05}px Inter, system-ui, sans-serif`;
  c.textAlign = 'center';
  c.textBaseline = 'middle';
  c.fillStyle = '#2E2E2E';
  c.fillText('₹', 0, r * 0.06);
  c.restore();
}

/** lib/core/coin_jar.dart → CoinJarPainter. [idle] 0..1 sweeps light across the glass. */
export function drawJar(p: Painter, x: number, y: number, w: number, h: number, level: number, seed = 7, idle = -1) {
  const c = p.ctx;
  c.save();
  c.translate(x, y);
  const lidH = Math.max(10, h * 0.065);
  const top = lidH + h * 0.03;
  const radii = [w * 0.16, w * 0.16, w * 0.2, w * 0.2];
  const body = () => {
    c.beginPath();
    c.roundRect(0, top, w, h - top, radii);
  };
  const pad = Math.max(4, w * 0.04);
  const inner = { l: pad, t: top + pad, w: w - pad * 2, b: h - pad };
  const innerH = inner.b - inner.t;

  body();
  c.fillStyle = 'rgba(255,255,255,.04)';
  c.fill();

  const coinW = inner.w * 0.34;
  const coinH = coinW * 0.36;
  const pileTop = inner.b - coinH - (innerH * 0.9 - coinH) * level;
  if (level > 0.001) {
    c.save();
    body();
    c.clip();
    const step = coinH * 0.5;
    const layers = (inner.b - coinH / 2 - (pileTop + coinH / 2)) / step + 1;
    const full = Math.floor(layers);
    for (let l = 0; l <= full; l++) {
      const a = l < full ? 1 : Math.min(1, Math.max(0, layers - full));
      if (a <= 0) continue;
      const ly = inner.b - coinH / 2 - l * step;
      const rnd = rng(seed * 131 + l);
      const count = l % 2 === 0 ? 3 : 4;
      const span = inner.w - coinW * 0.6;
      c.globalAlpha = a;
      for (let i = 0; i < count; i++) {
        const cx = inner.l + coinW * 0.3 + span * (i / (count - 1)) + (rnd() - 0.5) * coinW * 0.35;
        const cy = ly + (rnd() - 0.5) * coinH * 0.3;
        const shade = Math.round(200 + rnd() * 48);
        const oval = (dy: number, k = 1) => {
          c.beginPath();
          c.ellipse(cx, cy + dy, (coinW / 2) * k, (coinH / 2) * k, 0, 0, 7);
        };
        c.fillStyle = '#5A5A5A';
        oval(coinH * 0.22);
        c.fill();
        const g = c.createLinearGradient(cx - coinW / 2, cy - coinH / 2, cx + coinW / 2, cy + coinH / 2);
        g.addColorStop(0, '#fff');
        g.addColorStop(1, `rgb(${shade},${shade},${shade})`);
        c.fillStyle = g;
        oval(0);
        c.fill();
        c.strokeStyle = 'rgba(110,110,110,.8)';
        c.lineWidth = 1;
        oval(0, 0.76);
        c.stroke();
      }
    }
    c.restore();
  }

  if (idle >= 0 && idle < 0.4) {
    const sx = -w * 0.6 + w * 2.2 * easeInOut(idle / 0.4);
    c.save();
    body();
    c.clip();
    const g = c.createLinearGradient(sx - w * 0.5, 0, sx + w * 0.5, h * 0.6);
    g.addColorStop(0.35, 'rgba(255,255,255,0)');
    g.addColorStop(0.5, 'rgba(255,255,255,.18)');
    g.addColorStop(0.65, 'rgba(255,255,255,0)');
    c.fillStyle = g;
    c.fillRect(0, 0, w, h);
    c.restore();
  }

  p.rr(w * 0.09, top + (h - top) * 0.14, Math.max(3, w * 0.035), (h - top) * 0.45, 4, 'rgba(255,255,255,.18)');
  body();
  c.strokeStyle = 'rgba(255,255,255,.75)';
  c.lineWidth = 2;
  c.stroke();

  c.fillStyle = '#000';
  c.fillRect(w * 0.2, lidH - 1, w * 0.6, top - lidH + 3);
  c.strokeRect(w * 0.2, lidH - 1, w * 0.6, top - lidH + 3);
  p.rr(w * 0.14, 0, w * 0.72, lidH, lidH * 0.4, '#fff');
  p.rr(w * 0.35, lidH * 0.36, w * 0.3, lidH * 0.28, lidH, '#000');
  c.restore();
  return pileTop + y;
}
