'use client';

import { useMemo } from 'react';
import * as THREE from 'three';

export const JAR_R = 1.3;
export const JAR_H = 3.1;
const R = JAR_R;
const H = JAR_H;

/** An empty glass jar standing on y = 0. */
export function Glass() {
  const geo = useMemo(() => {
    const p = [
      [0, -0.02], [R - 0.25, -0.02], [R - 0.06, 0.08], [R + 0.06, 0.32], [R + 0.06, H - 0.55],
      [R - 0.02, H - 0.25], [R - 0.16, H - 0.06], [R - 0.16, H + 0.1], [R - 0.06, H + 0.16],
    ].map(([x, y]) => new THREE.Vector2(x, y));
    return new THREE.LatheGeometry(new THREE.SplineCurve(p).getPoints(80), 96);
  }, []);
  const edge = useMemo(
    () =>
      new THREE.ShaderMaterial({
        transparent: true,
        depthWrite: false,
        vertexShader: `varying vec3 vN; varying vec3 vV;
          void main(){ vec4 p = modelViewMatrix*vec4(position,1.); vN = normalize(normalMatrix*normal); vV = normalize(-p.xyz); gl_Position = projectionMatrix*p; }`,
        fragmentShader: `varying vec3 vN; varying vec3 vV;
          void main(){ float f = pow(1. - abs(dot(normalize(vN), normalize(vV))), 2.6); gl_FragColor = vec4(.29,.33,.33, f*.62); }`,
      }),
    [],
  );
  return (
    <group>
      <mesh geometry={geo} material={edge} renderOrder={5} />
      <mesh geometry={geo} renderOrder={2}>
        <meshPhysicalMaterial color="#ffffff" transparent opacity={0.16} roughness={0.04} side={THREE.BackSide} depthWrite={false} envMapIntensity={0.8} />
      </mesh>
      <mesh geometry={geo} renderOrder={3}>
        <meshPhysicalMaterial color="#ffffff" transparent opacity={0.2} roughness={0.03} clearcoat={1} depthWrite={false} envMapIntensity={1.6} />
      </mesh>
      {[
        [H + 0.14, R - 0.1, 0.055],
        [0.06, R - 0.1, 0.04],
      ].map(([y, r, w]) => (
        <mesh key={y} position={[0, y, 0]} rotation={[Math.PI / 2, 0, 0]} renderOrder={4}>
          <torusGeometry args={[r, w, 16, 96]} />
          <meshPhysicalMaterial color="#cfd6d2" transparent opacity={0.55} roughness={0.05} envMapIntensity={1.6} depthWrite={false} />
        </mesh>
      ))}
    </group>
  );
}
