'use client';

import { useMemo, useRef } from 'react';
import * as THREE from 'three';
import { useFrame, type ThreeEvent } from '@react-three/fiber';
import { director } from '@/lib/director';
import { damp } from './math';
import { SUN } from './coin';
import { LINES, useOwl } from './owl-store';

const CLOUD = '#F2F4F1';
const INK = '#1C1D20';
/** World units per unit of the 100×100 logo the owl is modelled on. */
const U = 0.0096;

const flight = new THREE.CatmullRomCurve3(
  [
    [0, 0, 0],
    [0.9, 0.35, 0.7],
    [1.7, -0.9, 1.5],
    [1.0, -2.6, 2.0],
    [-1.0, -2.4, 2.0],
    [-1.9, -0.8, 1.4],
    [-1.0, 0.45, 0.6],
    [0, 0, 0],
  ].map(([x, y, z]) => new THREE.Vector3(x, y, z)),
);
const FLY_S = 3.2;

function chestTexture() {
  const cv = document.createElement('canvas');
  cv.width = cv.height = 512;
  const c = cv.getContext('2d')!;
  c.fillStyle = INK;
  c.font = '900 210px Inter, system-ui, sans-serif';
  c.textAlign = 'center';
  c.textBaseline = 'middle';
  c.fillText('₹', 256, 262);
  c.strokeStyle = INK;
  c.lineWidth = 15;
  c.lineJoin = c.lineCap = 'round';
  for (const s of [-1, 1])
    for (const [dx, y] of [[150, 210], [174, 300]]) {
      const x = 256 + s * dx;
      c.beginPath();
      c.moveTo(x - 26, y);
      c.lineTo(x, y + 24);
      c.lineTo(x + 26, y);
      c.stroke();
    }
  const t = new THREE.CanvasTexture(cv);
  t.colorSpace = THREE.SRGBColorSpace;
  t.anisotropy = 8;
  return t;
}

/** Puts a child on the surface of a sphere of radius [r], facing outwards. */
function onSphere(r: number, yaw: number, pitch: number) {
  const dir = new THREE.Vector3(Math.sin(yaw) * Math.cos(pitch), Math.sin(pitch), Math.cos(yaw) * Math.cos(pitch));
  const q = new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 0, 1), dir);
  return { position: dir.multiplyScalar(r), quaternion: q };
}

