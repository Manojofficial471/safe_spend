'use client';

import { useEffect, useMemo, useRef, useState } from 'react';
import * as THREE from 'three';
import { useFrame } from '@react-three/fiber';
import { director } from '@/lib/director';
import { flight, grab } from './flight';
import { LAG, MAN, WOMAN, closing, nailShape, sculpt, shadowMaterial, skinMaterial, type HandShape, type Spot } from './hand-shape';

const GOLD = { color: '#f0b94f', metalness: 0.9, roughness: 0.22, emissive: '#b97f1e', emissiveIntensity: 0.25 };
const none = () => null;

/** The sleeve, from the cuff at x = 2.35 outwards. A lathe turned on its side, with a few soft folds. */
function sleeveShape(r: number) {
  const p: THREE.Vector2[] = [new THREE.Vector2(r * 0.8, 0.25), new THREE.Vector2(r * 0.94, 0.02), new THREE.Vector2(r, 0), new THREE.Vector2(r * 1.05, 0.04)];
  for (let i = 1; i <= 60; i++) {
    const t = i / 60;
    p.push(new THREE.Vector2(r * (1.05 + t * 0.5) + Math.sin(t * 46 + Math.sin(t * 17) * 2) * 0.022 * (1 - t * 0.5), 0.04 + t * 11.5));
  }
  return new THREE.LatheGeometry(p, 56).rotateZ(-Math.PI / 2);
}

/** Two hands, one at a time: a woman's pulls the phone to the left, a man's to the right. */
export function Hand() {
  const [shapes, setShapes] = useState<{ man: HandShape; woman: HandShape } | null>(null);
  // Nothing is downloaded unless this transition is in use.
  const [wanted, setWanted] = useState(false);
  useFrame(() => {
    if (!wanted && director.fx === 'hand') setWanted(true);
  });
  // Building them takes a moment, so wait until the page has settled.
  useEffect(() => {
    if (!wanted) return;
    let gone = false;
    const id = setTimeout(async () => {
      const man = await sculpt(MAN);
      const woman = await sculpt(WOMAN);
      if (!gone) setShapes({ man, woman });
    }, 1200);
    return () => {
      gone = true;
      clearTimeout(id);
    };
  }, [wanted]);
  if (!shapes) return null;
  return (
    <>
      <Arm shape={shapes.woman} side={-1} />
      <Arm shape={shapes.man} side={1} />
    </>
  );
}

const between = (o: THREE.Object3D, p: { open: Spot; closed: Spot }, k: number) => {
  o.position.lerpVectors(p.open.at, p.closed.at, k);
  o.quaternion.slerpQuaternions(p.open.turn, p.closed.turn, k);
};

