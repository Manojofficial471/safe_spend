import * as THREE from 'three';
import { BODY } from './body';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';

/**
 * Turns the jointed hand in public/hand.glb (@webxr-input-profiles/assets, MIT) into one that
 * reaches in from +x and holds a phone by its edge, the way you would: palm towards you, fingers
 * behind the phone, thumb on the glass (+z).
 * Each point knows where it is with the hand open and with it closed.
 */

export interface Build { size: number; plump: number }
export const MAN: Build = { size: 15.5, plump: 1.06 };
export const WOMAN: Build = { size: 14.2, plump: 0.84 };

export interface Spot { at: THREE.Vector3; turn: THREE.Quaternion }
/** The skin's height around a spot: a + b·x + c·y + d·x² + e·xy + f·y². */
export type Skin = number[];
export interface HandShape {
  geometry: THREE.BufferGeometry;
  /** The thumbnail, with the hand open and closed. */
  nail: { open: Spot; closed: Spot; r: number; skin: Skin };
  wrist: { x: number; y: number; z: number; ry: number; rz: number };
}

const FINGERS = ['index-finger', 'middle-finger', 'ring-finger', 'pinky-finger'] as const;
const PARTS = ['metacarpal', 'phalanx-proximal', 'phalanx-intermediate', 'phalanx-distal', 'tip'] as const;
const THUMB = ['thumb-metacarpal', 'thumb-phalanx-proximal', 'thumb-phalanx-distal', 'thumb-tip'];
const DEG = Math.PI / 180;

/** Bend at knuckle, middle joint and end joint, in degrees towards the palm. The first is worked out. */
const CURL = { index: [0, 6, 3], middle: [0, 8, 4], ring: [0, 10, 5], pinky: [0, 10, 5] };
/** How much bigger the hand is drawn than it is built, so it is life size beside the phone. */
export const GRIP = 1.42;
/** How far up the phone's side the hand takes hold, from its middle. */
export const HOLD = -0.3;
/** The phone's far edge, at the size the hand is built. */
const FAR = -BODY.w / GRIP;
/** Half the phone's thickness, at the size the hand is built. */
const FACE = 0.105 / GRIP;
/** The forearm comes from below: how far the whole hand is turned. */
export const TILT = 0.78;

/** The hand closes one finger after another, thumb last, and opens the other way round. */
export const LAG = { index: 0, middle: 0.14, ring: 0.28, pinky: 0.42, thumb: 0.5 };
const LAST = LAG.thumb;
/** How far a finger that lags by [lag] has closed when the hand as a whole is at [grip]. Below 0 it spreads. */
export const closing = (grip: number, lag: number) => {
  const t = Math.min(1, Math.max(0, grip * (1 + LAST) - lag));
  return t * t * (3 - 2 * t) + Math.min(0, grip);
};
/** The same, for the shaders. */
const CLOSING = `uniform float uGrip;
attribute float lag;
float closing() { return smoothstep(0.0, 1.0, uGrip * ${(1 + LAST).toFixed(2)} - lag) + min(0.0, uGrip); }
`;

let source: Promise<THREE.SkinnedMesh> | null = null;
const load = () =>
  (source ??= new GLTFLoader().loadAsync('/hand.glb').then((g) => {
    let mesh: THREE.SkinnedMesh | null = null;
    g.scene.traverse((o) => {
      if ((o as THREE.SkinnedMesh).isSkinnedMesh) mesh = o as THREE.SkinnedMesh;
    });
    if (!mesh) throw new Error('hand.glb has no skinned mesh');
    return mesh;
  }));

/* ───────────────────────── Smoothing ───────────────────────── */

