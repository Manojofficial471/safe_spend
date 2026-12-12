import * as THREE from 'three';
import { THEMES, director, upright } from '@/lib/director';
import { smooth } from '@/lib/money';
import { BODY } from './body';
import { GO, flight, grab, pullTime } from './flight';

/**
 * Hand pull: the words of the scene being left wait in place until the phone is pulled into them, then
 * it kicks them off the screen. Words and lines stay whole and readable: each flies the way it was
 * pushed, shoving the next one along its row, and the rows fan out around the phone.
 * On an upright screen the words are under the phone, so there the arm sweeps them out along with it.
 * A copy of the words is what gets kicked, so the real ones never change. Everything follows from
 * `flight.k`, so a trip that is called off plays backwards and puts every word back.
 */

/** The pull starts here; by LAST even the words the phone never reaches are on their way. */
const PULLING = 0.41;
const LAST = 0.5;

/** Something that flies as one: a word, a button, or everything on a line of small print. */
interface Piece {
  /** What it is made of: how far each copy was laid out from its place, and where it sits from the middle. */
  bits: { el: HTMLElement; ox: number; oy: number; rx: number; ry: number }[];
  /** Middle of its resting place on screen, and half its size. */
  x: number; y: number; hw: number; hh: number;
  /** Which way it goes: 1 right, -1 left. */
  way: number;
  /** How far it has gone. */
  gone: number;
  /** `flight.k` when it was kicked, or -1. */
  hit: number;
  /** The latest `flight.k` at which it goes. */
  by: number;
}

let layer: HTMLElement | null = null;
let pieces: Piece[] = [];
/** Words that had already scrolled up under the menu on a tall screen: they just fade. */
let strays: Piece[] = [];
let of = -1;
let heading = 0;
/** How far the words come down, so they wait below the menu instead of under it, or up, to be all on screen. */
let drop = 0;
/** True once the words are behind the 3D, where the phone and the arm pass in front of them. */
let behind = false;

export function clearWords() {
  layer?.remove();
  layer = null;
  pieces = strays = [];
  of = -1;
  heading = 0;
  behind = false;
}

const back = () => document.querySelector('.stage-back') ?? document.body;
const WHOLE = '.chip, .btn, .slide, .modules li';

