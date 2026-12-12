'use client';

import { useEffect, useMemo, useRef } from 'react';
import * as THREE from 'three';
import { Canvas, useFrame, useThree } from '@react-three/fiber';
import {
  CuboidCollider,
  CylinderCollider,
  InstancedRigidBodies,
  Physics,
  RigidBody,
  type InstancedRigidBodyProps,
  type RapierRigidBody,
} from '@react-three/rapier';
import { Studio } from './StageScene';
import { coinKit } from './coin';
import { Glass, JAR_R as R } from './Glass';

export const JAR_COINS = 60;
const CR = 0.47; // coin radius
const THICK = 1.7; // chunkier than the stage coin, so they pile up nicely
const WALLS = 24;

export interface JarApi {
  drop: (x?: number) => void;
  shake: () => void;
  empty: () => void;
}

function Coins({ api, onCount }: { api: React.RefObject<JarApi | null>; onCount: (n: number) => void }) {
  const kit = useMemo(coinKit, []);
  const bodies = useRef<(RapierRigidBody | null)[]>(null);
  const used = useRef(0);

  // Every coin waits off-stage, asleep, until it is dropped.
  const instances = useMemo<InstancedRigidBodyProps[]>(
    () => Array.from({ length: JAR_COINS }, (_, i) => ({ key: i, position: [(i % 10) * 2 - 9, -60 - Math.floor(i / 10) * 3, 0] })),
    [],
  );

  const place = (i: number, x: number, y: number) => {
    const b = bodies.current?.[i];
    if (!b) return;
    const a = Math.random() * 6.3;
    const tilt = new THREE.Quaternion().setFromEuler(new THREE.Euler(Math.random() * 6, Math.random() * 6, Math.random() * 6));
    b.setGravityScale(1, true);
    b.setTranslation({ x: THREE.MathUtils.clamp(x, -0.5, 0.5) + Math.cos(a) * 0.12, y, z: Math.sin(a) * 0.25 }, true);
    b.setRotation(tilt, true);
    b.setLinvel({ x: 0, y: -3, z: 0 }, true);
    b.setAngvel({ x: Math.random() * 10 - 5, y: Math.random() * 10 - 5, z: Math.random() * 10 - 5 }, true);
  };

  useEffect(() => {
    api.current = {
      drop: (x = 0) => {
        if (used.current >= JAR_COINS) return;
        place(used.current, x, 4.6 + Math.random() * 0.5);
        used.current++;
        onCount(used.current);
        if (used.current === JAR_COINS) setTimeout(() => api.current?.shake(), 900);
      },
      shake: () => {
        for (let i = 0; i < used.current; i++) {
          const b = bodies.current?.[i];
          const k = b?.mass() ?? 0;
          b?.applyImpulse({ x: (Math.random() - 0.5) * 5 * k, y: (3 + Math.random() * 3.5) * k, z: (Math.random() - 0.5) * 5 * k }, true);
          b?.applyTorqueImpulse({ x: (Math.random() - 0.5) * 0.4 * k, y: 0, z: (Math.random() - 0.5) * 0.4 * k }, true);
        }
      },
      empty: () => {
        for (let i = 0; i < used.current; i++) {
          const b = bodies.current?.[i];
          b?.setGravityScale(0, false);
          b?.setLinvel({ x: 0, y: 0, z: 0 }, false);
          b?.setAngvel({ x: 0, y: 0, z: 0 }, false);
          b?.setTranslation({ x: (i % 10) * 2 - 9, y: -60 - Math.floor(i / 10) * 3, z: 0 }, false);
        }
        used.current = 0;
        onCount(0);
      },
    };
    // A few coins are already saved when you arrive.
    let n = 0;
    const id = setInterval(() => {
      if (!bodies.current?.[0]) return;
      if (n++ < 14) api.current?.drop((Math.random() - 0.5) * 0.9);
      else clearInterval(id);
    }, 130);
    return () => clearInterval(id);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  return (
    <InstancedRigidBodies
      ref={bodies as React.RefObject<RapierRigidBody[]>}
      instances={instances}
      colliders={false}
      gravityScale={0}
      ccd
      linearDamping={0.12}
      angularDamping={0.35}
      colliderNodes={[
        // Rapier's cylinders stand on y; the coin faces z.
        <CylinderCollider key="c" args={[CR * 0.085 * THICK, CR]} rotation={[Math.PI / 2, 0, 0]} restitution={0.28} friction={0.5} density={2.2} />,
      ]}
    >
      <instancedMesh args={[undefined, undefined, JAR_COINS]} geometry={useScaled(kit.geometry)} material={kit.loose} frustumCulled={false} />
    </InstancedRigidBodies>
  );
}

function useScaled(g: THREE.BufferGeometry) {
  return useMemo(() => {
    const k = g.clone().scale(CR, CR, CR * THICK);
    k.computeVertexNormals();
    return k;
  }, [g]);
}

function Jar() {
  const ref = useRef<RapierRigidBody>(null);
  return (
    <RigidBody ref={ref} type="fixed" colliders={false}>
      <CylinderCollider args={[0.2, R + 0.2]} position={[0, -0.2, 0]} friction={0.7} />
      {Array.from({ length: WALLS }, (_, i) => {
        const a = (i / WALLS) * Math.PI * 2;
        return (
          <CuboidCollider
            key={i}
            args={[0.22, 4, 0.1]}
            position={[Math.sin(a) * (R + 0.1), 3.9, Math.cos(a) * (R + 0.1)]}
            rotation={[0, a, 0]}
            friction={0.2}
          />
        );
      })}
      <Glass />
    </RigidBody>
  );
}

function Sway() {
  const { camera, viewport } = useThree();
  useFrame((s, dt) => {
    const k = 1 - Math.exp(-3 * dt);
    const z = viewport.aspect < 0.9 ? 10.5 : 9;
    camera.position.x += (s.pointer.x * 0.9 - camera.position.x) * k;
    camera.position.y += (3.1 + s.pointer.y * 0.4 - camera.position.y) * k;
    camera.position.z = z;
    camera.lookAt(0, 1.55, 0);
  });
  return null;
}

export default function JarScene({ api, onCount, active }: { api: React.RefObject<JarApi | null>; onCount: (n: number) => void; active: boolean }) {
  return (
    <Canvas
      className="jar-gl"
      dpr={[1, 1.8]}
      frameloop={active ? 'always' : 'never'}
      camera={{ position: [0, 3.1, 9], fov: 32 }}
      flat
      gl={{ antialias: true, alpha: true }}
      onClick={(e) => {
        const r = e.currentTarget.getBoundingClientRect();
        api.current?.drop((((e.clientX - r.left) / r.width) * 2 - 1) * 1.6);
      }}
    >
      <Studio />
      <Sway />
      <Physics gravity={[0, -16, 0]} paused={!active} timeStep={1 / 60}>
        <Jar />
        <Coins api={api} onCount={onCount} />
      </Physics>
    </Canvas>
  );
}
