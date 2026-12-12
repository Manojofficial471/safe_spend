import * as THREE from 'three';
import { THEMES, director } from '@/lib/director';
import { smooth } from '@/lib/money';
import { BODY } from './body';
import { flight, grab } from './flight';

/**
 * Hand pull: the words of the scene being left stay where they are, the arm brushes them aside as it
 * reaches in, and the phone knocks them flying as it is pulled through.
 * A copy of the words is what gets hit, so the real ones never change.
 */

/** Until here the words only give way; after it they are knocked off for good. */
const PULLING = 0.36;

interface Piece {
  el: HTMLElement;
  /** Middle of its resting place on screen, half its size, and how far the copy was laid out from there. */
  x: number; y: number; hw: number; hh: number; ox: number; oy: number;
  dx: number; dy: number; turn: number;
  vx: number; vy: number; spin: number;
  /** Seconds since it was knocked off, or -1. */
  hit: number;
}
/** Something that hits words: a thick line on screen, and how fast each end is going. */
interface Bar { ax: number; ay: number; bx: number; by: number; r: number; avx: number; avy: number; bvx: number; bvy: number }

let layer: HTMLElement | null = null;
let pieces: Piece[] = [];
let of = -1;
/** How far the words come down, so they wait below the menu instead of under it. */
let drop = 0;
const bars: (Bar | null)[] = [null, null];

export function clearWords() {
  layer?.remove();
  layer = null;
  pieces = [];
  of = -1;
  bars[0] = bars[1] = null;
}

const WHOLE = '.chip, .btn, .slide, .modules li';

/** Copies the words of [scene] exactly where they are, cut into letters, words and buttons. */
function copyWords(scene: HTMLElement) {
  const box = scene.cloneNode(false) as HTMLElement;
  for (const a of ['id', 'data-off', 'data-pin']) box.removeAttribute(a);
  box.classList.add('knocked');
  box.setAttribute('aria-hidden', 'true');
  box.inert = true;
  const parts: { el: HTMLElement; r: DOMRect }[] = [];
  const kids = [...scene.children].filter((c): c is HTMLElement => c instanceof HTMLElement && +getComputedStyle(c).opacity > 0.05);
  if (!kids.length) return;
  for (const kid of kids) {
    const r = kid.getBoundingClientRect();
    const copy = kid.cloneNode(true) as HTMLElement;
    copy.querySelectorAll('[id]').forEach((e) => e.removeAttribute('id'));
    copy.querySelectorAll('[aria-live]').forEach((e) => e.removeAttribute('aria-live'));
    Object.assign(copy.style, { position: 'absolute', margin: '0', left: `${r.left}px`, top: `${r.top}px`, width: `${r.width}px`, height: `${r.height}px`, opacity: getComputedStyle(kid).opacity });
    box.append(copy);
  }
  scene.parentElement!.append(box);

  const onScreen = (r: DOMRect) => r.width > 0 && r.bottom > -innerHeight * 0.35 && r.top < innerHeight + 20;
  box.querySelectorAll<HTMLElement>(WHOLE).forEach((el) => parts.push({ el, r: el.getBoundingClientRect() }));
  const walk = document.createTreeWalker(box, NodeFilter.SHOW_TEXT);
  const cuts: { node: Text; bits: { from: number; to: number; r: DOMRect }[] }[] = [];
  while (walk.nextNode()) {
    const node = walk.currentNode as Text;
    const parent = node.parentElement!;
    if (parent.closest(WHOLE)) continue;
    const bits = [...node.data.matchAll(parent.closest('h1, h2, strong') ? /\S/gu : /\S+/gu)].map((m) => {
      const range = document.createRange();
      range.setStart(node, m.index);
      range.setEnd(node, m.index + m[0].length);
      return { from: m.index, to: m.index + m[0].length, r: range.getBoundingClientRect() };
    });
    if (bits.some((b) => onScreen(b.r))) cuts.push({ node, bits });
  }
  for (const { node, bits } of cuts) {
    const out: (string | HTMLElement)[] = [];
    let at = 0;
    for (const b of bits) {
      const el = document.createElement('x-bit');
      el.textContent = node.data.slice(b.from, b.to);
      out.push(node.data.slice(at, b.from), el);
      parts.push({ el, r: b.r });
      at = b.to;
    }
    out.push(node.data.slice(at));
    node.replaceWith(...out);
  }
  // Cutting text up loses its kerning and line breaks, so put every bit back where it was.
  const now = parts.map((p) => p.el.getBoundingClientRect());
  pieces = parts.flatMap(({ el, r }, i) => {
    const x = (r.left + r.right) / 2, y = (r.top + r.bottom) / 2;
    const ox = x - (now[i].left + now[i].right) / 2, oy = y - (now[i].top + now[i].bottom) / 2;
    el.style.translate = `${ox}px ${oy}px`;
    if (!onScreen(r)) return [];
    el.style.willChange = 'translate, rotate, opacity';
    return [{ el, x, y, hw: r.width / 2, hh: r.height / 2, ox, oy, dx: 0, dy: 0, turn: 0, vx: 0, vy: 0, spin: 0, hit: -1 }];
  });
  const top = Math.min(...pieces.map((p) => p.y - p.hh));
  drop = Math.min(innerHeight * 0.35, Math.max(0, 84 - top));
  layer = box;
}

const v = new THREE.Vector3();
const ends = [new THREE.Vector2(), new THREE.Vector2()];