/** A slim rose gold watch, worn with its face on the inside of the wrist, where you can read it. */
function Watch({ wrist, rose, mesh, dial, dark }: { wrist: HandShape['wrist'] } & Record<'rose' | 'mesh' | 'dial' | 'dark', THREE.Material>) {
  const { ry, rz } = wrist;
  const R = ry * 0.6;
  const [hour, minute] = useMemo(() => {
    const d = new Date();
    return [((d.getHours() % 12) + d.getMinutes() / 60) / 12, d.getMinutes() / 60].map((t) => -t * Math.PI * 2);
  }, []);
  return (
    <group position={[0.16, 0, 0]}>
      <mesh material={mesh} scale={[1, 1, rz / ry]} rotation={[0, 0, Math.PI / 2]} raycast={none}>
        <cylinderGeometry args={[ry * 1.13, ry * 1.11, 0.2, 72]} />
      </mesh>
      {/* Fine ribs, so the band reads as woven metal. */}
      {[-0.1, -0.05, 0, 0.05, 0.1].map((x) => (
        <mesh key={x} material={rose} position={[x, 0, 0]} rotation={[0, Math.PI / 2, 0]} scale={[rz / ry, 1, 1]} raycast={none}>
          <torusGeometry args={[ry * 1.125, 0.011, 8, 72]} />
        </mesh>
      ))}
      {/* The arm on the left is a mirror image, so the face is turned back to read the right way round. */}
      <group position={[0, 0, rz * 1.12 + 0.03]} scale={[-1, 1, 1]}>
        <mesh material={rose} rotation={[Math.PI / 2, 0, 0]} raycast={none}>
          <cylinderGeometry args={[R, R * 0.94, 0.1, 64]} />
        </mesh>
        <mesh material={rose} position={[0, 0, 0.05]} raycast={none}>
          <torusGeometry args={[R * 0.95, 0.024, 14, 72]} />
        </mesh>
        <mesh material={dial} position={[0, 0, 0.053]} raycast={none}>
          <circleGeometry args={[R * 0.93, 64]} />
        </mesh>
        {Array.from({ length: 12 }, (_, i) => (
          <group key={i} rotation={[0, 0, (-i * Math.PI) / 6]}>
            <mesh material={rose} position={[0, R * 0.74, 0.058]} raycast={none}>
              <boxGeometry args={[i % 3 ? 0.012 : 0.022, R * (i % 3 ? 0.12 : 0.22), 0.008]} />
            </mesh>
          </group>
        ))}
        {[[hour, 0.46, 0.026], [minute, 0.68, 0.018]].map(([turn, l, w]) => (
          <group key={l} rotation={[0, 0, turn]}>
            <mesh material={dark} position={[0, (R * l) / 2, 0.066]} raycast={none}>
              <boxGeometry args={[w, R * l, 0.008]} />
            </mesh>
          </group>
        ))}
        <mesh material={rose} position={[0, 0, 0.068]} rotation={[Math.PI / 2, 0, 0]} raycast={none}>
          <cylinderGeometry args={[0.025, 0.025, 0.014, 20]} />
        </mesh>
        <mesh material={rose} position={[R + 0.025, 0, 0]} rotation={[0, 0, Math.PI / 2]} raycast={none}>
          <cylinderGeometry args={[0.032, 0.032, 0.05, 18]} />
        </mesh>
      </group>
    </group>
  );
}

