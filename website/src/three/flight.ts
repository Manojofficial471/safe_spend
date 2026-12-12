import * as THREE from 'three';
import { director, upright } from '@/lib/director';
import { smooth } from '@/lib/money';
import { BODY } from './body';
import { GRIP, HOLD, TILT } from './hand-shape';

/**
 * How the phone gets from one scene to the next: coins are punched out of it
 * from the bottom up, pour across the screen, and build it again at the far end.
 * This file holds the shared timing; CoinStream flies the coins, `punch` cuts the holes.
 */

/** One coin per cell of this grid laid over the phone. */
export const COLS = 14;
export const ROWS = 29;
export const CELL = { w: BODY.w / COLS, h: BODY.h / ROWS };

/** Seconds for the whole trip. */
export const TRIP_S = 1.55;
/** Liquid gold needs longer: it covers the phone until `out`, and uncovers it from `in`. */
const POUR_S = 2.1;
export const POUR = { out: 0.24, in: 0.78 };
/** The phone is coming apart until OUT, and going back together from IN. */
export const OUT = 0.42;
export const IN = 0.58;

/** When each cell's coin goes, 0–0.9. Bottom first, so the owl is last off. */
export const ORDER = (() => {
  const out = new Float32Array(COLS * ROWS);
  let seed = 7;
  const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
  for (let r = 0; r < ROWS; r++)
    for (let c = 0; c < COLS; c++) out[r * COLS + c] = 0.9 * (0.76 * (r / (ROWS - 1)) + 0.24 * rnd());
  return out;
})();

export const flight = {
  /** Scene the phone is in, and the one it is heading for. */
  from: 0,
  to: 0,
  /** 0 = whole, in `from` · 1 = whole, in `to`. */
  k: 0,
  /** True while it is on its way back to `from`, the trip called off. */
  home: false,
  /** The phone's placing at each end, for the coins to leave from and land on. */
  a: new THREE.Matrix4(),
  b: new THREE.Matrix4(),
};

/** True while there is too little phone left to tap. */
export const inPieces = () => flight.k > 0.1 && flight.k < 0.9;

/* ───────────────────────── Which scene? ───────────────────────── */

let last = 0;
let want = -1;

/** Follows the scroll, with enough slack that stopping between scenes never leaves the phone in bits. */
function wanted(p: number) {
  // The hand sets off sooner, while there are still words on screen to knock over.
  const slack = director.fx === 'hand' ? 0.2 : 0.26;
  if (want < 0) {
    last = p;
    return (want = Math.round(p));
  }
  const i = Math.floor(p);
  const t = p - i;
  if (p - last > 0.015) {
    last = p;
    want = Math.max(want, t > slack ? i + 1 : i);
  } else if (last - p > 0.015) {
    last = p;
    want = Math.min(want, t < 1 - slack ? i : i + 1);
  }
  if (Math.abs(p - want) > 0.8) want = Math.round(p);
  return want;
}

/** Moves the trip along by [dt]. */
export function advance(p: number, dt: number) {
  const f = flight;
  const w = wanted(p);
  if (f.k === 0) f.to = w;
  else if (f.k < OUT && w !== f.from) f.to = w; // nothing has landed yet, so it can still change its mind
  f.home = false;
  if (f.from === f.to) return;
  const home = (f.home = w === f.from);
  const hurry = !home && w !== f.to ? 2 : 1;
  f.k = Math.min(1, Math.max(0, f.k + ((home ? -1 : 1) * dt * hurry) / (director.fx === 'liquid' ? POUR_S : director.fx === 'save' ? SAVE_S : director.fx === 'hand' ? pullTime() : TRIP_S)));
  if (f.k === 1) {
    f.from = f.to;
    f.k = 0;
  }
}

/** Jump straight to a scene: first frame, or motion turned off. */
export function settle(scene: number) {
  flight.from = flight.to = scene;
  flight.k = 0;
}

