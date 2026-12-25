'use client';

import { useEffect, useMemo, useRef } from 'react';
import * as THREE from 'three';
import { Canvas, useFrame, useThree } from '@react-three/fiber';
import { Environment, Lightformer } from '@react-three/drei';
import { SCENE_SCREENS, director, upright } from '@/lib/director';
import { useDemo } from '@/lib/demo';
import { lerp, smooth, workHours } from '@/lib/money';
import { Painter } from '@/phone/painter';
import { drawQr } from '@/phone/screens';
import { BODY } from './body';
import { CoinStream } from './CoinStream';
import { Hand } from './Hand';
import { LiquidGold } from './LiquidGold';
import { SaveJar } from './SaveJar';
import { EDGE, GONE, IN, OUT, POUR, SAVE, across, advance, aside, carry, cut, dive, drop, flight, owlAt, phoneTurn, placeSpinner, pull, settle, wordsAt, wordsOff } from './flight';
import { clearWords, knockWords } from './knock';
import { Phone } from './Phone';
import { Owl } from './Owl';
import { SUN, coinKit } from './coin';
import { damp } from './math';

/* ───────────────────────── Choreography ───────────────────────── */

interface Pose { x: number; y: number; z: number; rx: number; ry: number; rz: number; s: number }
const P = (x: number, y: number, z: number, rx: number, ry: number, rz: number, s: number): Pose => ({ x, y, z, rx, ry, rz, s });

/** Phone and coin positions for each scene. One coin, five jobs: sun, change, clock, payment, turntable. */
function choreography(vw: number, vh: number) {
  if (vw / vh < 0.95) {
    const s = Math.min(0.66, vw / 4.4);
    // The hero's words take more of a short screen, so its phone and coin give them room.
    const h = Math.min(1, innerHeight / 830);
    return {
      phone: [
        P(0, -0.56 + (1 - h) * 1.3, 0, 0.04, -0.26, 0.05, s * h),
        P(-0.12, 1.06, 0, 0.04, -0.3, 0.03, s),
        P(-0.2, 1.06, 0, 0.04, 0.3, -0.02, s),
        P(-0.42, 1.06, 0, 0.04, 0.36, 0.02, s),
        P(-0.1, 1.12, 0, 0.08, -0.16, 0, s * 0.96),
      ],
      coin: [
        P(0, -0.2, -2.4, 0, 0, 0, Math.min(1.75, vw * 0.54) * h),
        P(vw * 0.36, 1.7, 0.6, 0, -0.4, 0, 0.26),
        P(vw * 0.27, 1.5, -1.4, 0, Math.PI - 0.35, 0, 0.78),
        P(0.1, 0.6, 0.9, 0, 0.3, 0, 0.15),
        P(-0.1, 1.12 - s * 2.1, 0, -1.3, 0, 0, s * 1.4),
      ],
      stand: P(vw * 0.31, 0.5, 0.7, -0.1, -0.35, 0, 0.48),
    };
  }
  const k = Math.min(1, vw / 10.3);
  return {
    phone: [
      P(0, -0.5, 0, 0.05, -0.3, 0.055, 1),
      P(vw * 0.2, -0.2, 0, 0.05, -0.42, 0.04, 1.04 * k),
      P(-vw * 0.2, -0.2, 0, 0.05, 0.42, -0.04, 1.04 * k),
      P(vw * 0.13, -0.2, 0, 0.03, 0.5, 0.03, 1 * k),
      P(-vw * 0.19, 0.06, 0, 0.05, 0.22, 0, 0.96 * k),
    ],
    coin: [
      P(0, 0.05, -2.6, 0, 0, 0, Math.min(2.62, vw * 0.25)),
      P(vw * 0.2 + 1.75 * k, 1.35, 0.4, 0, -0.35, 0, 0.5),
      P(-vw * 0.2 - 1.05 * k, 0.95, -1.5, 0, Math.PI + 0.3, 0, 1.4 * k),
      P(vw * 0.22, 0.4, 0.8, 0, 0.3, 0, 0.26),
      P(-vw * 0.19, 0.02 - 2.16 * k, 0, -1.4, 0, 0, 1.62 * k),
    ],
    stand: P(vw * 0.31, -0.75, 0.5, -0.08, -0.42, 0, 0.95 * k),
  };
}