/** One round of Loop subdivision over points of [n] numbers each. */
function loop(data: number[], n: number, tri: number[]): [number[], number[]] {
  const count = data.length / n;
  const edge = new Map<number, { a: number; b: number; far: number[]; id: number }>();
  const key = (a: number, b: number) => Math.min(a, b) * count + Math.max(a, b);
  for (let t = 0; t < tri.length; t += 3)
    for (let e = 0; e < 3; e++) {
      const a = tri[t + e], b = tri[t + ((e + 1) % 3)], c = tri[t + ((e + 2) % 3)];
      const k = key(a, b);
      const found = edge.get(k);
      if (found) found.far.push(c);
      else edge.set(k, { a, b, far: [c], id: 0 });
    }
  const near: number[][] = Array.from({ length: count }, () => []);
  const rim: number[][] = Array.from({ length: count }, () => []);
  for (const e of edge.values()) {
    near[e.a].push(e.b);
    near[e.b].push(e.a);
    if (e.far.length === 1) {
      rim[e.a].push(e.b);
      rim[e.b].push(e.a);
    }
  }
  const out = new Array<number>((count + edge.size) * n);
  for (let v = 0; v < count; v++) {
    const around = rim[v].length === 2 ? rim[v] : near[v];
    const beta = rim[v].length === 2 ? 1 / 8 : around.length === 3 ? 3 / 16 : 3 / (8 * around.length);
    for (let k = 0; k < n; k++) {
      let sum = 0;
      for (const u of around) sum += data[u * n + k];
      out[v * n + k] = data[v * n + k] * (1 - around.length * beta) + sum * beta;
    }
  }
  let next = count;
  for (const e of edge.values()) {
    e.id = next++;
    for (let k = 0; k < n; k++) {
      const ends = data[e.a * n + k] + data[e.b * n + k];
      out[e.id * n + k] = e.far.length === 2 ? ends * 0.375 + (data[e.far[0] * n + k] + data[e.far[1] * n + k]) * 0.125 : ends / 2;
    }
  }
  const faces: number[] = [];
  for (let t = 0; t < tri.length; t += 3) {
    const [a, b, c] = [tri[t], tri[t + 1], tri[t + 2]];
    const [x, y, z] = [edge.get(key(a, b))!.id, edge.get(key(b, c))!.id, edge.get(key(c, a))!.id];
    faces.push(a, x, z, x, b, y, z, y, c, x, y, z);
  }
  return [out, faces];
}

/* ───────────────────────── Building ───────────────────────── */