/** Progress of coin [i], 0 = still in the old phone, 1 = in the new one. */
export const coinAt = (i: number) => (flight.k - OUT * ORDER[i]) / IN;

/* Savings jar: coins leave until `out`, are all in the jar around halfway, and have built the phone again from `in` on. */
export const SAVE = { out: 0.3, in: 0.7, hop: 0.16 };
const SAVE_S = 2.7;

/** Where the jar stands. */
export const jar = new THREE.Object3D();

/** The cell each coin lands in afterwards. Last into the jar is first out, so the pile shrinks from the top. */
export const SWAP = (() => {
  const rank = Array.from(ORDER.keys()).sort((a, b) => ORDER[a] - ORDER[b]);
  const out = new Uint16Array(rank.length);
  rank.forEach((cell, r) => (out[cell] = rank[rank.length - 1 - r]));
  return out;
})();

/** Coin [i]'s way into the jar and its way out, each 0–1. */
export const saveAt = (i: number) => ({
  into: (flight.k - SAVE.out * ORDER[i]) / SAVE.hop,
  outOf: (flight.k - (SAVE.in - SAVE.hop) - (1 - SAVE.in) * ORDER[SWAP[i]]) / SAVE.hop,
});

/** How much of the money is in the jar. */
export const savedAt = () => ORDER.reduce((n, _, i) => n + (saveAt(i).into >= 1 ? 1 : 0), 0) / ORDER.length;

/** How far over the owl has flown. */
export const owlAt = () => smooth(0.12, 0.9, flight.k);

/** How visible scene [i]'s words are: they step aside while the coins go by. */
export const wordsAt = (i: number) => {
  const { k, from, to, home } = flight;
  if (director.fx === 'hand')
    // The old words are handed over to knock.ts, and the new ones wait until they are gone.
    return Math.max(i === from ? (home ? 1 - smooth(0, 0.2, k) : +(k === 0)) : 0, i === to ? (upright() ? +(k > GONE) : smooth(0.66, 0.84, k)) : 0);
  return Math.max(
    i === from ? 1 - smooth(0, 0.16, k) : 0,
    i === to ? smooth(0.66, 0.9, k) : 0,
  );
};

/** How far to the side scene [i]'s words are, in screen widths: on an upright screen they ride in behind the phone. */
export const wordsOff = (i: number) =>
  director.fx === 'hand' && upright() && i === flight.to && i !== flight.from && flight.k > 0 ? -across() * glide(flight.k - 0.015) : 0;

/* ───────────────────────── Coin spin (the other transition) ───────────────────────── */

/** The phone turns edge-on until EDGE, is a coin until 1 - EDGE, then turns to face you again. */
export const EDGE = 0.22;

/** Yaw at which something standing at [p] squarely faces the camera. */
const facing = (p: THREE.Vector3) => -Math.atan2(p.x, 12 - p.z);

/** Extra yaw that turns a phone standing at [o] edge-on, as far as this moment of the trip calls for. */
export function phoneTurn(o: THREE.Object3D, dir: number) {
  const { k } = flight;
  const left = facing(o.position) - o.rotation.y;
  if (k < 0.5) return (left + (dir * Math.PI) / 2) * Math.pow(Math.min(1, k / EDGE), 2);
  return (left - (dir * Math.PI) / 2) * Math.pow(Math.min(1, (1 - k) / EDGE), 2);
}

