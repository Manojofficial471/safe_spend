'use client';

import { useEffect, useMemo, useRef } from 'react';
import * as THREE from 'three';
import { useFrame, type ThreeEvent } from '@react-three/fiber';
import { director } from '@/lib/director';
import { useDemo } from '@/lib/demo';
import { phone } from '@/phone/renderer';
import { H, W } from '@/phone/painter';
import { drawOwl } from '@/phone/art';
import { BODY } from './body';
import { inPieces, punch } from './flight';

const SCREEN = { w: 1.85, h: 1.85 * (H / W), r: 0.275 };
const TAU = Math.PI * 2;

function rounded(w: number, h: number, r: number) {
  const s = new THREE.Shape();
  const x = -w / 2;
  const y = -h / 2;
  s.moveTo(x + r, y);
  s.lineTo(x + w - r, y);
  s.absarc(x + w - r, y + r, r, -Math.PI / 2, 0, false);
  s.lineTo(x + w, y + h - r);
  s.absarc(x + w - r, y + h - r, r, 0, Math.PI / 2, false);
  s.lineTo(x + r, y + h);
  s.absarc(x + r, y + h - r, r, Math.PI / 2, Math.PI, false);
  s.lineTo(x, y + r);
  s.absarc(x + r, y + r, r, Math.PI, Math.PI * 1.5, false);
  return s;
}

/** Flat rounded plate with UVs running 0–1 across it. */
function plate(w: number, h: number, r: number) {
  const g = new THREE.ShapeGeometry(rounded(w, h, r), 24);
  const p = g.attributes.position;
  const uv = g.attributes.uv;
  for (let i = 0; i < p.count; i++) uv.setXY(i, p.getX(i) / w + 0.5, p.getY(i) / h + 0.5);
  return g;
}

function logoTexture(bg: string) {
  const cv = document.createElement('canvas');
  cv.width = cv.height = 512;
  const c = cv.getContext('2d')!;
  drawOwl(c, 0, 0, 512, {}, '#6d6f76', bg);
  const t = new THREE.CanvasTexture(cv);
  t.colorSpace = THREE.SRGBColorSpace;
  t.anisotropy = 8;
  return t;
}

const onControl = (e: PointerEvent | MouseEvent) => !!(e.target as Element | null)?.closest?.('a,button,input,label');