export async function sculpt(o: Build): Promise<HandShape> {
  const mesh = await load();
  const bones = mesh.skeleton.bones.map((b) => b.name);
  const S = o.size;
  // Model space to ours: fingers along -x, palm to +z, index finger on top. This mirrors it.
  const place = (x: number, y: number, z: number) => new THREE.Vector3(y * S, -z * S, x * S);
  const joint = new Map<string, THREE.Vector3>();
  mesh.skeleton.boneInverses.forEach((inv, i) => {
    const p = new THREE.Vector3().setFromMatrixPosition(inv.clone().invert());
    joint.set(bones[i], place(p.x, p.y, p.z));
  });
  const J = (name: string) => joint.get(name)!;
  // The knuckles go just behind the phone, so its edge sits in the crook of the thumb.
  const shift = new THREE.Vector3(0, 0, -FACE - 0.24).sub(J('middle-finger-phalanx-proximal').clone().setX(0).setY(0));
  const base = J('thumb-phalanx-proximal');
  shift.x = 0.3 - base.x;
  shift.y = 0.1 - base.y;
  for (const p of joint.values()) p.add(shift);

  /** For every bone: how a point that moves with it ends up. */
  const pose = (bend: typeof CURL, thumb: number, fan: number) => {
    const move = new Map<string, THREE.Matrix4>();
    const chain = (names: readonly string[], turns: (i: number) => THREE.Quaternion | null) => {
      const q = new THREE.Quaternion();
      const at = J(names[0]).clone();
      names.forEach((name, i) => {
        if (i > 0) at.add(J(name).clone().sub(J(names[i - 1])).applyQuaternion(q));
        const t = turns(i);
        if (t) q.premultiply(t);
        move.set(name, new THREE.Matrix4().makeTranslation(at).multiply(new THREE.Matrix4().makeRotationFromQuaternion(q)).multiply(new THREE.Matrix4().makeTranslation(J(name).clone().negate())));
      });
    };
    const Z = new THREE.Vector3(0, 0, 1);
    for (const f of FINGERS) {
      const names = PARTS.map((p) => `${f}-${p}`);
      const dir = J(names[3]).clone().sub(J(names[1])).normalize();
      const axis = new THREE.Vector3().crossVectors(dir, Z).normalize(); // turning about it lifts the fingertip to +z
      chain(names, (i) => (i < 1 || i > 3 ? null : new THREE.Quaternion().setFromAxisAngle(axis, bend[f.split('-')[0] as keyof typeof CURL][i - 1] * DEG)));
    }
    const dir = J('thumb-tip').clone().sub(J('thumb-phalanx-proximal')).normalize();
    const over = new THREE.Quaternion().setFromAxisAngle(Z, fan * DEG);
    const axis = new THREE.Vector3().crossVectors(Z, dir).normalize().applyQuaternion(over);
    chain(THUMB, (i) => (i === 0 ? new THREE.Quaternion().setFromAxisAngle(axis, thumb * 0.6 * DEG).multiply(over) : i < 3 ? new THREE.Quaternion().setFromAxisAngle(axis, thumb * 0.2 * DEG) : null));
    return move;
  };
  /** How far past the phone's edge a joint is; negative is over the glass. */
  const edgeAt = (name: string, move: Map<string, THREE.Matrix4>) => {
    const p = J(name).clone().applyMatrix4(move.get(name)!);
    return p.x * Math.cos(TILT) + p.y * Math.sin(TILT);
  };
  const tipAt = (name: string, move: Map<string, THREE.Matrix4>) => J(name).clone().applyMatrix4(move.get(name)!).z;
  const solve = (more: (x: number) => boolean) => {
    let lo = -60, hi = 60;
    for (let n = 0; n < 18; n++) {
      const x = (lo + hi) / 2;
      if (more(x)) lo = x;
      else hi = x;
    }
    return lo;
  };
  // Curl the fingers until they press on the back of the phone, and lower the thumb on to the glass.
  const curl = structuredClone(CURL);
  for (const f of FINGERS) {
    const id = f.split('-')[0] as keyof typeof CURL;
    const settle = (part: string) => solve((x) => ((curl[id][0] = x), tipAt(`${f}-${part}`, pose(curl, 0, 20)) < -FACE - 0.0075 * S * o.plump));
    settle('tip');
    // A fingertip that comes out past the far edge hooks round it.
    const past = FAR + 0.02 - edgeAt(`${f}-phalanx-distal`, pose(curl, 0, 20));
    if (past > 0) {
      curl[id][2] = 18 + 50 * Math.min(1, past / 0.16);
      settle('phalanx-distal');
    }
  }
  let press = 0;
  let fan = 20;
  for (let n = 0; n < 4; n++) {
    fan = solve((x) => edgeAt('thumb-tip', pose(curl, press, x)) > -0.42);
    press = solve((x) => tipAt('thumb-tip', pose(curl, x, fan)) > FACE + 0.0085 * S * o.plump);
  }
  const closed = pose(curl, press, fan);
  const wide = structuredClone(curl);
  for (const k of Object.values(wide)) k[0] -= 14;
  const open = pose(wide, press - 26, fan - 14);

  // Gather the points: rest, closed and open places, plus knuckle creases, with the seams welded shut.
  const src = mesh.geometry;
  const P = src.attributes.position, JI = src.attributes.skinIndex, JW = src.attributes.skinWeight;
  const segs: [THREE.Vector3, THREE.Vector3][] = [];
  for (const f of FINGERS) for (let i = 1; i < 4; i++) segs.push([J(`${f}-${PARTS[i]}`), J(`${f}-${PARTS[i + 1]}`)]);
  for (let i = 1; i < 3; i++) segs.push([J(THUMB[i]), J(THUMB[i + 1])]);
  const line = new THREE.Line3();
  const near = new THREE.Vector3();
  const weld = new Map<string, number>();
  const id: number[] = [];
  let pts: number[] = [];
  const I = new THREE.Matrix4();
  for (let v = 0; v < P.count; v++) {
    const k = [P.getX(v), P.getY(v), P.getZ(v)].map((n) => Math.round(n * 20000)).join();
    const had = weld.get(k);
    if (had !== undefined) {
      id.push(had);
      continue;
    }
    weld.set(k, pts.length / 9);
    id.push(pts.length / 9);
    const rest = place(P.getX(v), P.getY(v), P.getZ(v)).add(shift);
    // Slimmer or fuller fingers, measured from the bone.
    let best = 9;
    const bone = new THREE.Vector3();
    for (const [a, b] of segs) {
      line.set(a, b).closestPointToPoint(rest, true, near);
      const d = near.distanceTo(rest);
      if (d < best) {
        best = d;
        bone.copy(near);
      }
    }
    const onFinger = THREE.MathUtils.smoothstep(0.34 - best, 0, 0.12);
    rest.lerp(bone, (1 - o.plump) * onFinger);
    rest.y = shift.y + (rest.y - shift.y) * (o.plump < 1 ? 0.94 : 1);
    pts.push(rest.x, rest.y, rest.z);
    for (const p of [closed, open]) {
      const sum = new THREE.Vector3();
      for (let w = 0; w < 4; w++) {
        const weight = JW.getComponent(v, w);
        if (weight) sum.addScaledVector(rest.clone().applyMatrix4(p.get(bones[JI.getComponent(v, w)]) ?? I), weight);
      }
      pts.push(sum.x, sum.y, sum.z);
    }
  }
  // The palm flattens against the back of the phone; only the thumb comes round to the front.
  const thumbBones = [0, 1, 2].map((i) => new THREE.Line3(J(THUMB[i]), J(THUMB[i + 1])));
  const palmBones = FINGERS.map((f) => new THREE.Line3(J(`${f}-metacarpal`), J(`${f}-phalanx-proximal`)));
  const rest = new THREE.Vector3();
  const gap = (l: THREE.Line3) => l.closestPointToPoint(rest, true, near).distanceTo(rest);
  for (let v = 0; v < pts.length; v += 9) {
    rest.set(pts[v], pts[v + 1], pts[v + 2]);
    const thumb = THREE.MathUtils.smoothstep(Math.min(...palmBones.map(gap)) - Math.min(...thumbBones.map(gap)), -0.02, 0.14);
    for (const k of [3, 6]) {
      const e = pts[v + k] * Math.cos(TILT) + pts[v + k + 1] * Math.sin(TILT);
      if (e < FAR) continue; // fingertips
      const flat = THREE.MathUtils.smoothstep(0.04 - e, 0, 0.16) * (1 - thumb);
      pts[v + k + 2] = Math.min(pts[v + k + 2], THREE.MathUtils.lerp(pts[v + k + 2], -FACE - 0.012, flat));
    }
  }
  let tri: number[] = [];
  const raw = src.index!;
  for (let t = 0; t < raw.count; t += 3) {
    const [a, b, c] = [id[raw.getX(t)], id[raw.getX(t + 1)], id[raw.getX(t + 2)]];
    if (a !== b && b !== c && a !== c) tri.push(a, c, b); // mirrored, so wound the other way
  }

  [pts, tri] = loop(pts, 9, tri);
  [pts, tri] = loop(pts, 9, tri);

  // Which finger each point belongs to.
  const who = new Int8Array(pts.length / 9);
  const pt = new THREE.Vector3();
  for (let v = 0; v < who.length; v++) {
    pt.set(pts[v * 9], pts[v * 9 + 1], pts[v * 9 + 2]);
    let best = 9;
    segs.forEach(([a, b], i) => {
      const d = line.set(a, b).closestPointToPoint(pt, true, near).distanceTo(pt);
      if (d < best) {
        best = d;
        who[v] = Math.floor(i / 3); // three bones a finger, then the thumb's
      }
    });
  }

  /** A spot on the back of a finger, found from the skin itself. [back] is how far in from its end. */
  const spot = (p: 1 | 2, ps: typeof closed, finger: number, from: string, to: string, back: number): Spot & { r: number } => {
    const a = J(from).clone().applyMatrix4(ps.get(from)!);
    const b = J(to).clone().applyMatrix4(ps.get(to)!);
    const x = a.clone().sub(b).normalize(); // towards the wrist
    const up = new THREE.Vector3(0, 0, 1).addScaledVector(x, -x.z).normalize();
    const side = new THREE.Vector3().crossVectors(up, x);
    const c = a.clone().lerp(b, 1);
    const d = new THREE.Vector3();
    const around: [number, number, number][] = [];
    for (let v = 0; v < pts.length; v += 9) {
      if (who[v / 9] !== finger) continue;
      d.set(pts[v + p * 3] - c.x, pts[v + p * 3 + 1] - c.y, pts[v + p * 3 + 2] - c.z);
      const q: [number, number, number] = [d.dot(x), d.dot(side), d.dot(up)];
      if (Math.abs(q[0]) < 0.4 && Math.hypot(q[1], q[2]) < 0.26) around.push(q);
    }
    const along = Math.min(...around.map((q) => q[0])) + back;
    const slice = around.filter((q) => Math.abs(q[0] - along) < 0.06);
    const lo = Math.min(...slice.map((q) => q[1])), hi = Math.max(...slice.map((q) => q[1]));
    const centre = (lo + hi) / 2;
    const top = Math.max(...slice.filter((q) => Math.abs(q[1] - centre) < 0.06).map((q) => q[2]));
    return {
      at: c.addScaledVector(x, along).addScaledVector(side, centre).addScaledVector(up, top),
      turn: new THREE.Quaternion().setFromRotationMatrix(new THREE.Matrix4().makeBasis(x, side, up)),
      r: (hi - lo) / 2,
    };
  };
  const { r, ...shut } = spot(1, closed, 4, 'thumb-phalanx-distal', 'thumb-tip', 0.009 * S);
  // The nail sits on this bone, so it opens with it.
  const TIP = 'thumb-phalanx-distal';
  const undo = open.get(TIP)!.clone().multiply(closed.get(TIP)!.clone().invert());
  const nail = {
    r,
    closed: shut,
    open: { at: shut.at.clone().applyMatrix4(undo), turn: new THREE.Quaternion().setFromRotationMatrix(undo).multiply(shut.turn) },
    skin: skinAround(pts, who, shut, r),
  };

  // The model is capped at the wrist. Take the cap off and carry the skin on, under the sleeve.
  const cutAt = 0.061 * S + shift.x;
  tri = tri.filter((_, i) => {
    const t = i - (i % 3);
    return !(pts[tri[t] * 9] > cutAt && pts[tri[t + 1] * 9] > cutAt && pts[tri[t + 2] * 9] > cutAt);
  });
  const dirs = new Map<string, [number, number]>();
  for (let t = 0; t < tri.length; t += 3)
    for (let e = 0; e < 3; e++) {
      const a = tri[t + e], b = tri[t + ((e + 1) % 3)];
      if (!dirs.delete(`${b},${a}`)) dirs.set(`${a},${b}`, [a, b]);
    }
  const open3 = [...dirs.values()].filter(([a]) => pts[a * 9] > cutAt - 0.3);
  const ids = [...new Set(open3.flat())];
  const mid = [0, 0];
  ids.forEach((v) => {
    mid[0] += pts[v * 9 + 1] / ids.length;
    mid[1] += pts[v * 9 + 2] / ids.length;
  });
  let last = new Map(ids.map((v) => [v, v]));
  for (let s = 1; s <= 12 && ids.length; s++) {
    const now = new Map<number, number>();
    for (const v of ids) {
      now.set(v, pts.length / 9);
      const x = pts[v * 9] + s * 0.12;
      const grow = 1 + s * 0.012;
      const y = mid[0] + (pts[v * 9 + 1] - mid[0]) * grow;
      const z = mid[1] + (pts[v * 9 + 2] - mid[1]) * grow;
      pts.push(x, y, z, x, y, z, x, y, z);
    }
    for (const [a, b] of open3) tri.push(last.get(b)!, last.get(a)!, now.get(a)!, last.get(b)!, now.get(a)!, now.get(b)!);
    last = now;
  }

  // How wide the wrist is, for what is worn on it.
  const wx = J('wrist').x + 0.12;
  const box = { y0: 9, y1: -9, z0: 9, z1: -9 };
  for (let v = 0; v < pts.length; v += 9)
    if (Math.abs(pts[v] - wx) < 0.12) {
      box.y0 = Math.min(box.y0, pts[v + 1]);
      box.y1 = Math.max(box.y1, pts[v + 1]);
      box.z0 = Math.min(box.z0, pts[v + 2]);
      box.z1 = Math.max(box.z1, pts[v + 2]);
    }

  const n = pts.length / 9;
  const take = (at: number) => {
    const a = new Float32Array(n * 3);
    for (let v = 0; v < n; v++) for (let k = 0; k < 3; k++) a[v * 3 + k] = pts[v * 9 + at + k];
    return new THREE.BufferAttribute(a, 3);
  };
  const geometry = new THREE.BufferGeometry();
  geometry.setIndex(tri);
  geometry.setAttribute('position', take(6));
  geometry.computeVertexNormals();
  geometry.setAttribute('openAt', geometry.attributes.position);
  geometry.setAttribute('openNormal', geometry.attributes.normal);
  geometry.deleteAttribute('normal');
  geometry.setAttribute('position', take(3));
  geometry.computeVertexNormals();
  geometry.setAttribute('rest', take(0));

  // x: how far along from the nearest finger joint · y: how strongly it creases · z: tendon · w: fingertip
  const marks = new Float32Array(n * 4);
  const joints = FINGERS.flatMap((f) => [2, 3].map((i) => ({ p: J(`${f}-${PARTS[i]}`), dir: J(`${f}-${PARTS[i + 1]}`).clone().sub(J(`${f}-${PARTS[i - 1]}`)).normalize() })));
  joints.push({ p: J('thumb-phalanx-distal'), dir: J('thumb-tip').clone().sub(J('thumb-phalanx-proximal')).normalize() });
  const cords = FINGERS.map((f) => new THREE.Line3(J(`${f}-metacarpal`), J(`${f}-phalanx-proximal`)));
  const tipsAt = [...FINGERS.map((f) => J(`${f}-tip`)), J('thumb-tip')];
  const v3 = new THREE.Vector3();
  for (let v = 0; v < n; v++) {
    v3.set(pts[v * 9], pts[v * 9 + 1], pts[v * 9 + 2]);
    let along = 1, crease = 0;
    for (const j of joints) {
      const d = v3.clone().sub(j.p);
      const s = d.dot(j.dir);
      const off = d.addScaledVector(j.dir, -s).length();
      if (off < 0.3 && Math.abs(s) < Math.abs(along)) {
        along = s;
        crease = 1;
      }
    }
    let cord = 9;
    for (const c of cords) {
      c.closestPointToPoint(v3, true, near);
      if (v3.z < near.z) cord = Math.min(cord, Math.hypot(v3.x - near.x, v3.y - near.y));
    }
    const tip = Math.min(...tipsAt.map((t) => t.distanceTo(v3)));
    marks.set([along, crease, Math.exp(-((cord / 0.07) ** 2)), Math.exp(-((tip / 0.26) ** 2))], v * 4);
  }
  // 1 on the thumb, whose back is towards you, fading to 0 on the palm.
  const thumbness = new Float32Array(n);
  for (let v = 0; v < n; v++) {
    v3.set(pts[v * 9], pts[v * 9 + 1], pts[v * 9 + 2]);
    const d = Math.min(...[0, 1, 2].map((i) => line.set(J(THUMB[i]), J(THUMB[i + 1])).closestPointToPoint(v3, true, near).distanceTo(v3) + (i === 0 ? 0.14 : 0)));
    const other = Math.min(...cords.map((c) => c.closestPointToPoint(v3, true, near).distanceTo(v3)));
    thumbness[v] = THREE.MathUtils.smoothstep(other - d, -0.05, 0.22);
  }
  geometry.setAttribute('thumbness', new THREE.BufferAttribute(thumbness, 1));
  // When each point joins in: its nearest finger's turn, blended across the webs between them.
  const turns = [...FINGERS.map((f) => ({ lag: LAG[f.split('-')[0] as keyof typeof CURL], bones: PARTS.slice(1).map((p, i) => new THREE.Line3(J(`${f}-${PARTS[i]}`), J(`${f}-${p}`))) })), { lag: LAG.thumb, bones: thumbBones }];
  const lag = new Float32Array(n);
  for (let v = 0; v < n; v++) {
    v3.set(pts[v * 9], pts[v * 9 + 1], pts[v * 9 + 2]);
    let sum = 0, all = 0;
    for (const t of turns) {
      const d = Math.min(...t.bones.map((l) => l.closestPointToPoint(v3, true, near).distanceTo(v3)));
      const weight = 1 / (d ** 6 + 1e-6);
      sum += t.lag * weight;
      all += weight;
    }
    lag[v] = sum / all;
  }
  geometry.setAttribute('lag', new THREE.BufferAttribute(lag, 1));
  geometry.setAttribute('marks', new THREE.BufferAttribute(marks, 4));

  return { geometry, nail, wrist: { x: wx, y: (box.y0 + box.y1) / 2, z: (box.z0 + box.z1) / 2, ry: (box.y1 - box.y0) / 2, rz: (box.z1 - box.z0) / 2 } };
}

