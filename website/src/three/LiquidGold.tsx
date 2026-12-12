'use client';

import { useMemo, useRef } from 'react';
import * as THREE from 'three';
import { useFrame } from '@react-three/fiber';
import { mergeVertices } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { director } from '@/lib/director';
import { lerp, smooth } from '@/lib/money';
import { BODY } from './body';
import { POUR, flight } from './flight';

const DROPS = 16;
const H = { x: BODY.w / 2 + 0.025, y: BODY.h / 2 + 0.025, z: BODY.d / 2 + 0.05 };

/** Gold rises over the phone, melts, pours across to the next scene, sets as a phone again and drains away. */
export function LiquidGold() {
  const mesh = useRef<THREE.Mesh>(null!);
  const drops = useRef<THREE.InstancedMesh>(null!);

  const { geometry, home, ball, late, material, plain, level, time } = useMemo(() => {
    // Every point knows two places: on the phone's skin, and on a ball.
    const box = new THREE.BoxGeometry(2, 2, 2, 36, 60, 10);
    box.deleteAttribute('uv');
    box.deleteAttribute('normal');
    const geometry = mergeVertices(box);
    const p = geometry.attributes.position as THREE.BufferAttribute;
    const home = new Float32Array(p.count * 3);
    const ball = new Float32Array(p.count * 3);
    /** -1…1 across the blob: which parts set off first. */
    const late = new Float32Array(p.count);
    const r = BODY.r;
    for (let i = 0; i < p.count; i++) {
      const [a, b, c] = [p.getX(i), p.getY(i), p.getZ(i)];
      let x = a * H.x;
      let y = b * H.y;
      const cx = Math.abs(x) - (H.x - r);
      const cy = Math.abs(y) - (H.y - r);
      if (cx > 0 && cy > 0) {
        // Round the corners like the phone's.
        const k = Math.max(cx, cy) / Math.hypot(cx, cy);
        x = Math.sign(x) * (H.x - r + cx * k);
        y = Math.sign(y) * (H.y - r + cy * k);
      }
      home.set([x, y, c * H.z], i * 3);
      const s = [
        a * Math.sqrt(1 - (b * b) / 2 - (c * c) / 2 + (b * b * c * c) / 3),
        b * Math.sqrt(1 - (c * c) / 2 - (a * a) / 2 + (c * c * a * a) / 3),
        c * Math.sqrt(1 - (a * a) / 2 - (b * b) / 2 + (a * a * b * b) / 3),
      ];
      ball.set(s, i * 3);
      late[i] = s[0] * 0.9 - s[1] * 0.1;
    }
    geometry.setAttribute('home', new THREE.BufferAttribute(home, 3));
    p.setUsage(THREE.DynamicDrawUsage);

    const level = { value: 0 };
    const time = { value: 0 };
    const look = { color: '#ffc24d', metalness: 0.72, roughness: 0.16, envMapIntensity: 0.95, emissive: '#f0a92e', emissiveIntensity: 0.5 };
    const material = new THREE.MeshStandardMaterial(look);
    material.onBeforeCompile = (s) => {
      Object.assign(s.uniforms, { uLevel: level, uTime: time });
      s.vertexShader = 'attribute vec3 home;\nvarying vec3 vHome;\n' + s.vertexShader.replace('#include <begin_vertex>', '#include <begin_vertex>\nvHome = home;');
      s.fragmentShader =
        'uniform float uLevel;\nuniform float uTime;\nvarying vec3 vHome;\n' +
        s.fragmentShader
          .replace(
            '#include <clipping_planes_fragment>',
            `#include <clipping_planes_fragment>
float edge = uLevel + sin(vHome.x * 4.0 + uTime * 7.0) * 0.1 + sin(vHome.x * 9.0 - uTime * 5.0) * 0.05 - vHome.y;
if (edge < 0.0) discard;`,
          )
          .replace(
            '#include <dithering_fragment>',
            '#include <dithering_fragment>\ngl_FragColor.rgb = mix(vec3(1.0, 0.93, 0.68), gl_FragColor.rgb, smoothstep(0.0, 0.07, edge));',
          );
    };
    return { geometry, home, ball, late, material, plain: new THREE.MeshStandardMaterial(look), level, time };
  }, []);

  const bits = useMemo(() => {
    let seed = 11;
    const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
    return Array.from({ length: DROPS }, () => ({ go: 0.1 + rnd() * 0.45, r: 0.035 + rnd() * 0.085, x: rnd() - 0.5, y: rnd() - 0.5, z: rnd() - 0.5, fall: 0.4 + rnd() * 1.4 }));
  }, []);

  const v = useMemo(() => ({ a: new THREE.Vector3(), b: new THREE.Vector3(), ca: new THREE.Vector3(), cb: new THREE.Vector3(), m: new THREE.Matrix4() }), []);

  useFrame((state) => {
    const { k } = flight;
    const on = k > 0 && director.fx === 'liquid' && !director.reduced;
    mesh.current.visible = on;
    drops.current.visible = on;
    if (!on) return;
    const now = state.clock.elapsedTime;
    time.value = now;

    const top = H.y + 0.2;
    level.value = k < POUR.out ? lerp(-top, top, smooth(0, POUR.out, k)) : k > POUR.in ? lerp(top, -top, smooth(POUR.in, 1, k)) : 99;

    const { a: A, b: B } = flight;
    v.ca.setFromMatrixPosition(A);
    v.cb.setFromMatrixPosition(B);
    const dir = Math.sign(v.cb.x - v.ca.x) || 1;
    const t = Math.min(1, Math.max(0, (k - POUR.out) / (POUR.in - POUR.out)));
    const LAG = 0.7;
    const pos = geometry.attributes.position as THREE.BufferAttribute;
    const out = pos.array as Float32Array;
    for (let i = 0, j = 0; i < late.length; i++, j += 3) {
      // The front sets off first and the back hangs on, so it pulls out like honey.
      const l = late[i] * dir;
      const wait = 0.5 - 0.5 * Math.sign(l) * Math.pow(Math.abs(l), 0.6);
      const u = Math.min(1, Math.max(0, t * (1 + LAG) - wait * LAG));
      const e = u * u * (3 - 2 * u);
      const melt = smooth(0, 0.38, t) * (1 - smooth(0.62, 1, t));
      const mid = Math.sin(Math.PI * e) * melt;
      const bx = ball[j];
      const by = ball[j + 1];
      const bz = ball[j + 2];
      const rad = 0.82 + melt * (0.09 * Math.sin(by * 5 + now * 6) + 0.07 * Math.sin(bx * 6 - now * 5 + bz * 4));
      const x = lerp(home[j], bx * rad, melt);
      const y = lerp(home[j + 1], by * rad * 1.1, melt);
      const z = lerp(home[j + 2], bz * rad, melt);
      v.a.set(x, y, z).applyMatrix4(A);
      v.b.set(x, y, z).applyMatrix4(B);
      out[j] = lerp(v.a.x, v.b.x, e);
      // It sags in the middle, and ripples on the way.
      out[j + 1] = lerp(v.a.y, v.b.y, e) - mid * 0.55 + Math.sin(e * 9 - now * 7) * 0.1 * mid;
      out[j + 2] = lerp(v.a.z, v.b.z, e) + mid * 0.5;
    }
    pos.needsUpdate = true;
    geometry.computeVertexNormals();

    bits.forEach((d, i) => {
      const u = (t - d.go) / 0.42;
      if (u <= 0 || u >= 1) return drops.current.setMatrixAt(i, v.m.makeScale(0, 0, 0));
      const c = smooth(0, 1, d.go + u * 0.18);
      v.a.lerpVectors(v.ca, v.cb, c);
      const size = d.r * Math.sin(Math.PI * Math.pow(u, 0.7));
      v.m.makeScale(size, size * (1 + u * 0.5), size);
      v.m.setPosition(v.a.x + d.x * 1.5, v.a.y - 0.5 + d.y * 1.2 - u * u * d.fall * 1.6, v.a.z + 0.5 + d.z);
      drops.current.setMatrixAt(i, v.m);
    });
    drops.current.instanceMatrix.needsUpdate = true;
  });

  return (
    <>
      <mesh ref={mesh} geometry={geometry} material={material} frustumCulled={false} visible={false} raycast={() => null} />
      <instancedMesh ref={drops} args={[undefined, undefined, DROPS]} material={plain} frustumCulled={false} visible={false} raycast={() => null}>
        <sphereGeometry args={[1, 24, 18]} />
      </instancedMesh>
    </>
  );
}