const KEYS = ['x', 'y', 'z', 'rx', 'ry', 'rz', 's'] as const;
/** Pose at scroll position [p]: holds near each scene, travels between them. */
function at(poses: Pose[], p: number, out: Pose) {
  const i = Math.min(poses.length - 1, Math.max(0, Math.floor(p)));
  const j = Math.min(poses.length - 1, i + 1);
  const t = smooth(0.14, 0.86, p - i);
  for (const k of KEYS) out[k] = lerp(poses[i][k], poses[j][k], t);
  return out;
}

/** 1 at scene [i], fading to 0 halfway to its neighbours. */
const near = (i: number, p: number) => 1 - smooth(0.2, 0.55, Math.abs(p - i));

/** With the hand, the coin and the stand wait for the old words to be kicked away before they cross the screen. 1 = waiting. */
const waiting = () => (director.fx === 'hand' && !director.reduced && flight.k > 0 ? 1 - smooth(0.5, 0.8, flight.k) : 0);
/** The scroll position the coin and the stand go by. */
const propsAt = () => {
  const by = (scene: number) => scene + Math.min(0.14, Math.max(-0.14, director.p - scene));
  return swiping() ? by(flight.k < GONE ? flight.from : flight.to) : lerp(director.p, by(flight.from), waiting());
};
/** On an upright screen they leave and arrive along with the phone instead. */
const swiping = () => director.fx === 'hand' && !director.reduced && flight.k > 0 && upright();

/* ───────────────────────── Actors ───────────────────────── */

const phoneAt = new THREE.Vector3();
/** Where the owl stands on the phone. */
const FEET = new THREE.Vector3(0.42, BODY.h / 2 - 0.005, 0);