/** Least squares: the smooth surface that best fits the top of the thumb around [at]. */
function skinAround(pts: number[], who: Int8Array, at: Spot, r: number): Skin {
  const back = at.turn.clone().invert();
  const p = new THREE.Vector3();
  const m = Array.from({ length: 6 }, () => new Array<number>(7).fill(0));
  for (let v = 0; v < who.length; v++) {
    if (who[v] !== 4) continue;
    p.set(pts[v * 9 + 3], pts[v * 9 + 4], pts[v * 9 + 5]).sub(at.at).applyQuaternion(back);
    if (Math.abs(p.x) > r * 1.1 || Math.abs(p.y) > r * 0.8 || p.z < -r * 0.8) continue;
    const row = [1, p.x, p.y, p.x * p.x, p.x * p.y, p.y * p.y, p.z];
    for (let i = 0; i < 6; i++) for (let j = 0; j < 7; j++) m[i][j] += row[i] * row[j];
  }
  for (let i = 0; i < 6; i++) {
    m[i][i] += 1e-7;
    for (let j = 0; j < 6; j++) {
      if (i === j) continue;
      const f = m[j][i] / m[i][i];
      for (let k = i; k < 7; k++) m[j][k] -= f * m[i][k];
    }
  }
  return m.map((row, i) => row[6] / row[i]);
}