/** Follows the line from [a] to [b], in the space of [m], across the screen. */
function track(i: number, m: THREE.Matrix4, a: [number, number], b: [number, number], radius: number, camera: THREE.PerspectiveCamera, view: DOMRect, dt: number) {
  let r = 0;
  [a, b].forEach((p, n) => {
    v.set(p[0], p[1], 0).applyMatrix4(m);
    const depth = camera.position.z - v.z;
    r = Math.max(r, (radius * m.getMaxScaleOnAxis() * view.height) / (2 * Math.tan((camera.fov * Math.PI) / 360) * Math.max(1, depth)));
    v.project(camera);
    ends[n].set(view.left + ((v.x + 1) / 2) * view.width, view.top + ((1 - v.y) / 2) * view.height);
  });
  const [A, B] = ends;
  const old = bars[i];
  const rate = old && dt > 0 ? 1 / dt : 0;
  bars[i] = {
    ax: A.x, ay: A.y, bx: B.x, by: B.y, r,
    avx: old ? (A.x - old.ax) * rate : 0, avy: old ? (A.y - old.ay) * rate : 0,
    bvx: old ? (B.x - old.bx) * rate : 0, bvy: old ? (B.y - old.by) * rate : 0,
  };
}

/** How deep [p] is inside [bar], and which way is out. */
function touch(p: Piece, b: Bar, down: number) {
  const x = p.x + p.dx, y = p.y + p.dy + down;
  const lx = b.bx - b.ax, ly = b.by - b.ay;
  const along = (px: number) => Math.min(1, Math.max(0, ((px - b.ax) * lx + (y - b.ay) * ly) / (lx * lx + ly * ly || 1)));
  // Wide things are hit at their nearest point rather than their middle.
  const reach = Math.max(0, p.hw - p.hh);
  let t = along(x);
  const px = Math.min(x + reach, Math.max(x - reach, b.ax + lx * t));
  t = along(px);
  let nx = px - (b.ax + lx * t), ny = y - (b.ay + ly * t);
  const d = Math.hypot(nx, ny);
  if (d < 0.5) [nx, ny] = [0, -1];
  else [nx, ny] = [nx / d, ny / d];
  return { deep: b.r + Math.min(p.hh, 26) * 0.6 - d, nx, ny, vx: b.avx + (b.bvx - b.avx) * t, vy: b.avy + (b.bvy - b.avy) * t };
}

/** Call once a frame during a hand pull, after the phone has been placed. */
export function knockWords(camera: THREE.PerspectiveCamera, canvas: HTMLElement, dt: number) {
  const { k, from, home } = flight;
  if (k === 0) return layer ? clearWords() : undefined;
  if (of !== from) {
    clearWords();
    of = from;
    if (director.scenes[from]) copyWords(director.scenes[from]);
  }
  if (!layer || dt <= 0) return;
  // The background may change underneath them.
  const theme = THEMES[Math.min(THEMES.length - 1, Math.max(0, Math.round(director.p)))];
  layer.classList.toggle('on-cloud', theme === 'cloud');
  layer.classList.toggle('on-graphite', theme !== 'cloud');
  layer.style.opacity = String(home ? smooth(0, 0.2, k) : 1 - smooth(0.68, 0.78, k));
  const down = drop * smooth(0, 0.24, k);
  layer.style.translate = `0 ${down.toFixed(1)}px`;

  const view = canvas.getBoundingClientRect();
  const straight = BODY.h / 2 - BODY.w * 0.3;
  track(0, grab.phone, [0, straight], [0, -straight], BODY.w / 2, camera, view, dt);
  track(1, grab.matrix, [-0.5, 0], [7, 0], 0.4, camera, view, dt);
  const pulling = k > PULLING && !home;
  const H = view.height;

  for (const p of pieces) {
    for (let i = pulling ? 0 : 1; i < 2 && !home; i++) {
      const c = touch(p, bars[i]!, down);
      if (c.deep <= 0) continue;
      if (!pulling) {
        // Parted by the arm, like grass.
        const give = c.deep * Math.min(1, dt * 16);
        p.dx += c.nx * give;
        p.dy += c.ny * give;
        p.turn += (c.nx * 0.5 - p.turn) * Math.min(1, dt * 8) * Math.min(1, 30 / p.hw);
        continue;
      }
      const into = (c.vx - p.vx) * c.nx + (c.vy - p.vy) * c.ny;
      if (into < 20) continue;
      p.vx += c.nx * Math.max(into * 1.25, H * 0.5) + (c.vx - p.vx) * 0.3;
      p.vy += c.ny * Math.max(into, H * 0.3) * 0.9;
      if (p.hit < 0) {
        p.hit = 0;
        p.vy -= H * (0.25 + Math.random() * 0.75);
        p.spin = (Math.sign(p.vx) || 1) * (3 + Math.random() * 9) * Math.min(1, 40 / p.hw);
      }
      const fast = Math.hypot(p.vx, p.vy) / (H * 3.2);
      if (fast > 1) {
        p.vx /= fast;
        p.vy /= fast;
      }
    }
    if (p.hit >= 0 && !home) {
      p.hit += dt;
      p.vy += H * 3 * dt;
    } else {
      // A spring back to where it belongs.
      p.hit = -1;
      p.vx += (-110 * p.dx - 15 * p.vx) * dt;
      p.vy += (-110 * p.dy - 15 * p.vy) * dt;
      p.spin += (-110 * p.turn - 15 * p.spin) * dt;
    }
    p.dx += p.vx * dt;
    p.dy += p.vy * dt;
    p.turn += p.spin * dt;
    p.el.style.translate = `${(p.ox + p.dx).toFixed(1)}px ${(p.oy + p.dy).toFixed(1)}px`;
    p.el.style.rotate = `${p.turn.toFixed(3)}rad`;
    p.el.style.opacity = p.hit < 0 ? '1' : String(1 - smooth(0.3, 0.75, p.hit));
  }
}