/** The phone. Tap its glass, drag to spin it, shake it to open the Spend sheet. */
export function Phone({ hopRef, spinRef: spin }: { hopRef: React.RefObject<number>; spinRef: React.RefObject<THREE.Group> }) {
  const st = useRef({ y: 0, vy: 0, target: 0, x: 0, drag: false });
  const flips = useDemo((s) => s.flips);

  const g = useMemo(() => {
    const b = 0.035;
    const body = new THREE.ExtrudeGeometry(rounded(BODY.w - b * 2, BODY.h - b * 2, BODY.r - b), {
      depth: BODY.d - b * 2,
      bevelEnabled: true,
      bevelSize: b,
      bevelThickness: b,
      bevelSegments: 5,
      curveSegments: 24,
    });
    body.translate(0, 0, -(BODY.d - b * 2) / 2);
    return {
      body,
      glass: plate(BODY.w - 0.055, BODY.h - 0.055, BODY.r - 0.028),
      screen: plate(SCREEN.w, SCREEN.h, SCREEN.r),
      island: plate(0.74, 0.74, 0.2),
    };
  }, []);

  const m = useMemo(
    () => ({
      frame: punch(new THREE.MeshStandardMaterial({ color: '#b4b6bb', metalness: 1, roughness: 0.3 })),
      bezel: punch(new THREE.MeshStandardMaterial({ color: '#050506', roughness: 0.25 })),
      back: punch(new THREE.MeshStandardMaterial({ color: '#26272b', metalness: 0.35, roughness: 0.55 })),
      bump: punch(new THREE.MeshStandardMaterial({ color: '#2e2f34', metalness: 0.5, roughness: 0.4 })),
      lens: punch(new THREE.MeshStandardMaterial({ color: '#07070a', metalness: 0.4, roughness: 0.08 })),
      logo: punch(new THREE.MeshStandardMaterial({ map: logoTexture('#26272b'), transparent: true, metalness: 0.35, roughness: 0.55 }), false),
      flash: punch(new THREE.MeshStandardMaterial({ color: '#FFF3CF', emissive: '#FFC928', emissiveIntensity: 0.25 })),
      // Only its reflections show, laid over the picture.
      sheen: punch(new THREE.MeshStandardMaterial({
        color: '#000',
        roughness: 0.12,
        envMapIntensity: 0.13,
        transparent: true,
        blending: THREE.AdditiveBlending,
        depthWrite: false,
      }), false),
    }),
    [],
  );

  const { ui, tex, glass } = useMemo(() => {
    const ui = phone();
    const tex = new THREE.CanvasTexture(ui.canvas);
    tex.colorSpace = THREE.SRGBColorSpace;
    tex.anisotropy = 8;
    tex.generateMipmaps = true;
    tex.minFilter = THREE.LinearMipmapLinearFilter;
    return { ui, glass: punch(new THREE.MeshBasicMaterial({ map: tex, toneMapped: false })), tex };
  }, []);

  // A full turn whenever the page asks for another screen.
  const seen = useRef(flips);
  useEffect(() => {
    if (flips === seen.current) return;
    seen.current = flips;
    if (!director.reduced) st.current.target += TAU;
  }, [flips]);

  const down = (e: ThreeEvent<PointerEvent>) => {
    if (onControl(e.nativeEvent) || inPieces()) return;
    e.stopPropagation();
    const uv = e.object.name === 'screen' && e.uv ? e.uv.clone() : null;
    const s = st.current;
    const start = { x: e.clientX, y: e.clientY, t: performance.now() };
    let lx = e.clientX;
    let ly = e.clientY;
    let lt = start.t;
    let moved = false;
    let dir = 0;
    let turns: number[] = [];

    const move = (ev: PointerEvent) => {
      const dx = ev.clientX - lx;
      const dy = ev.clientY - ly;
      const now = performance.now();
      if (!moved && Math.hypot(ev.clientX - start.x, ev.clientY - start.y) > 7) {
        moved = true;
        s.drag = true;
        document.body.classList.add('dragging');
      }
      if (!moved) return;
      s.y += dx * 0.0095;
      s.x = THREE.MathUtils.clamp(s.x + dy * 0.003, -0.4, 0.4);
      const dt = Math.max(1, now - lt) / 1000;
      s.vy = s.vy * 0.6 + ((dx * 0.0095) / dt) * 0.4;
      // Quick back-and-forth is a shake: same gesture as the real app.
      if (Math.abs(dx) > 5) {
        const d = Math.sign(dx);
        if (dir && d !== dir) turns.push(now);
        dir = d;
        turns = turns.filter((q) => now - q < 900);
        if (turns.length >= 4) {
          turns = [];
          navigator.vibrate?.(35);
          useDemo.getState().go('spend');
        }
      }
      lx = ev.clientX;
      ly = ev.clientY;
      lt = now;
    };
    const up = (ev: PointerEvent) => {
      window.removeEventListener('pointermove', move);
      window.removeEventListener('pointerup', up);
      window.removeEventListener('pointercancel', up);
      document.body.classList.remove('dragging');
      if (moved) {
        s.drag = false;
        if (performance.now() - lt > 90) s.vy = 0;
        s.vy = THREE.MathUtils.clamp(s.vy, -16, 16);
        s.target = Math.round((s.y + s.vy * 0.32) / TAU) * TAU;
      } else if (ev.type === 'pointerup' && uv && performance.now() - start.t < 600) {
        ui.tap(uv.x * W, (1 - uv.y) * H);
      }
    };
    window.addEventListener('pointermove', move);
    window.addEventListener('pointerup', up);
    window.addEventListener('pointercancel', up);
  };

  const hover = (e: ThreeEvent<PointerEvent>) => {
    if (st.current.drag || onControl(e.nativeEvent) || inPieces()) return;
    e.stopPropagation();
    const over = e.object.name === 'screen' && e.uv && ui.hovering(e.uv.x * W, (1 - e.uv.y) * H);
    document.body.style.cursor = over ? 'pointer' : 'grab';
  };

  useFrame((_, dtRaw) => {
    const dt = Math.min(dtRaw, 1 / 30);
    const s = st.current;
    if (!s.drag) {
      // A slightly loose spring, so it settles like something with weight.
      s.vy += ((s.target - s.y) * 22 - s.vy * 6.2) * dt;
      s.y += s.vy * dt;
      s.x += -s.x * (1 - Math.exp(-5 * dt));
    }
    spin.current.rotation.set(s.x, s.y, 0);
    // The owl hops out of the way while the phone turns under it.
    const off = Math.abs(Math.sin(s.y / 2));
    hopRef.current += (Math.min(0.5, off * 0.55) - hopRef.current) * (1 - Math.exp(-14 * dt));
    if (ui.draw(performance.now(), director.reduced)) tex.needsUpdate = true;
  });

  const f = BODY.d / 2;
  return (
    <group ref={spin} onPointerDown={down} onPointerMove={hover} onPointerOut={() => (document.body.style.cursor = '')}>
      <mesh geometry={g.body} material={m.frame} />
      <mesh geometry={g.glass} material={m.bezel} position={[0, 0, f + 0.002]} />
      <mesh name="screen" geometry={g.screen} material={glass} position={[0, 0, f + 0.005]} />
      <mesh geometry={g.glass} material={m.sheen} position={[0, 0, f + 0.009]} raycast={() => null} />

      {/* Back */}
      <group rotation={[0, Math.PI, 0]} position={[0, 0, -f]}>
        <mesh geometry={g.glass} material={m.back} position={[0, 0, 0.002]} />
        <mesh material={m.logo} position={[0, -0.1, 0.004]}>
          <planeGeometry args={[0.72, 0.72]} />
        </mesh>
        <group position={[-0.53, 1.58, 0]}>
          <mesh geometry={g.island} material={m.bump} position={[0, 0, 0.045]} />
          <mesh geometry={g.island} material={m.frame} position={[0, 0, 0.02]} scale={[1.02, 1.02, 1]} />
          {[
            [-0.16, 0.16],
            [0.16, -0.16],
          ].map(([x, y]) => (
            <group key={x} position={[x, y, 0.05]} rotation={[Math.PI / 2, 0, 0]}>
              <mesh material={m.frame}>
                <cylinderGeometry args={[0.155, 0.16, 0.06, 40]} />
              </mesh>
              <mesh material={m.lens} position={[0, 0.02, 0]}>
                <cylinderGeometry args={[0.125, 0.125, 0.06, 40]} />
              </mesh>
            </group>
          ))}
          <mesh material={m.flash} position={[0.17, 0.17, 0.05]}>
            <circleGeometry args={[0.06, 24]} />
          </mesh>
        </group>
      </group>

      {/* Side buttons */}
      {[
        [BODY.w / 2 + 0.008, 0.62, 0.5],
        [-BODY.w / 2 - 0.008, 0.86, 0.32],
        [-BODY.w / 2 - 0.008, 0.44, 0.32],
        [-BODY.w / 2 - 0.008, 1.24, 0.17],
      ].map(([x, y, h], i) => (
        <mesh key={i} material={m.frame} position={[x, y, 0]}>
          <boxGeometry args={[0.03, h, 0.075]} />
        </mesh>
      ))}
    </group>
  );
}