/** A fingernail growing towards -x from its root, lying on [skin] and standing a little proud of it. */
export function nailShape(width: number, length: number, pointed: boolean, skin: Skin) {
  const g = new THREE.PlaneGeometry(1, 1, 36, 36);
  const p = g.attributes.position;
  const tint = new Float32Array(p.count * 3);
  const [a, b, c, d, e, f] = skin;
  for (let i = 0; i < p.count; i++) {
    const t = p.getX(i) + 0.5; // 0 at the root, 1 at the tip
    const s = p.getY(i) * 2;
    const root = Math.pow(Math.max(0, 1 - Math.pow(Math.max(0, 1 - t / 0.24), 2.4)), 1 / 2.4);
    const end = pointed ? Math.pow(Math.max(0, 1 - Math.pow(Math.max(0, (t - 0.45) / 0.55), 2.3)), 0.62) : Math.pow(Math.max(0, 1 - Math.pow(Math.max(0, (t - 0.74) / 0.26), 2.6)), 0.42);
    const w = (width / 2) * Math.max(0.02, root) * Math.max(0.02, end);
    const x = -(t - 0.5) * length;
    const y = -s * w;
    // Flatter than the thumb itself, tucked in at the sides and root, lifting off towards the tip.
    const on = a + b * x + c * y + d * x * x * 0.7 + e * x * y + f * y * y * 0.8;
    const proud = width * (0.085 * (1 - Math.pow(Math.abs(s), 5)) * Math.min(1, t / 0.14) + 0.05 * t * t) - 0.004;
    p.setXYZ(i, x, y, on + proud);
    // A pale half-moon at the root and a white edge, for a nail without polish.
    const moon = 1 - THREE.MathUtils.smoothstep(Math.hypot((t - 0.02) / 0.24, s / 0.72), 0.8, 1.05);
    const edge = THREE.MathUtils.smoothstep(t + 0.05 * s * s, 0.87, 0.91);
    const k = pointed ? 0 : Math.max(moon * 0.35, edge * 0.75);
    tint.set([1 + 0.15 * k, 1 + 0.5 * k, 1 + 0.62 * k], i * 3);
  }
  g.setAttribute('color', new THREE.BufferAttribute(tint, 3));
  g.computeVertexNormals();
  return g;
}