/** The phone, and the owl that sits on it. Between scenes the phone goes as coins and the owl flies. */
function Rig() {
  const group = useRef<THREE.Group>(null!);
  const spin = useRef<THREE.Group>(null!);
  const perch = useRef<THREE.Group>(null!);
  const turn = useRef<THREE.Group>(null!);
  const spinner = useRef<THREE.Mesh>(null!);
  const kit = useMemo(coinKit, []);
  const hop = useRef(0);
  const flap = useRef(0);
  const { viewport } = useThree();
  const c = useMemo(() => choreography(viewport.width, viewport.height), [viewport.width, viewport.height]);
  const born = useRef(-1);
  const side = useRef<'from' | 'to'>('from');
  const v = useMemo(
    () => ({
      near: new THREE.Object3D(),
      far: new THREE.Object3D(),
      start: new THREE.Object3D(),
      pose: P(0, 0, 0, 0, 0, 0, 1),
      heading: -1,
      shown: -1,
      opened: -1,
    }),
    [],
  );

  useEffect(
    () => () => {
      director.swaps = false;
      clearWords();
    },
    [],
  );

  useFrame((state, dtRaw) => {
    const dt = Math.min(dtRaw, 0.05);
    const g = group.current;
    const still = director.reduced;
    const t = state.clock.elapsedTime;
    const px = still ? 0 : state.pointer.x;
    const py = still ? 0 : state.pointer.y;
    const bob = still ? 0 : Math.sin(t * 1.1) * 0.045;
    /** Stands [o] exactly where [q] says, turned by [turn]. */
    const stand = (o: THREE.Object3D, q: Pose, turn = 0) => {
      o.position.set(q.x, q.y + bob, q.z);
      o.rotation.set(q.rx - py * 0.1, q.ry + px * 0.16 + turn, q.rz);
      o.scale.setScalar(q.s);
    };
    const settleInto = (o: THREE.Object3D, rate: number) => {
      g.position.set(damp(g.position.x, o.position.x, rate, dt), damp(g.position.y, o.position.y, rate, dt), damp(g.position.z, o.position.z, rate, dt));
      g.rotation.set(damp(g.rotation.x, o.rotation.x, rate, dt), damp(g.rotation.y, o.rotation.y, rate, dt), damp(g.rotation.z, o.rotation.z, rate, dt));
      g.scale.setScalar(damp(g.scale.x, o.scale.x, rate, dt));
    };
    const copy = (to: THREE.Object3D, from: THREE.Object3D) => {
      to.position.copy(from.position);
      to.rotation.copy(from.rotation);
      to.scale.copy(from.scale);
    };

    if (born.current < 0) {
      // First frame: start below the fold and rise into place.
      born.current = t;
      settle(Math.round(director.p));
      stand(g, c.phone[flight.from], still ? 0 : -1.4);
      if (!still) {
        g.position.y -= 5;
        g.rotation.x = 0.5;
      }
    }
    const { fx } = director;
    turn.current.position.set(0, 0, 0);
    turn.current.rotation.set(0, 0, 0);
    turn.current.scale.setScalar(1);
    spinner.current.visible = false;
    const rate = t - born.current < 1.8 ? 3.2 : 6.5;

    if (still) {
      // No fireworks: glide, as calmly as possible.
      settle(Math.round(director.p));
      stand(v.near, at(c.phone, director.p, v.pose));
      settleInto(v.near, rate);
      copy(perch.current, g);
      flap.current = 0;
      director.swaps = false;
      clearWords();
    } else {
      advance(director.p, dt);
      const { k, from, to } = flight;
      const swipe = fx === 'hand' && upright();
      const dir = swipe ? across() : Math.sign(c.phone[to].x - c.phone[from].x) || (to > from ? 1 : -1);
      // The phone opens the next screen while nobody can see it.
      director.swaps = swipe;
      const opened = swipe ? (k > 0.42 ? to : from) : -1;
      if (opened >= 0 && v.opened >= 0 && opened !== v.opened) useDemo.getState().go(SCENE_SCREENS[opened]);
      v.opened = opened;
      // It winds up as it goes, and unwinds as it arrives.
      const wind = fx === 'shower' ? dir * 0.45 : 0;
      stand(v.near, c.phone[from], wind * smooth(0, 0.5, k));
      if (v.heading !== to && k < 0.06) Object.assign(v.pose, c.phone[to]);
      v.heading = to;
      for (const key of KEYS) v.pose[key] = damp(v.pose[key], c.phone[to][key], 9, dt);
      stand(v.far, v.pose, -wind * (1 - smooth(0.5, 1, k)));

      const now = k < 0.5 ? 'from' : 'to';
      if (now !== side.current) {
        // Nobody can see the phone at the halfway point, so this is when it moves.
        if (k > 0) {
          if (now === 'to') copy(v.start, g);
          copy(g, now === 'to' ? v.far : v.start);
        }
        side.current = now;
      }
      settleInto(now === 'from' ? v.near : v.far, rate);

      // Tell the coins where they are leaving from and landing.
      g.updateMatrixWorld();
      const there = now === 'from' ? v.far : v.start;
      there.updateMatrix();
      (now === 'from' ? flight.a : flight.b).copy(spin.current.matrixWorld);
      (now === 'from' ? flight.b : flight.a).copy(there.matrix).multiply(spin.current.matrix);

      // The owl takes the scenic route.
      const A = now === 'from' ? g : v.start;
      const B = now === 'from' ? v.far : g;
      const e = k > 0 ? owlAt() : 0;
      const arc = Math.sin(Math.PI * e);
      const o = perch.current;
      o.position.lerpVectors(A.position, B.position, e);
      o.position.y -= arc * 0.45;
      o.position.z += arc * 1.9;
      o.rotation.set(lerp(A.rotation.x, B.rotation.x, e), lerp(A.rotation.y, B.rotation.y, e), lerp(A.rotation.z, B.rotation.z, e) - dir * arc * 0.28);
      o.scale.setScalar(lerp(A.scale.x, B.scale.x, e));
      flap.current = arc;

      if (fx === 'carry' && k > 0) flap.current = carry(turn.current, g, o, FEET, A, B, dir);
      if (fx === 'dive' && k > 0) flap.current = dive(turn.current, g, o, A, B, state.viewport.aspect);
      if (fx === 'hand' && k > 0) flap.current = pull(turn.current, g, o, FEET, A, B, dir, state.viewport.width / 2);
      if (fx === 'hand') knockWords(state.camera as THREE.PerspectiveCamera, state.gl.domElement, dir);
      else clearWords();
      if (fx === 'drop' && k > 0) flap.current = drop(turn.current, g, o, A, B, dir);
      if (fx === 'spin' && k > 0) {
        turn.current.rotation.y = phoneTurn(g, dir);
        placeSpinner(spinner.current, A, B, dir);
      }

      if (k !== v.shown) {
        v.shown = k;
        director.scenes.forEach((s, i) => {
          s.style.setProperty('--lit', wordsAt(i).toFixed(3));
          s.style.setProperty('--off', wordsOff(i).toFixed(4));
        });
      }
    }
    if (still || fx === 'carry' || fx === 'dive' || fx === 'drop' || fx === 'hand') g.visible = true;
    else if (fx === 'save') g.visible = flight.k < SAVE.out + 0.01 || flight.k > SAVE.in;
    else if (fx === 'liquid') g.visible = flight.k < POUR.out || flight.k > POUR.in;
    else if (fx === 'spin') g.visible = flight.k <= EDGE || flight.k >= 1 - EDGE;
    else g.visible = flight.k < OUT + 0.01 || flight.k > IN;
    g.updateMatrixWorld();
    cut(spin.current.matrixWorld);
    phoneAt.copy(g.position);
  });

  return (
    <>
      <group ref={group}>
        <group ref={turn}>
          <Phone hopRef={hop} spinRef={spin} />
        </group>
      </group>
      <mesh ref={spinner} geometry={kit.geometry} material={kit.loose} visible={false} raycast={() => null} />
      <group ref={perch}>
        <Owl position={[FEET.x, FEET.y, FEET.z]} hopRef={hop} flyRef={flap} />
      </group>
    </>
  );
}