/** Copies the words of [scene] exactly where they are, cut into words, lines of small print and buttons. */
function copyWords(scene: HTMLElement, phoneFoot: number) {
  const box = scene.cloneNode(false) as HTMLElement;
  for (const a of ['id', 'data-off', 'data-pin']) box.removeAttribute(a);
  box.classList.add('knocked');
  box.setAttribute('aria-hidden', 'true');
  box.inert = true;
  const parts: { el: HTMLElement; r: DOMRect; small?: boolean }[] = [];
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
  back().append(box);

  const onScreen = (r: DOMRect) => r.width > 0 && r.bottom > -innerHeight * 0.35 && r.top < innerHeight * 1.4;
  box.querySelectorAll<HTMLElement>(WHOLE).forEach((el) => parts.push({ el, r: el.getBoundingClientRect() }));
  const walk = document.createTreeWalker(box, NodeFilter.SHOW_TEXT);
  const cuts: { node: Text; lines: boolean; bits: { from: number; to: number; r: DOMRect }[] }[] = [];
  while (walk.nextNode()) {
    const node = walk.currentNode as Text;
    const parent = node.parentElement!;
    if (parent.closest(WHOLE)) continue;
    const bits: { from: number; to: number; r: DOMRect }[] = [];
    const lines = !parent.closest('h1, h2, strong');
    for (const m of node.data.matchAll(/\S+/gu)) {
      const range = document.createRange();
      const last = bits[bits.length - 1];
      const to = m.index + m[0].length;
      range.setStart(node, lines && last ? last.from : m.index);
      range.setEnd(node, to);
      let r = range.getBoundingClientRect();
      // Still on the same line as the word before: keep them together.
      if (lines && last && r.height < last.r.height * 1.5) {
        last.to = to;
        last.r = r;
        continue;
      }
      range.setStart(node, m.index);
      r = range.getBoundingClientRect();
      bits.push({ from: m.index, to, r });
    }
    if (bits.some((b) => onScreen(b.r))) cuts.push({ node, lines, bits });
  }
  for (const { node, lines, bits } of cuts) {
    const out: (string | HTMLElement)[] = [];
    let at = 0;
    for (const b of bits) {
      const el = document.createElement('x-bit');
      el.textContent = node.data.slice(b.from, b.to);
      out.push(node.data.slice(at, b.from), el);
      parts.push({ el, r: b.r, small: lines });
      at = b.to;
    }
    out.push(node.data.slice(at));
    node.replaceWith(...out);
  }
  // Cutting text up loses its kerning and line breaks, so put every bit back where it was.
  const now = parts.map((p) => p.el.getBoundingClientRect());
  const lines: Piece[] = [];
  pieces = parts.flatMap(({ el, r, small }, i) => {
    const x = (r.left + r.right) / 2, y = (r.top + r.bottom) / 2;
    const ox = x - (now[i].left + now[i].right) / 2, oy = y - (now[i].top + now[i].bottom) / 2;
    el.style.translate = `${ox}px ${oy}px`;
    if (!onScreen(r)) return [];
    el.style.willChange = 'translate, rotate, scale, opacity';
    const bit = { el, ox, oy, rx: x, ry: y };
    const hw = r.width / 2, hh = r.height / 2;
    // A bold number in the middle of a line belongs to that line.
    const line = small && lines.find((l) => Math.abs(l.y - y) < hh * 0.6 && Math.abs(l.x - x) < l.hw + hw + 14);
    if (line) {
      const left = Math.min(line.x - line.hw, r.left), right = Math.max(line.x + line.hw, r.right);
      line.bits.push(bit);
      line.x = (left + right) / 2;
      line.hw = (right - left) / 2;
      return [];
    }
    const piece: Piece = { bits: [bit], x, y, hw, hh, way: 1, gone: 0, hit: -1, by: 1 };
    if (small) lines.push(piece);
    return [piece];
  });
  for (const p of pieces)
    for (const b of p.bits) {
      b.rx -= p.x;
      b.ry -= p.y;
    }
  if (upright()) {
    strays = pieces.filter((p) => p.y < 90);
    pieces = pieces.filter((p) => p.y >= 90);
  }
  const top = Math.min(...pieces.map((p) => p.y - p.hh));
  const low = Math.max(...pieces.map((p) => p.y + p.hh)) - innerHeight + 28;
  const rest = Math.max(84, phoneFoot);
  drop = top < rest ? Math.min(innerHeight * 0.35, rest - top) : -Math.max(0, Math.min(low, top - rest));
  layer = box;
}

const v = new THREE.Vector3();
/** A point on the phone, in pixels on screen. */
function onPhone(x: number, y: number, camera: THREE.Camera, view: DOMRect) {
  v.set(x, y, 0).applyMatrix4(grab.phone).project(camera);
  return { x: view.left + ((v.x + 1) / 2) * view.width, y: view.top + ((1 - v.y) / 2) * view.height };
}

/** Decides who goes which way, and puts whoever is nearest the phone first. */
function plan(dir: number, middle: { x: number; y: number }) {
  heading = dir;
  for (const p of pieces) {
    // Words the phone is leaving behind clear off the other side.
    p.way = upright() || (p.x - middle.x) * dir > 0 ? dir : -dir;
    p.by = upright() ? GO + 0.02 : p.way !== dir ? PULLING : LAST;
    p.hit = -1;
  }
  pieces.sort((a, b) => a.x * a.way - b.x * b.way);
}