/* ───────────────────────── Skin ───────────────────────── */

export function skinMaterial(grip: { value: number }, look: { base: string; deep: string; pale: string; veins: number; grain: number }) {
  const m = new THREE.MeshPhysicalMaterial({ color: '#ffffff', roughness: 0.5, envMapIntensity: 0.5, specularIntensity: 0.6, sheen: 0.25, sheenRoughness: 0.6, sheenColor: new THREE.Color('#ff9d7a') });
  m.onBeforeCompile = (s) => {
    Object.assign(s.uniforms, {
      uGrip: grip,
      uBase: { value: new THREE.Color(look.base) },
      uDeep: { value: new THREE.Color(look.deep) },
      uPale: { value: new THREE.Color(look.pale) },
      uVeins: { value: look.veins },
      uGrain: { value: look.grain },
    });
    s.vertexShader =
      CLOSING +
      'attribute vec3 openAt;\nattribute vec3 openNormal;\nattribute vec3 rest;\nattribute vec4 marks;\nattribute float thumbness;\nvarying vec3 vRest;\nvarying vec4 vMarks;\nvarying float vBack;\n' +
      s.vertexShader
        .replace('#include <beginnormal_vertex>', 'vec3 objectNormal = normalize(mix(openNormal, normal, closing()));\nvBack = mix(-objectNormal.z, objectNormal.z, thumbness);')
        .replace('#include <begin_vertex>', 'vec3 transformed = mix(openAt, position, closing());\nvRest = rest;\nvMarks = marks;');
    s.fragmentShader =
      `uniform vec3 uBase; uniform vec3 uDeep; uniform vec3 uPale; uniform float uVeins; uniform float uGrain;
varying vec3 vRest; varying vec4 vMarks; varying float vBack;
float h31(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float vnoise(vec3 p) {
  vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
  return mix(mix(mix(h31(i), h31(i + vec3(1,0,0)), f.x), mix(h31(i + vec3(0,1,0)), h31(i + vec3(1,1,0)), f.x), f.y),
             mix(mix(h31(i + vec3(0,0,1)), h31(i + vec3(1,0,1)), f.x), mix(h31(i + vec3(0,1,1)), h31(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float groove(float s, float at, float w) { float d = (s - at) / w; return exp(-d * d); }
float creases(vec3 p, vec4 k) {
  float wob = (vnoise(p * vec3(5.0, 9.0, 9.0)) - 0.5) * 0.02;
  float s = k.x + wob;
  float back = smoothstep(-0.1, 0.5, vBack);
  return k.y * back * (groove(s, 0.0, 0.012) + 0.6 * groove(s, 0.04, 0.011) + 0.6 * groove(s, -0.04, 0.011)) * (0.35 + 0.65 * vnoise(p * vec3(3.0, 16.0, 16.0)));
}
float veins(vec3 p) {
  float n = vnoise(vec3(p.x * 1.5, p.y * 3.4, 3.0)) + 0.35 * vnoise(vec3(p.x * 3.5, p.y * 7.0, 9.0));
  return exp(-pow((n - 0.68) / 0.045, 2.0)) * smoothstep(0.3, 0.8, p.x) * smoothstep(0.2, 0.7, vBack);
}
// The lines of the palm: life, head and heart.
float seg(vec2 p, vec2 a, vec2 b) { vec2 d = b - a; return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)); }
float palmLines(vec3 p) {
  vec2 q = p.xy + (vec2(vnoise(p * 7.0), vnoise(p * 7.0 + 9.0)) - 0.5) * 0.06;
  float life = abs(length(q - vec2(0.42, 0.62)) - 0.55) + step(0.52, q.y) * 9.0 + step(1.0, q.x) * 9.0;
  float head = seg(q, vec2(-0.1, 0.36), vec2(0.5, -0.2));
  float heart = seg(q, vec2(-0.12, 0.02), vec2(0.18, -0.5));
  float wrist = min(abs(q.x - 1.0), abs(q.x - 1.1));
  float l = exp(-pow(life / 0.016, 2.0)) + 0.8 * exp(-pow(head / 0.014, 2.0)) + 0.8 * exp(-pow(heart / 0.014, 2.0)) + 0.5 * exp(-pow(wrist / 0.012, 2.0));
  return l * smoothstep(0.1, -0.5, vBack);
}
float relief(vec3 p, vec4 k) {
  float pores = vnoise(p * 55.0) * 0.6 + vnoise(p * 105.0) * 0.4;
  float lines = vnoise(vec3(p.x * 70.0, p.y * 18.0, p.z * 18.0));
  return uGrain * (pores * 0.0024 + lines * 0.0013 - creases(p, k) * 0.0045 + k.z * 0.014 * smoothstep(0.2, 0.8, vBack) - palmLines(p) * 0.008) + veins(p) * 0.006 * uVeins;
}
` +
      s.fragmentShader
        .replace(
          '#include <color_fragment>',
          `#include <color_fragment>
float blotch = vnoise(vRest * 4.0) * 0.6 + vnoise(vRest * 11.0) * 0.4;
vec3 tone = mix(uBase, uDeep, (blotch - 0.4) * 0.5 * uGrain);
tone = mix(tone, uPale, smoothstep(0.1, -0.7, vBack) * 0.75);
tone = mix(tone, uDeep, clamp(vMarks.w * 0.45 + vMarks.y * exp(-pow(vMarks.x / 0.13, 2.0)) * 0.4, 0.0, 0.8));
tone *= 1.0 - creases(vRest, vMarks) * 0.16 * uGrain;
tone = mix(tone, uDeep, clamp(palmLines(vRest), 0.0, 1.0) * 0.5 * uGrain);
tone = mix(tone, tone * vec3(0.86, 0.94, 1.0), veins(vRest) * 0.35 * uVeins);
tone *= 1.0 + 0.05 * uGrain * (vnoise(vRest * 60.0) - 0.5);
diffuseColor.rgb = tone;`,
        )
        .replace('#include <roughnessmap_fragment>', '#include <roughnessmap_fragment>\nroughnessFactor *= 1.0 + 0.35 * uGrain * (vnoise(vRest * 40.0) - 0.5);')
        .replace(
          '#include <normal_fragment_maps>',
          `#include <normal_fragment_maps>
{
  vec3 sx = dFdx(-vViewPosition), sy = dFdy(-vViewPosition);
  float r0 = relief(vRest, vMarks);
  float rx = relief(vRest + dFdx(vRest), vMarks + dFdx(vMarks)) - r0;
  float ry = relief(vRest + dFdy(vRest), vMarks + dFdy(vMarks)) - r0;
  vec3 c1 = cross(sy, normal), c2 = cross(normal, sx);
  float det = dot(sx, c1) * faceDirection;
  normal = normalize(abs(det) * normal - sign(det) * (rx * c1 + ry * c2));
}`,
        )
        .replace(
          '#include <opaque_fragment>',
          `float rimSkin = pow(1.0 - clamp(dot(normal, normalize(vViewPosition)), 0.0, 1.0), 2.2);
outgoingLight += tone * vec3(0.95, 0.3, 0.18) * rimSkin * 0.38;
#include <opaque_fragment>`,
        );
  };
  return m;
}