/** Places the coin between phones [a] and [b], edge-on at both ends so nobody sees the swap. */
export function placeSpinner(coin: THREE.Object3D, a: THREE.Object3D, b: THREE.Object3D, dir: number) {
  const u = (flight.k - EDGE) / (1 - 2 * EDGE);
  coin.visible = u > 0 && u < 1;
  if (!coin.visible) return;
  const e = u * u * (3 - 2 * u);
  const mid = Math.sin(Math.PI * u);
  coin.position.lerpVectors(a.position, b.position, e);
  coin.position.y -= mid * 0.45;
  coin.position.z += mid * 0.8;
  const from = facing(a.position) + (dir * Math.PI) / 2;
  const to = facing(b.position) + dir * Math.PI * 3.5;
  coin.rotation.set(mid * 0.25, from + (to - from) * u, -dir * mid * 0.22, 'ZXY');
  // As tall as the phone when they swap, smaller on the way over.
  const size = a.scale.x + (b.scale.x - a.scale.x) * e;
  coin.scale.setScalar((BODY.h / 2) * size * (1 - 0.42 * Math.pow(mid, 0.7)));
}

/* ───────────────────────── Owl delivery (the third transition) ───────────────────────── */

const V = { c: new THREE.Vector3(), g: new THREE.Vector3(), s: new THREE.Vector3(), q: new THREE.Quaternion(), r: new THREE.Euler(), m: new THREE.Matrix4(), w: new THREE.Matrix4() };

/**
 * The owl flies the phone from [a] to [b]. Places [phone], a child of [holder], and
 * [perch], whose owl stands at [feet]. Both start and end exactly where they normally are.
 */
export function carry(phone: THREE.Object3D, holder: THREE.Object3D, perch: THREE.Object3D, feet: THREE.Vector3, a: THREE.Object3D, b: THREE.Object3D, dir: number) {
  const e = smooth(0.06, 0.94, flight.k);
  const mid = Math.sin(Math.PI * e);
  const mix = (x: number, y: number) => x + (y - x) * e;
  const full = mix(a.scale.x, b.scale.x);
  const size = full * (1 - 0.42 * mid);
  // Hangs back as they speed up, swings forward as they slow down.
  const swing = -dir * 0.6 * Math.sin(Math.PI * 2 * e) * Math.sqrt(mid);
  const half = (BODY.h / 2) * size;

  V.c.lerpVectors(a.position, b.position, e);
  V.c.x += Math.sin(swing) * half;
  V.c.y += (1 - Math.cos(swing)) * half + mid * 0.3 + mid * Math.sin(e * Math.PI * 8) * 0.07;
  V.c.z += mid * 0.9;
  V.r.set(mix(a.rotation.x, b.rotation.x), mix(a.rotation.y, b.rotation.y), mix(a.rotation.z, b.rotation.z) + swing);
  V.w.compose(V.c, V.q.setFromEuler(V.r), V.s.setScalar(size));

  // The owl shuffles to the middle of the top edge to keep its balance.
  V.g.set(feet.x * (1 - mid), feet.y, feet.z).applyMatrix4(V.w);
  perch.rotation.set(V.r.x, V.r.y, (V.r.z - swing) * (1 - mid) + swing * 0.35);
  perch.scale.setScalar(full);
  perch.position.copy(feet).multiplyScalar(full).applyEuler(perch.rotation).negate().add(V.g);

  holder.updateMatrix();
  V.m.copy(holder.matrix).invert().multiply(V.w).decompose(phone.position, phone.quaternion, phone.scale);
  return mid;
}

/* ───────────────────────── Dive in (the fourth transition) ───────────────────────── */