function Arm({ shape, side }: { shape: HandShape; side: 1 | -1 }) {
  const group = useRef<THREE.Group>(null!);
  const nail = useRef<THREE.Group>(null!);
  const woman = side < 0;
  const { wrist } = shape;
  const nr = shape.nail.r;

  const { m, grip } = useMemo(() => {
    const grip = { value: 0 };
    return {
      grip,
      m: {
        skin: skinMaterial(grip, woman ? { base: '#c48d66', deep: '#bd6e50', pale: '#e0b08f', veins: 0, grain: 0.1 } : { base: '#a06a47', deep: '#934f35', pale: '#c99270', veins: 0.4, grain: 0.55 }),
        shadow: shadowMaterial(grip),
        nail: new THREE.MeshPhysicalMaterial(woman ? { color: '#b3122f', roughness: 0.14, clearcoat: 1, clearcoatRoughness: 0.05, vertexColors: true, side: THREE.DoubleSide } : { color: '#cf967a', roughness: 0.3, clearcoat: 0.5, vertexColors: true, side: THREE.DoubleSide }),
        sleeve: new THREE.MeshPhysicalMaterial({ color: woman ? '#8e1a41' : '#2c547f', roughness: 0.85, sheen: 0.6, sheenRoughness: 0.5, sheenColor: new THREE.Color(woman ? '#ff7aa5' : '#8fbdf0'), envMapIntensity: 0.4, side: THREE.DoubleSide }),
        cuff: new THREE.MeshStandardMaterial({ color: '#f2f4f1', roughness: 0.8, side: THREE.DoubleSide }),
        gold: new THREE.MeshStandardMaterial(GOLD),
        rose: new THREE.MeshStandardMaterial({ color: '#f6c3a6', metalness: 0.85, roughness: 0.22, emissive: '#b5694a', emissiveIntensity: 0.35 }),
        mesh: new THREE.MeshStandardMaterial({ color: '#eeb696', metalness: 0.75, roughness: 0.4, emissive: '#a85c3f', emissiveIntensity: 0.35 }),
        dial: new THREE.MeshPhysicalMaterial({ color: '#fbf3ec', roughness: 0.3, clearcoat: 1, clearcoatRoughness: 0.04 }),
        dark: new THREE.MeshStandardMaterial({ color: '#2a1d16', roughness: 0.6 }),
      },
    };
  }, [woman]);
  const g = useMemo(
    () => ({ sleeve: sleeveShape(Math.max(wrist.ry, wrist.rz) * (woman ? 1.18 : 1.38)), nail: nailShape(nr * (woman ? 1.2 : 1.28), nr * (woman ? 1.95 : 1.5), woman, shape.nail.skin) }),
    [nr, woman, wrist, shape],
  );

  useFrame(() => {
    const o = group.current;
    o.visible = flight.k > 0 && director.fx === 'hand' && !director.reduced && grab.side === side;
    if (!o.visible) return;
    o.matrix.copy(grab.matrix);
    grip.value = grab.grip;
    between(nail.current, shape.nail, closing(grab.grip, LAG.thumb));
  });

  const flat = [1, wrist.ry / wrist.rz] as const;
  return (
    <group ref={group} matrixAutoUpdate={false} visible={false}>
      <mesh geometry={shape.geometry} material={m.skin} frustumCulled={false} raycast={none} />
      <mesh geometry={shape.geometry} material={m.shadow} frustumCulled={false} raycast={none} renderOrder={3} />
      <group ref={nail}>
        <mesh geometry={g.nail} material={m.nail} raycast={none} />
      </group>

      {/* What is worn at the wrist. */}
      <group position={[wrist.x, wrist.y, wrist.z]}>
        {woman
          ? <Watch wrist={wrist} rose={m.rose} mesh={m.mesh} dial={m.dial} dark={m.dark} />
          : (
              <group position={[0.14, 0, 0]}>
                <mesh material={m.dark} scale={[1, 1, 1 / flat[1]]} rotation={[0, 0, Math.PI / 2]} raycast={none}>
                  <cylinderGeometry args={[wrist.ry * 1.17, wrist.ry * 1.15, 0.26, 64]} />
                </mesh>
                <group position={[0, 0.04, wrist.rz * 1.17 + 0.012]}>
                  {[-1, 1].map((k) => (
                    <mesh key={k} material={m.gold} position={[k * 0.15, 0, 0]} raycast={none}>
                      <capsuleGeometry args={[0.02, 0.15, 6, 14]} />
                    </mesh>
                  ))}
                  {[-1, 1].map((k) => (
                    <mesh key={k} material={m.gold} position={[0, k * 0.085, 0]} rotation={[0, 0, Math.PI / 2]} raycast={none}>
                      <capsuleGeometry args={[0.02, 0.28, 6, 14]} />
                    </mesh>
                  ))}
                  <mesh material={m.gold} position={[0, 0, 0.012]} raycast={none}>
                    <capsuleGeometry args={[0.013, 0.15, 6, 12]} />
                  </mesh>
                </group>
                <mesh material={m.gold} position={[0, 0, -wrist.rz * 1.17 - 0.05]} rotation={[Math.PI / 2, 0, 0]} raycast={none}>
                  <cylinderGeometry args={[0.25, 0.235, 0.12, 48]} />
                </mesh>
              </group>
            )}
        <group position={[woman ? 0.46 : 0.42, 0, 0]}>
          {woman ? (
            <mesh material={m.gold} position={[0.06, 0, 0]} rotation={[0, 0, Math.PI / 2]} raycast={none}>
              <cylinderGeometry args={[wrist.ry * 1.26, wrist.ry * 1.25, 0.12, 64, 1, true]} />
            </mesh>
          ) : (
            <mesh material={m.cuff} position={[0.08, 0, 0]} rotation={[0, 0, Math.PI / 2]} raycast={none}>
              <cylinderGeometry args={[wrist.ry * 1.34, wrist.ry * 1.3, 0.3, 64, 1, true]} />
            </mesh>
          )}
          <mesh geometry={g.sleeve} material={m.sleeve} position={[woman ? 0.02 : 0.12, 0, 0]} raycast={none} />
        </group>
      </group>
    </group>
  );
}