function Coin() {
  const outer = useRef<THREE.Group>(null!);
  const dial = useRef<THREE.Mesh>(null!);
  const hour = useRef<THREE.Group>(null!);
  const minute = useRef<THREE.Group>(null!);
  const kit = useMemo(coinKit, []);
  const { viewport } = useThree();
  const c = useMemo(() => choreography(viewport.width, viewport.height), [viewport.width, viewport.height]);
  const goal = useMemo(() => P(0, 0, 0, 0, 0, 0, 1), []);
  const cur = useMemo(() => ({ ...P(0, -3, -2.6, 0.4, 0, 0, 0.4) }), []);
  const hands = useRef(0);
  const arrived = useRef(false);

  useFrame((state, dtRaw) => {
    const dt = Math.min(dtRaw, 0.05);
    const t = state.clock.elapsedTime;
    const still = director.reduced;
    const waits = swiping() ? +(flight.k < GONE) : waiting();
    const arrives = swiping() && flight.k >= GONE;
    const p = propsAt();
    at(c.coin, p, goal);
    // Behind the hero it draws in a little, so it does not cover the words.
    if (flight.from === 0) goal.s *= 1 - 0.22 * waits;

    // Scene 1: spins like loose change. Scene 3: hops from the phone to the stand.
    const w1 = near(1, p);
    const w3 = near(3, p);
    if (!still) {
      goal.ry += Math.sin(t * 1.6) * 1.1 * w1;
      goal.y += Math.sin(t * 1.3) * 0.12 * w1;
    }
    if (w3 > 0.01) {
      const ph = c.phone[3];
      const k = still ? 0.5 : (t % 2.6) / 2.6;
      const e = smooth(0.15, 0.75, k);
      const x = lerp(ph.x + 0.3, c.stand.x, e);
      const y = lerp(ph.y + 0.3, c.stand.y + 0.2, e) + Math.sin(e * Math.PI) * 0.9;
      const z = lerp(0.6, 0.9, e);
      goal.x = lerp(goal.x, x, w3);
      goal.y = lerp(goal.y, y, w3);
      goal.z = lerp(goal.z, z, w3);
      goal.ry += e * Math.PI * 2 * w3;
      goal.s *= lerp(1, Math.max(0.001, Math.min(1, k * 8, (0.94 - k) * 8)), w3);
    }
    const rate = w3 > 0.6 ? 16 : t < 2 ? 2.6 : 6;
    // Out of sight, it can go straight to its next place.
    const jump = arrives && !arrived.current;
    arrived.current = arrives;
    for (const k of KEYS) cur[k] = jump ? goal[k] : damp(cur[k], goal[k], rate, dt);
    const px = still ? 0 : state.pointer.x;
    const py = still ? 0 : state.pointer.y;
    const w0 = near(0, p);
    outer.current.position.set(cur.x + aside() * (viewport.width + 1.5) + px * 0.12 * w0, cur.y + py * 0.08 * w0, cur.z);
    outer.current.rotation.set(cur.rx - py * 0.16 * w0, cur.ry + px * 0.22 * w0, cur.rz);
    outer.current.scale.setScalar(Math.max(0.0001, cur.s));
    // It only turns while it is the sun or the turntable; otherwise ₹ sits upright.
    const turning = still ? 0 : Math.max(w0, near(4, p));
    const spun = dial.current.rotation;
    if (turning > 0.5) spun.z -= dt * 0.09;
    else spun.z = damp(spun.z, Math.round(spun.z / (Math.PI * 2)) * Math.PI * 2, 4, dt);

    // The clock side: hands wind forward by the hours the price costs.
    const { price, income } = useDemo.getState();
    hands.current = damp(hands.current, workHours(price, income), 5, dt);
    hour.current.rotation.z = (hands.current / 12) * Math.PI * 2;
    minute.current.rotation.z = hands.current * Math.PI * 2;
  });

  return (
    <group ref={outer}>
      <mesh ref={dial} geometry={kit.geometry} material={kit.materials} />
      <group position={[0, 0, -0.09]}>
        {[
          [hour, 0.44, 0.058],
          [minute, 0.66, 0.036],
        ].map(([r, len, w], i) => (
          <group key={i} ref={r as React.RefObject<THREE.Group>} position={[0, 0, -0.012 * i]}>
            <mesh position={[0, (len as number) / 2 - 0.06, 0]}>
              <boxGeometry args={[w as number, len as number, 0.02]} />
              <meshStandardMaterial color="#1C1D20" roughness={0.5} />
            </mesh>
          </group>
        ))}
        <mesh rotation={[Math.PI / 2, 0, 0]}>
          <cylinderGeometry args={[0.06, 0.06, 0.06, 28]} />
          <meshStandardMaterial color="#1C1D20" roughness={0.5} />
        </mesh>
      </group>
    </group>
  );
}