/** The phone rushes at the camera until its screen fills the view, then backs away to its next spot. */
export function dive(phone: THREE.Object3D, holder: THREE.Object3D, perch: THREE.Object3D, a: THREE.Object3D, b: THREE.Object3D, aspect: number) {
  const { k } = flight;
  const o = k < 0.5 ? a : b;
  const e = k < 0.5 ? smooth(0.03, 0.46, k) : 1 - smooth(0.53, 0.86, k);
  // Distances from the camera: where it stands, and where the screen covers the whole view.
  const home = 12 - o.position.z;
  const view = 2 * Math.tan((15 * Math.PI) / 180);
  const fill = Math.max(1.2, Math.min(1.8 / (view * aspect), 3.6 / view) * 0.94);
  // Multiplying rather than adding keeps the zoom feeling even all the way in.
  const d = home * Math.pow(fill / home, e);
  const size = o.scale.x + (1 - o.scale.x) * e;
  V.c.set((o.position.x / home) * (1 - e) * d, (o.position.y / home) * (1 - e) * d, 12 - d);
  V.r.set(o.rotation.x * (1 - e), o.rotation.y * (1 - e), o.rotation.z * (1 - e));
  V.w.compose(V.c, V.q.setFromEuler(V.r), V.s.setScalar(size));

  perch.position.copy(V.c);
  perch.rotation.copy(V.r);
  perch.scale.setScalar(size);
  holder.updateMatrix();
  V.m.copy(holder.matrix).invert().multiply(V.w).decompose(phone.position, phone.quaternion, phone.scale);
  return e;
}

/* ───────────────────────── Drop and bounce (the fifth transition) ───────────────────────── */

/** Height above the floor [t] of the way through a fall: one long drop, then two smaller bounces. */
function bounce(t: number) {
  const hop = (at: number, half: number, h: number) => h * (1 - ((t - at) / half) ** 2);
  if (t <= 0.4) return hop(0, 0.4, 6.5);
  if (t <= 0.75) return hop(0.575, 0.175, 0.6);
  return hop(0.875, 0.125, 0.14);
}

/** The phone hops and falls out of the bottom of the screen, then lands from above. The owl flies over to meet it. */
export function drop(phone: THREE.Object3D, holder: THREE.Object3D, perch: THREE.Object3D, a: THREE.Object3D, b: THREE.Object3D, dir: number) {
  const { k } = flight;
  const o = k < 0.5 ? a : b;
  let y = 0;
  let tilt = 0;
  let squash = 0;
  if (k < 0.5) {
    const t = Math.min(1, k / 0.45);
    if (t < 0.35) y = 0.28 * Math.sin((Math.PI * t) / 0.35);
    else {
      const f = (t - 0.35) / 0.65;
      y = -6.5 * f * f;
      tilt = -dir * 0.5 * f;
    }
  } else {
    const t = Math.min(1, (k - 0.5) / 0.48);
    y = bounce(t);
    tilt = dir * Math.min(0.3, y * 0.14);
    squash = 0.09 * Math.exp(-(((t - 0.4) / 0.045) ** 2)) + 0.04 * Math.exp(-(((t - 0.75) / 0.04) ** 2));
  }
  const s = o.scale.x;
  V.c.copy(o.position);
  V.c.y += y - squash * (BODY.h / 2) * s;
  V.r.set(o.rotation.x, o.rotation.y, o.rotation.z + tilt);
  V.w.compose(V.c, V.q.setFromEuler(V.r), V.s.set(s * (1 + squash * 0.6), s * (1 - squash), s));
  holder.updateMatrix();
  V.m.copy(holder.matrix).invert().multiply(V.w).decompose(phone.position, phone.quaternion, phone.scale);

  // Left in mid-air, the owl flaps over and touches down once the bouncing stops.
  const e = smooth(0.2, 0.85, k);
  const air = smooth(0.06, 0.25, k) * (1 - smooth(0.78, 1, k));
  perch.position.lerpVectors(a.position, b.position, e);
  perch.position.y += air * (0.1 + Math.sin(k * Math.PI * 12) * 0.08);
  perch.position.z += air * 1.3;
  const mix = (x: number, z: number) => x + (z - x) * e;
  perch.rotation.set(mix(a.rotation.x, b.rotation.x), mix(a.rotation.y, b.rotation.y), mix(a.rotation.z, b.rotation.z) - dir * Math.sin(Math.PI * e) * 0.2);
  perch.scale.setScalar(mix(a.scale.x, b.scale.x));
  return air;
}

/* ───────────────────────── Hand pull ───────────────────────── */