/** The dark patch the fingers leave on the glass. */
export function shadowMaterial(grip: { value: number }) {
  const m = new THREE.MeshBasicMaterial({ color: '#000', transparent: true, opacity: 0.42, depthWrite: true });
  m.onBeforeCompile = (s) => {
    s.uniforms.uGrip = grip;
    s.vertexShader =
      CLOSING +
      'attribute vec3 openAt;\nvarying vec3 vAt;\nvarying float vEdge;\nvarying float vAlong;\n' +
      s.vertexShader.replace('#include <begin_vertex>', `vec3 transformed = mix(openAt, position, closing());\nvAt = transformed;\nvEdge = transformed.x * ${Math.cos(TILT).toFixed(4)} + transformed.y * ${Math.sin(TILT).toFixed(4)};\nvAlong = transformed.y * ${Math.cos(TILT).toFixed(4)} - transformed.x * ${Math.sin(TILT).toFixed(4)} + ${(HOLD / GRIP).toFixed(4)};\ntransformed = vec3(transformed.x + 0.03, transformed.y - 0.1, ${(FACE + 0.009).toFixed(4)});`);
    s.fragmentShader = 'uniform float uGrip;\nvarying vec3 vAt;\nvarying float vEdge;\nvarying float vAlong;\n' + s.fragmentShader.replace('#include <opaque_fragment>', `if (vAt.z < 0.08) discard;\nvec2 face = abs(vec2(vEdge + ${(BODY.w / 2 / GRIP).toFixed(4)}, vAlong)) - vec2(${((BODY.w / 2 - BODY.r) / GRIP).toFixed(4)}, ${((BODY.h / 2 - BODY.r) / GRIP).toFixed(4)});\nif (length(max(face, 0.0)) + min(max(face.x, face.y), 0.0) > ${((BODY.r - 0.06) / GRIP).toFixed(4)}) discard;\ndiffuseColor.a *= clamp(uGrip, 0.0, 1.0) * smoothstep(0.0, -0.2, vEdge) * (1.0 - smoothstep(0.1, 0.45, vAt.z));\n#include <opaque_fragment>`);
  };
  m.depthFunc = THREE.LessDepth;
  return m;
}