/** Call once a frame during a hand pull, after the phone has been placed. [dir] is the way it is going. */
export function knockWords(camera: THREE.PerspectiveCamera, canvas: HTMLElement, dir: number) {
  const { k, from, home } = flight;
  if (k === 0) return layer ? clearWords() : undefined;
  if (of !== from) {
    clearWords();
    of = from;
    // On a tall screen the words go below the phone, clear of it.
    const under = upright() ? onPhone(0, -BODY.h / 2, camera, canvas.getBoundingClientRect()).y + 16 : 0;
    if (director.scenes[from]) copyWords(director.scenes[from], under);
  }
  if (!layer) return;
  if (behind !== k > 0.15) {
    behind = !behind;
    if (behind) back().prepend(layer);
    else back().append(layer);
  }
  // The background may change underneath them.
  const theme = THEMES[Math.min(THEMES.length - 1, Math.max(0, Math.round(director.p)))];
  layer.classList.toggle('on-cloud', theme === 'cloud');
  layer.classList.toggle('on-graphite', theme !== 'cloud');
  layer.style.opacity = String(home ? smooth(0, 0.2, k) : 1 - smooth(0.7, 0.76, k));
  const down = drop * smooth(0, 0.24, k);
  layer.style.translate = `0 ${down.toFixed(1)}px`;

  for (const p of strays) for (const { el } of p.bits) el.style.opacity = String(1 - smooth(0, 0.07, k));

  const view = canvas.getBoundingClientRect();
  const W = view.width, H = view.height;
  const middle = onPhone(0, 0, camera, view);
  if (heading !== dir) plan(dir, middle);
  // The edge of the phone that does the kicking.
  const head = onPhone((dir * BODY.w) / 2, BODY.h / 2, camera, view);
  const foot = onPhone((dir * BODY.w) / 2, -BODY.h / 2, camera, view);

  pieces.forEach((p, i) => {
    const y = p.y + down;
    const t = Math.min(1, Math.max(0, (y - head.y) / (foot.y - head.y || 1)));
    /** How far it has to be to stay clear of the phone. */
    const kicked = p.way === dir && !upright() ? (head.x + (foot.x - head.x) * t - p.x) * dir + p.hw + 6 : -1;
    /** …and of the word behind it, which shoves it along. */
    let shoved = 0;
    for (let j = 0; j < i; j++) {
      const q = pieces[j];
      if (q.way !== p.way || q.gone === 0 || Math.abs(q.y - p.y) > Math.min(q.hh, p.hh)) continue;
      const gap = (p.x - q.x) * p.way - p.hw - q.hw;
      if (gap > -4) shoved = Math.max(shoved, q.gone - gap * 0.6);
    }
    if (p.hit > k) p.hit = -1;
    if (p.hit < 0 && k > Math.min(p.by, PULLING)) {
      // Rows go one after another, starting level with the hand.
      const turn = (Math.abs(y - middle.y) / H) * 0.07;
      if (kicked > 0 || shoved > 0 || k > p.by + turn) p.hit = k;
    }
    const s = p.hit < 0 ? 0 : (k - p.hit) * pullTime();
    p.gone = p.hit < 0 ? 0 : Math.max(W * (upright() ? 0.7 * s + 5.5 * s * s : 0.75 * s + 1.9 * s * s), kicked, shoved);

    // Rows above the hand fly up and those below fly down, each pointing the way it is going.
    const fan = Math.min(0.5, Math.max(-0.5, (y - middle.y) / H)) * 0.42 - 0.05;
    const dx = p.way * p.gone, dy = p.gone * fan;
    const tip = Math.atan(fan) * p.way * smooth(0, 0.16, s);
    // Squashed by the blow for a moment.
    const squash = Math.sin(Math.PI * Math.min(1, s / 0.16)) * Math.min(0.14, 14 / p.hw);
    const sx = 1 - squash, sy = 1 + squash * 0.8;
    const cos = Math.cos(tip), sin = Math.sin(tip);
    for (const { el, ox, oy, rx, ry } of p.bits) {
      const x = rx * sx * cos - ry * sy * sin - rx, y = rx * sx * sin + ry * sy * cos - ry;
      el.style.translate = `${(ox + dx + x).toFixed(1)}px ${(oy + dy + y).toFixed(1)}px`;
      el.style.rotate = `${tip.toFixed(3)}rad`;
      el.style.scale = `${sx.toFixed(3)} ${sy.toFixed(3)}`;
      el.style.opacity = String(1 - smooth(0.4, 0.62, s));
    }
  });
}