const PULL_S = 2.3;
/** On an upright screen there is no room to pull the phone across, so it is pulled right off, and back in from the other side. */
const SWIPE_S = 1.9;
/** Seconds the pull takes on this screen. */
export const pullTime = () => (upright() ? SWIPE_S : PULL_S);
/** Upright: the phone leaves from GO, and is out of sight at GONE. */
export const GO = 0.29;
export const GONE = 0.5;
/** Upright: which way everything moves. Onwards is always left, like turning a page. */
export const across = () => (flight.to > flight.from ? -1 : 1);
/** Upright: how far the phone still is from its new place, 1 = just off the screen. Slightly overshoots. */
const glide = (k: number) => {
  const u = Math.min(1, Math.max(0, (k - GONE) / (1 - GONE)));
  return Math.exp(-6 * u) * Math.cos(4.2 * u) * (1 - smooth(0.8, 1, u));
};
/** The moment the hand meets the phone. */
const TOUCH = 0.215;

/**
 * The phone's ride, worked out once as a weight on a spring: `go` is how far across it is (it runs a little
 * past the end and comes back), `lean` how far it trails behind the hand, `speed` how fast it is going. The last two peak at 1.
 */
const RIDE = (() => {
  const N = 460;
  const go = new Float32Array(N + 1), lean = new Float32Array(N + 1), speed = new Float32Array(N + 1);
  const dt = PULL_S / N;
  let x = 0, v = 0, r = 0, w = 0;
  for (let i = 1; i <= N; i++) {
    const k = i / N;
    // One tug that does not quite shift it, then the real pull.
    const aim = 0.085 * smooth(0.29, 0.34, k) * (1 - smooth(0.35, 0.41, k)) + smooth(0.4, 0.62, k);
    const acc = 17 * 17 * (aim - x) - 2 * 0.62 * 17 * v;
    v += acc * dt;
    x += v * dt;
    w += (-acc - 12 * 12 * r - 2 * 0.56 * 12 * w) * dt;
    r += w * dt;
    // Whatever is left of the wobble dies away before the trip ends.
    const rest = smooth(0.84, 0.98, k);
    go[i] = x + (1 - x) * rest;
    lean[i] = r * (1 - rest);
    speed[i] = v * (1 - rest);
  }
  for (const a of [lean, speed]) {
    const top = a.reduce((m, n) => Math.max(m, Math.abs(n)), 0);
    a.forEach((n, i) => (a[i] = n / top));
  }
  return { go, lean, speed };
})();
const ride = (a: Float32Array, k: number) => {
  const t = Math.min(1, Math.max(0, k)) * (a.length - 1);
  const i = Math.min(a.length - 2, Math.floor(t));
  return a[i] + (a[i + 1] - a[i]) * (t - i);
};

/** Upright: gathers speed on the way out. 1 = just off the screen. */
const leaving = (k: number) => Math.pow(Math.min(1, Math.max(0, (k - GO) / (GONE - GO))), 2.1);
/** Upright: how far aside everything that goes along with the phone is, 1 or -1 = just off the screen. */
export const aside = () =>
  director.fx !== 'hand' || director.reduced || !upright() || flight.k === 0 ? 0 : across() * (flight.k < GONE ? leaving(flight.k) : -glide(flight.k));

/** Where the phone and the hand are, how far the hand has closed (0–1, below 0 = spread wide), and which side it comes from (-1 left, 1 right). */
export const grab = { phone: new THREE.Matrix4(), matrix: new THREE.Matrix4(), grip: 0, side: 1 };
const step = new THREE.Matrix4();

/**
 * A hand swings in from the side the phone is heading for, takes hold, tugs, and pulls it across.
 * [half] is half the width of the view; on an upright screen the phone goes past it and returns from the other side.
 * The phone hangs from the grip, and the owl, standing at [feet], hangs on.
 */