/** The tea stall's QR stand, for the Scan & Pay scene. */
function Stand() {
  const group = useRef<THREE.Group>(null!);
  const line = useRef<THREE.Mesh>(null!);
  const { viewport } = useThree();
  const pose = useMemo(() => choreography(viewport.width, viewport.height).stand, [viewport.width, viewport.height]);
  const k = useRef(0);
  const arrived = useRef(false);

  const tex = useMemo(() => {
    const cv = document.createElement('canvas');
    cv.width = 640;
    cv.height = 840;
    const font = getComputedStyle(document.documentElement).getPropertyValue('--font-anek').trim() || 'system-ui';
    const p = new Painter(cv.getContext('2d')!, font);
    p.ctx.fillStyle = '#F2F4F1';
    p.ctx.fillRect(0, 0, 640, 840);
    p.ctx.fillStyle = SUN;
    p.ctx.fillRect(0, 0, 640, 150);
    p.text('Ganesh Tea Stall', 320, 96, { size: 62, weight: 800, color: '#1C1D20', align: 'center', ls: -1 });
    drawQr(p, 92, 212, 456, '#1C1D20');
    p.text('Scan with any UPI app', 320, 752, { size: 40, weight: 600, color: '#1C1D20', align: 'center' });
    const t = new THREE.CanvasTexture(cv);
    t.colorSpace = THREE.SRGBColorSpace;
    t.anisotropy = 8;
    return t;
  }, []);

  useFrame((state, dtRaw) => {
    const dt = Math.min(dtRaw, 0.05);
    const t = state.clock.elapsedTime;
    const arrives = swiping() && flight.k >= GONE;
    k.current = arrives && !arrived.current ? near(3, propsAt()) : damp(k.current, near(3, propsAt()), 8, dt);
    arrived.current = arrives;
    const g = group.current;
    g.visible = k.current > 0.01;
    g.position.set(pose.x + aside() * (viewport.width + 1.5), pose.y - (1 - k.current) * 2.4 + (director.reduced ? 0 : Math.sin(t * 1.2) * 0.03), pose.z);
    g.rotation.set(pose.rx, pose.ry + (director.reduced ? 0 : Math.sin(t * 0.8) * 0.05), pose.rz);
    g.scale.setScalar(pose.s * k.current);
    line.current.position.y = 0.02 + Math.sin(t * 2) * 0.48;
  });

  return (
    <group ref={group}>
      <mesh>
        <boxGeometry args={[1.5, 1.97, 0.09]} />
        <meshStandardMaterial color="#d8dad6" roughness={0.6} />
      </mesh>
      <mesh position={[0, 0, 0.047]}>
        <planeGeometry args={[1.5, 1.97]} />
        <meshStandardMaterial map={tex} roughness={0.55} />
      </mesh>
      <mesh ref={line} position={[0, 0, 0.06]}>
        <planeGeometry args={[1.2, 0.022]} />
        <meshBasicMaterial color={SUN} toneMapped={false} transparent opacity={0.95} />
      </mesh>
      <mesh position={[0, -1.03, 0.06]}>
        <boxGeometry args={[1.7, 0.12, 0.62]} />
        <meshStandardMaterial color="#2b2c31" roughness={0.5} metalness={0.4} />
      </mesh>
    </group>
  );
}

