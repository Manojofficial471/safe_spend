'use client';

import { useMemo, useRef } from 'react';
import * as THREE from 'three';
import { useFrame, useThree } from '@react-three/fiber';
import { director } from '@/lib/director';
import { lerp, smooth } from '@/lib/money';
import { BODY } from './body';
import { JAR_H, JAR_R } from './Glass';
import { coinKit } from './coin';
import { CELL, COLS, ROWS, ORDER, SWAP, coinAt, flight, jar, saveAt } from './flight';

const N = COLS * ROWS;
const R = Math.min(CELL.w, CELL.h) / 2;
const TAU = Math.PI * 2;

/** The coins the phone turns into on its way to the next scene. */
export function CoinStream() {
  const mesh = useRef<THREE.InstancedMesh>(null!);
  const { viewport } = useThree();

  const { geometry, materials } = useMemo(() => {
    // A simple coin: there are four hundred of them and they are small.
    const geometry = new THREE.CylinderGeometry(1, 1, 0.2, 24);
    geometry.rotateX(Math.PI / 2);
    const [edge, face] = coinKit().loose;
    return { geometry, materials: [edge, face, face] };
  }, []);

  const coins = useMemo(() => {
    let seed = 41;
    const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
    let seed2 = 97;
    const rnd2 = () => ((seed2 = (seed2 * 16807) % 2147483647) / 2147483647);
    return Array.from({ length: N }, (_, i) => ({
      x: ((i % COLS) + 0.5) * CELL.w - BODY.w / 2,
      y: (Math.floor(i / COLS) + 0.5) * CELL.h - BODY.h / 2,
      phase: rnd() * TAU,
      wide: 0.25 + 0.75 * Math.sqrt(rnd()),
      // A place in the jar: first in lies at the bottom.
      slot: (() => {
        const turn = rnd2() * TAU;
        const r = Math.sqrt(rnd2()) * (JAR_R - 0.32);
        const h = (o: number) => 0.16 + (o / 0.9) * (JAR_H * 0.72) + rnd2() * 0.12;
        return new THREE.Vector3(Math.cos(turn) * r, h(ORDER[i]), Math.sin(turn) * r);
      })(),
      lie: new THREE.Quaternion().setFromEuler(new THREE.Euler(Math.PI / 2 + (rnd2() - 0.5) * 1.5, (rnd2() - 0.5) * 1.2, rnd2() * TAU)),
      big: 0.6 + rnd() * rnd() * 2.2,
      turns: 1 + Math.floor(rnd() * 3),
      axis: new THREE.Vector3(rnd() - 0.5, rnd() - 0.5, (rnd() - 0.5) * 0.4).normalize(),
    }));
  }, []);

  const v = useMemo(
    () => ({
      m: new THREE.Matrix4(),
      a: new THREE.Vector3(),
      b: new THREE.Vector3(),
      s: new THREE.Vector3(),
      junk: new THREE.Vector3(),
      qa: new THREE.Quaternion(),
      qb: new THREE.Quaternion(),
      q: new THREE.Quaternion(),
      qr: new THREE.Quaternion(),
      spin: new THREE.Quaternion(),
    }),
    [],
  );

  useFrame((state) => {
    const im = mesh.current;
    im.visible = flight.k > 0 && (director.fx === 'shower' || director.fx === 'save');
    if (!im.visible) return;
    const t = state.clock.elapsedTime;
    flight.a.decompose(v.junk, v.qa, v.s);
    const sa = v.s.x;
    flight.b.decompose(v.junk, v.qb, v.s);
    const sb = v.s.x;
    // Alternate trips swing over and under, the same way back as there.
    const swing = Math.min(flight.from, flight.to) % 2 ? 0.2 : -0.8;
    const room = Math.min(1, viewport.width / 7);

    if (director.fx === 'save') {
      const inJar = 0.24 * jar.scale.x;
      const top = v.s.set(0, JAR_H + 0.9, 0).applyMatrix4(jar.matrix).y;
      for (let i = 0; i < N; i++) {
        const c = coins[i];
        const { into, outOf } = saveAt(i);
        if (into <= 0 || outOf >= 1) {
          im.setMatrixAt(i, v.m.makeScale(0, 0, 0));
          continue;
        }
        const leaving = outOf > 0;
        // 0 = part of the phone, 1 = lying in the jar.
        const u = Math.min(1, leaving ? 1 - outOf : into);
        const e = u * u * (3 - 2 * u);
        const cell = leaving ? coins[SWAP[i]] : c;
        v.a.set(cell.x, cell.y, BODY.d / 2 + 0.03).applyMatrix4(leaving ? flight.b : flight.a);
        v.b.copy(c.slot).applyMatrix4(jar.matrix);
        // Over the rim and down through the mouth.
        const w = 1 - e;
        const b0 = w * w * w;
        const b1 = 3 * w * w * e;
        const b2 = 3 * w * e * e;
        const b3 = e * e * e;
        const jx = jar.position.x + (v.b.x - jar.position.x) * 0.4;
        const jz = jar.position.z + (v.b.z - jar.position.z) * 0.4;
        const x = b0 * v.a.x + b1 * lerp(v.a.x, jx, 0.45) + b2 * jx + b3 * v.b.x;
        const y = b0 * v.a.y + b1 * (Math.max(v.a.y, top) + 0.6) + b2 * (top + 0.5) + b3 * v.b.y;
        const z = b0 * v.a.z + b1 * (v.a.z + 0.8) + b2 * jz + b3 * v.b.z;
        v.q.copy(leaving ? v.qb : v.qa).slerp(v.qr.copy(jar.quaternion).multiply(c.lie), e);
        v.spin.setFromAxisAngle(c.axis, c.turns * TAU * e);
        v.q.multiply(v.spin);
        const size = lerp(R * (leaving ? sb : sa), inJar, e);
        im.setMatrixAt(i, v.m.compose(v.a.set(x, y, z), v.q, v.s.setScalar(size)));
      }
      im.instanceMatrix.needsUpdate = true;
      return;
    }

    for (let i = 0; i < N; i++) {
      const c = coins[i];
      const u = coinAt(i);
      if (u <= 0 || u >= 1) {
        im.setMatrixAt(i, v.m.makeScale(0, 0, 0));
        continue;
      }
      const e = u * u * (3 - 2 * u);
      const mid = Math.sin(Math.PI * u);
      v.a.set(c.x, c.y, BODY.d / 2 + 0.03).applyMatrix4(flight.a);
      v.b.set(c.x, c.y, BODY.d / 2 + 0.03).applyMatrix4(flight.b);
      v.a.lerp(v.b, e);
      // A river that twists as it runs.
      const turn = c.phase * 0.35 + u * TAU * 1.15 + t * 0.4;
      const wide = c.wide * mid * lerp(1.1, 1.5, room);
      v.a.x += Math.cos(turn) * wide * 0.75 * room;
      v.a.y += Math.sin(turn) * wide + swing * mid * mid * 0.7 * room;
      v.a.z += mid * mid * 1.7 + Math.sin(turn + 1.2) * wide * 0.8;

      v.q.copy(v.qa).slerp(v.qb, e);
      v.spin.setFromAxisAngle(c.axis, c.turns * TAU * e);
      v.q.multiply(v.spin);
      const pop = smooth(0, 0.05, u) * (1 - smooth(0.95, 1, u));
      const size = R * lerp(sa, sb, e) * (1 + mid * c.big) * lerp(0.5, 1, pop);
      im.setMatrixAt(i, v.m.compose(v.a, v.q, v.s.setScalar(size)));
    }
    im.instanceMatrix.needsUpdate = true;
  });

  return <instancedMesh ref={mesh} args={[geometry, undefined, N]} material={materials} frustumCulled={false} visible={false} raycast={() => null} />;
}