/** The app's owl in 3D. Origin is at its feet. Watches the cursor; poke it and it flies. */
export function Owl(props: { position?: [number, number, number]; hopRef?: React.RefObject<number>; flyRef?: React.RefObject<number> }) {
  const root = useRef<THREE.Group>(null!);
  const body = useRef<THREE.Group>(null!);
  const tassel = useRef<THREE.Group>(null!);
  const wings = useRef<(THREE.Group | null)[]>([]);
  const pupils = useRef<(THREE.Group | null)[]>([]);
  const lids = useRef<(THREE.Mesh | null)[]>([]);
  const fly = useRef(-1);
  const tmp = useMemo(() => new THREE.Vector3(), []);

  const m = useMemo(
    () => ({
      white: new THREE.MeshStandardMaterial({ color: CLOUD, roughness: 0.62 }),
      ink: new THREE.MeshStandardMaterial({ color: INK, roughness: 0.5 }),
      pupil: new THREE.MeshStandardMaterial({ color: '#0b0b0c', roughness: 0.15 }),
      shine: new THREE.MeshBasicMaterial({ color: '#ffffff', toneMapped: false }),
      sun: new THREE.MeshStandardMaterial({ color: SUN, roughness: 0.45 }),
      cap: new THREE.MeshStandardMaterial({ color: '#2b2c31', roughness: 0.7 }),
      chest: new THREE.MeshStandardMaterial({ map: chestTexture(), transparent: true, roughness: 0.6, polygonOffset: true, polygonOffsetFactor: -2 }),
    }),
    [],
  );
  const board = useMemo(() => new THREE.BoxGeometry(42, 2.6, 42), []);
  const eyes = useMemo(() => [-1, 1].map((s) => onSphere(26.2, s * 0.4, 0.17)), []);

  const poke = (e: ThreeEvent<MouseEvent>) => {
    if ((e.nativeEvent.target as Element).closest?.('a,button,input')) return;
    e.stopPropagation();
    if (fly.current >= 0) return;
    fly.current = 0;
    const s = useOwl.getState();
    s.poke();
    s.say(null);
  };

  useFrame((state, dtRaw) => {
    const dt = Math.min(dtRaw, 0.05);
    const t = state.clock.elapsedTime;
    const still = director.reduced;
    const px = state.pointer.x;
    const py = state.pointer.y;

    // Where is the cursor, relative to the owl?
    body.current.getWorldPosition(tmp).project(state.camera);
    const lx = THREE.MathUtils.clamp((px - tmp.x) * 1.6, -1, 1);
    const ly = THREE.MathUtils.clamp((py - tmp.y) * 1.6, -1, 1);

    let x = 0, y = 0, z = 0, bank = 0, flap = 0;
    if (fly.current >= 0) {
      fly.current += dt / (still ? 0.8 : FLY_S);
      if (fly.current >= 1) {
        fly.current = -1;
        const s = useOwl.getState();
        s.say(LINES[(s.pokes - 1) % LINES.length]);
      } else if (!still) {
        const k = fly.current;
        const e = k * k * (3 - 2 * k);
        const p = flight.getPoint(e);
        const ahead = flight.getPoint(Math.min(1, e + 0.015));
        [x, y, z] = [p.x, p.y, p.z];
        bank = THREE.MathUtils.clamp((ahead.x - p.x) * -9, -0.6, 0.6);
        const landing = THREE.MathUtils.clamp((k - 0.86) / 0.14, 0, 1);
        flap = (0.95 + 0.75 * Math.sin(t * 34)) * (1 - landing);
      }
    }
    const hop = props.hopRef?.current ?? 0;
    y += hop;
    const lift = Math.max(hop, (props.flyRef?.current ?? 0) * 0.5);
    flap = Math.max(flap, Math.min(1.1, lift * 4) * (0.8 + 0.4 * Math.sin(t * 34)));

    const bob = still || fly.current >= 0 ? 0 : Math.sin(t * 1.7) * 0.6;
    root.current.position.set(x, y, z);
    root.current.rotation.z = damp(root.current.rotation.z, bank, 8, dt);
    body.current.rotation.y = damp(body.current.rotation.y, lx * 0.5, 5, dt);
    body.current.rotation.x = damp(body.current.rotation.x, -ly * 0.22, 5, dt);
    body.current.position.y = 28.5 + bob;
    tassel.current.rotation.z = damp(tassel.current.rotation.z, -lx * 0.28 - bank * 1.2 + Math.sin(t * 2.1) * 0.06, 4, dt);
    wings.current.forEach((w, i) => w && (w.rotation.z = (i ? 1 : -1) * flap));
    pupils.current.forEach((p) => {
      if (!p) return;
      p.position.x = damp(p.position.x, lx * 2.5, 10, dt);
      p.position.y = damp(p.position.y, ly * 2.2, 10, dt);
    });
    const c = t % 4.2;
    const blink = c < 0.16 ? Math.sin((c / 0.16) * Math.PI) : 0;
    lids.current.forEach((l) => l && (l.scale.y = Math.max(0.001, blink * 8)));

    // Keep the speech bubble over its head.
    const el = useOwl.getState().el;
    if (el) {
      root.current.getWorldPosition(tmp);
      tmp.x += 0.34;
      tmp.y += 0.5;
      tmp.project(state.camera);
      el.style.transform = `translate(${((tmp.x + 1) / 2) * state.size.width}px, ${((1 - tmp.y) / 2) * state.size.height}px)`;
    }
  });

  return (
    <group position={props.position}>
      <group
        ref={root}
        onClick={poke}
        onPointerOver={(e) => {
          e.stopPropagation();
          document.body.style.cursor = 'pointer';
        }}
        onPointerOut={() => (document.body.style.cursor = '')}
      >
        <group scale={U}>
          {[-1, 1].map((s) => (
            <mesh key={s} position={[s * 8, 1.6, 6]} scale={[4.4, 1.9, 6]} material={m.sun}>
              <sphereGeometry args={[1, 20, 14]} />
            </mesh>
          ))}
          <group ref={body} position={[0, 28.5, 0]}>
            <mesh material={m.white}>
              <sphereGeometry args={[26.6, 56, 40]} />
            </mesh>
            {/* ₹ and feathers, wrapped onto the chest */}
            <mesh material={m.chest}>
              <sphereGeometry args={[26.75, 32, 24, Math.PI / 2 - 0.55, 1.1, Math.PI / 2 + 0.2, 0.86]} />
            </mesh>
            {eyes.map((e, i) => (
              <group key={i} position={e.position} quaternion={e.quaternion}>
                <mesh material={m.ink} scale={[9.6, 9.6, 2.6]}>
                  <sphereGeometry args={[1, 36, 20]} />
                </mesh>
                <mesh material={m.white} position={[0, 0, 1.1]} scale={[7.7, 7.7, 2.3]}>
                  <sphereGeometry args={[1, 36, 20]} />
                </mesh>
                <group position={[0, 0, 2.3]}>
                  <group ref={(g) => void (pupils.current[i] = g)}>
                    <mesh material={m.pupil} scale={[4.7, 4.7, 1.6]}>
                      <sphereGeometry args={[1, 28, 18]} />
                    </mesh>
                    <mesh material={m.shine} position={[1.6, 1.9, 1.5]} scale={[1.5, 1.5, 0.5]}>
                      <sphereGeometry args={[1, 14, 10]} />
                    </mesh>
                  </group>
                </group>
                <mesh ref={(l) => void (lids.current[i] = l)} material={m.white} position={[0, 0, 2.6]} scale={[8, 0.001, 2.6]}>
                  <sphereGeometry args={[1, 28, 18]} />
                </mesh>
              </group>
            ))}
            <mesh material={m.sun} position={[0, -2.6, 27]} rotation={[Math.PI / 2 + 0.5, 0, 0]} scale={[2.6, 5.4, 2.2]}>
              <coneGeometry args={[1, 1, 20]} />
            </mesh>
            {[-1, 1].map((s, i) => (
              <group key={s} position={[s * 23, 7, 0]} ref={(g) => void (wings.current[i] = g)}>
                <mesh material={m.white} position={[s * 4.2, -12, 0]} rotation={[0, 0, s * 0.16]} scale={[4.6, 14.6, 10]}>
                  <sphereGeometry args={[1, 28, 20]} />
                </mesh>
              </group>
            ))}
            {/* Graduation cap */}
            <group position={[0, 21.5, 0]} rotation={[0.1, 0, 0]}>
              <mesh material={m.cap} position={[0, 2.6, 0]}>
                <cylinderGeometry args={[14.2, 16.6, 9, 40]} />
              </mesh>
              <mesh material={m.cap} position={[0, 8, 0]} rotation={[0, Math.PI / 4, 0]} geometry={board} />
              <mesh material={m.sun} position={[0, 9.6, 0]}>
                <sphereGeometry args={[2, 16, 12]} />
              </mesh>
              <mesh material={m.sun} position={[11.5, 9.5, 4]} rotation={[0, -0.34, Math.PI / 2]}>
                <cylinderGeometry args={[0.6, 0.6, 24, 8]} />
              </mesh>
              <group ref={tassel} position={[23, 9.4, 8]}>
                <mesh material={m.sun} position={[0, -6.5, 0]}>
                  <cylinderGeometry args={[0.7, 0.7, 13, 8]} />
                </mesh>
                <mesh material={m.sun} position={[0, -15, 0]}>
                  <coneGeometry args={[2.8, 6.5, 16]} />
                </mesh>
              </group>
            </group>
          </group>
        </group>
      </group>
    </group>
  );
}