/** Loose change that jumps out of the phone whenever something is spent. */
function Change() {
  const N = 12;
  const kit = useMemo(coinKit, []);
  const refs = useRef<(THREE.Mesh | null)[]>([]);
  const coins = useMemo(
    () => Array.from({ length: N }, () => ({ v: new THREE.Vector3(), w: new THREE.Vector3(), life: 9 })),
    [],
  );

  useEffect(
    () =>
      useDemo.subscribe((s, prev) => {
        if (!s.burst || s.burst.id === prev.burst?.id || director.reduced) return;
        const n = s.burst.amount < 100 ? 5 : s.burst.amount < 1000 ? 8 : N;
        coins.slice(0, n).forEach((c, i) => {
          const a = Math.random() * Math.PI * 2;
          refs.current[i]?.position.set(phoneAt.x + Math.cos(a) * 0.2, phoneAt.y + 0.2, 0.3);
          c.v.set(Math.cos(a) * (1.2 + Math.random() * 1.7), 2.6 + Math.random() * 2.6, 1.6 + Math.random() * 2);
          c.w.set(Math.random() * 12 - 6, Math.random() * 14 - 7, Math.random() * 6);
          c.life = -i * 0.05;
        });
      }),
    [coins],
  );

  useFrame((_, dtRaw) => {
    const dt = Math.min(dtRaw, 0.05);
    coins.forEach((c, i) => {
      const m = refs.current[i];
      if (!m) return;
      c.life += dt;
      m.visible = c.life > 0 && c.life < 1.7;
      if (!m.visible) return;
      c.v.y -= 9.5 * dt;
      m.position.addScaledVector(c.v, dt);
      m.rotation.x += c.w.x * dt;
      m.rotation.y += c.w.y * dt;
      m.scale.setScalar(0.17 * Math.min(1, c.life * 7, (1.7 - c.life) * 4));
    });
  });

  return coins.map((_, i) => (
    <mesh key={i} ref={(m) => void (refs.current[i] = m)} geometry={kit.geometry} material={kit.loose} visible={false} />
  ));
}

/** Maps the pointer onto the canvas even while it scrolls away. */
function PointerFix() {
  const setEvents = useThree((s) => s.setEvents);
  useEffect(() => {
    setEvents({
      compute: (e, state) => {
        const r = state.gl.domElement.getBoundingClientRect();
        state.pointer.set(((e.clientX - r.left) / r.width) * 2 - 1, -((e.clientY - r.top) / r.height) * 2 + 1);
        state.raycaster.setFromCamera(state.pointer, state.camera);
      },
    });
  }, [setEvents]);
  return null;
}

/** A soft studio made of light panels, so nothing has to be downloaded. */
export function Studio() {
  return (
    <>
      <ambientLight intensity={0.85} />
      <directionalLight position={[4, 6, 7]} intensity={1.5} />
      <directionalLight position={[-6, 2, 3]} intensity={0.5} />
      <Environment resolution={256} frames={1}>
        <color attach="background" args={['#2a2b2f']} />
        <Lightformer form="rect" intensity={3.2} position={[0, 6, 3]} scale={[9, 3, 1]} target={[0, 0, 0]} />
        <Lightformer form="rect" intensity={2.4} position={[-6, 1, 3]} scale={[1.2, 8, 1]} target={[0, 0, 0]} />
        <Lightformer form="rect" intensity={2.2} position={[6, 0, 2]} scale={[1.6, 8, 1]} target={[0, 0, 0]} />
        <Lightformer form="rect" intensity={1.1} position={[2, 2, 9]} scale={[5, 4, 1]} target={[0, 0, 0]} />
        <Lightformer form="circle" intensity={1.6} position={[0, -1, -6]} scale={5} target={[0, 0, 0]} />
      </Environment>
    </>
  );
}

export default function StageScene({
  source,
  active,
  onReady,
}: {
  source: React.RefObject<HTMLElement | null>;
  active: boolean;
  onReady: () => void;
}) {
  return (
    <Canvas
      className="stage-gl"
      eventSource={source as React.RefObject<HTMLElement>}
      eventPrefix="client"
      frameloop={active ? 'always' : 'never'}
      flat
      dpr={[1, 1.8]}
      camera={{ position: [0, 0, 12], fov: 30, near: 1, far: 40 }}
      gl={{ antialias: true, alpha: true, powerPreference: 'high-performance' }}
      onCreated={onReady}
    >
      <PointerFix />
      <Studio />
      <Coin />
      <Rig />
      <SaveJar />
      <Hand />
      <CoinStream />
      <LiquidGold />
      <Stand />
      <Change />
    </Canvas>
  );
}