export function pull(phone: THREE.Object3D, holder: THREE.Object3D, perch: THREE.Object3D, feet: THREE.Vector3, a: THREE.Object3D, b: THREE.Object3D, dir: number, half: number) {
  const { k } = flight;
  const swipe = upright();
  const e = swipe ? +(k >= GONE) : ride(RIDE.go, k);
  const out = swipe ? leaving(k) : 0;
  const left = swipe && k >= GONE ? glide(k) : 0;
  const lean = swipe ? (k < GONE ? -out : -left) * 0.8 : ride(RIDE.lean, k);
  const speed = swipe ? (k < GONE ? out : left) : ride(RIDE.speed, k);
  const since = (k - TOUCH) * pullTime();
  const bump = since > 0 ? Math.sin(since * 15) * Math.exp(-since * 8) : 0;
  const mix = (x: number, y: number) => x + (y - x) * e;
  const size = mix(a.scale.x, b.scale.x);

  // It turns about the hand rather than its own middle.
  const tilt = -dir * (lean * 0.24 + bump * 0.05);
  const hx = dir * (BODY.w / 2) * size;
  const hy = HOLD * size;
  V.c.lerpVectors(a.position, b.position, e);
  V.c.x += hx - (hx * Math.cos(tilt) - hy * Math.sin(tilt)) - dir * bump * 0.07;
  V.c.y += hy - (hx * Math.sin(tilt) + hy * Math.cos(tilt));
  // Lifted over, rather than dragged.
  V.c.y += (swipe ? speed * 0.5 : Math.sin(Math.PI * Math.min(1, Math.max(0, e)))) * 0.34 * size;
  if (swipe) V.c.x += dir * (half + BODY.w * size + 0.3) * (k < GONE ? out : -left);
  V.c.z += Math.max(0, speed) * 0.5;
  V.r.set(mix(a.rotation.x, b.rotation.x), mix(a.rotation.y, b.rotation.y) + dir * (speed * 0.2 + bump * 0.12), mix(a.rotation.z, b.rotation.z) + tilt);
  V.w.compose(V.c, V.q.setFromEuler(V.r), V.s.setScalar(size));
  holder.updateMatrix();
  V.m.copy(holder.matrix).invert().multiply(V.w).decompose(phone.position, phone.quaternion, phone.scale);

  // The owl keeps its feet planted and sways a moment later than the phone.
  V.g.copy(feet).applyMatrix4(V.w);
  perch.rotation.copy(V.r);
  perch.rotation.z -= dir * (swipe ? lean : ride(RIDE.lean, k - 0.03)) * 0.2;
  perch.scale.setScalar(size);
  perch.position.copy(feet).multiplyScalar(size).applyEuler(perch.rotation).negate().add(V.g);

  grab.phone.copy(V.w);
  // Upright: the hand has let go by the time the phone comes back in.
  grab.side = swipe && k >= GONE ? 0 : dir;
  // Loose on the way in, spread just before it lands, shut, then loose again as it leaves.
  const hold = smooth(TOUCH - 0.03, TOUCH + 0.075, k) * (1 - smooth(0.73, 0.83, k));
  const loose = 0.4 * (1 - smooth(0.06, 0.16, k)) + 0.35 * smooth(0.88, 0.97, k);
  const spread = 0.22 * smooth(0.1, 0.17, k) * (1 - smooth(TOUCH - 0.03, TOUCH, k));
  grab.grip = hold + loose - spread;
  const coming = Math.pow(1 - Math.min(1, k / (TOUCH + 0.02)), 2);
  const going = Math.pow(Math.max(0, (k - 0.8) / 0.2), 2);
  // Extra reach, so it always starts out of sight however far the phone is from the edge.
  const far = Math.pow(coming, 4) * 8;
  // The wrist only turns once the fingers are out from behind the phone.
  const clear = smooth(0.35, 1, going);
  grab.matrix
    .copy(V.w)
    .multiply(step.makeTranslation(dir * (BODY.w / 2), HOLD, 0))
    .multiply(step.makeScale(dir * GRIP, GRIP, GRIP))
    // It comes round in a curve and turns its wrist on the way, squaring up before the fingers go behind the phone.
    .multiply(step.makeRotationZ(-TILT + coming * 0.5 - going * 0.35))
    .multiply(step.makeTranslation((coming + going) * 5.2 + far, 0, 0))
    .multiply(step.makeRotationX(coming * 0.55 - clear * 0.8))
    .multiply(step.makeRotationZ(clear * 0.5 - coming * 0.5));
  return Math.max(Math.abs(speed), Math.abs(bump) * 0.7);
}

/* ───────────────────────── Cutting holes ───────────────────────── */

const order = new THREE.DataTexture(ORDER, COLS, ROWS, THREE.RedFormat, THREE.FloatType);
order.needsUpdate = true;

const uniforms = {
  uToPhone: { value: new THREE.Matrix4() },
  uOrder: { value: order },
  /** 0 = whole · 1 = coming apart · 2 = going together. */
  uPunch: { value: 0 },
  uCut: { value: 0 },
};

/** Call once a frame with the phone's world matrix. */
export function cut(world: THREE.Matrix4) {
  const { fx } = director;
  const k = fx === 'shower' || fx === 'save' ? flight.k : 0;
  const gone = fx === 'save' ? SAVE.out : OUT;
  const back = fx === 'save' ? SAVE.in : IN;
  uniforms.uToPhone.value.copy(world).invert();
  uniforms.uPunch.value = k === 0 ? 0 : k < 0.5 ? 1 : 2;
  uniforms.uCut.value = k < 0.5 ? k / gone : (k - back) / (1 - back);
}

/** Lets a phone material be cut into coins. [glow] lights the edge of each hole. */
export function punch<T extends THREE.Material>(mat: T, glow = true): T {
  mat.onBeforeCompile = (s) => {
    Object.assign(s.uniforms, uniforms);
    s.vertexShader =
      'uniform mat4 uToPhone;\nvarying vec2 vPhone;\n' +
      s.vertexShader.replace(
        '#include <project_vertex>',
        '#include <project_vertex>\nvPhone = (uToPhone * modelMatrix * vec4(transformed, 1.0)).xy;',
      );
    s.fragmentShader =
      `uniform sampler2D uOrder;
uniform float uPunch;
uniform float uCut;
varying vec2 vPhone;
` +
      s.fragmentShader
        .replace(
          '#include <clipping_planes_fragment>',
          `#include <clipping_planes_fragment>
float hot = 0.0;
if (uPunch > 0.5) {
  vec2 grid = vec2(${COLS.toFixed(1)}, ${ROWS.toFixed(1)});
  vec2 at = (vPhone / vec2(${BODY.w.toFixed(3)}, ${BODY.h.toFixed(3)}) + 0.5) * grid;
  vec2 cell = clamp(floor(at), vec2(0.0), grid - 1.0);
  float grown = clamp((uCut - texture2D(uOrder, (cell + 0.5) / grid).r) / 0.1, 0.0, 1.0);
  float d = length(at - cell - 0.5) - grown * 0.86;
  if (grown > 0.0 || uPunch > 1.5) {
    if (uPunch < 1.5 ? d < 0.0 : d > 0.0 && grown < 1.0) discard;
    hot = grown < 1.0 ? 1.0 - smoothstep(0.0, 0.16, abs(d)) : 0.0;
  }
}`,
        )
        .replace(
          '#include <dithering_fragment>',
          `#include <dithering_fragment>
${glow ? 'gl_FragColor.rgb = mix(gl_FragColor.rgb, vec3(0.95, 0.74, 0.32), hot);' : ''}`,
        );
  };
  mat.customProgramCacheKey = () => `punch-${glow}`;
  return mat;
}

