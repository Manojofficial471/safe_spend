'use client';

import { useRef } from 'react';
import { Canvas, useFrame } from '@react-three/fiber';
import { RoundedBox } from '@react-three/drei';
import type { Group } from 'three';

function PhoneModel() {
  const group = useRef<Group>(null);

  useFrame(({ clock, pointer }, delta) => {
    if (!group.current) return;
    const ease = 1 - Math.exp(-3 * delta);
    group.current.rotation.y += (pointer.x * 0.2 - group.current.rotation.y) * ease;
    group.current.rotation.x += (-pointer.y * 0.12 + 0.04 - group.current.rotation.x) * ease;
    group.current.rotation.z = Math.sin(clock.elapsedTime * 0.55) * 0.018;
    group.current.position.y = Math.sin(clock.elapsedTime * 0.75) * 0.045;
  });

  return (
    <group ref={group}>
      <mesh position={[0, 0, -0.23]} rotation={[0, 0, -0.22]}>
        <torusGeometry args={[1.28, 0.018, 8, 96]} />
        <meshStandardMaterial color="#829b79" roughness={0.7} />
      </mesh>
      <mesh position={[0, 0, -0.25]} rotation={[0, 0, 0.35]}>
        <torusGeometry args={[1.38, 0.012, 8, 96]} />
        <meshStandardMaterial color="#c3ccb9" roughness={0.7} />
      </mesh>

      <group>
        <RoundedBox args={[1.48, 2.66, 0.18]} radius={0.22} smoothness={5}>
          <meshStandardMaterial color="#1d2823" metalness={0.58} roughness={0.3} />
        </RoundedBox>
        <RoundedBox args={[1.35, 2.52, 0.025]} radius={0.16} smoothness={5} position={[0, 0, 0.102]}>
          <meshStandardMaterial color="#fbfcf7" roughness={0.82} />
        </RoundedBox>

        <RoundedBox args={[0.38, 0.08, 0.025]} radius={0.04} smoothness={4} position={[0, 1.13, 0.125]}>
          <meshStandardMaterial color="#18211e" />
        </RoundedBox>
        <RoundedBox args={[0.83, 0.045, 0.018]} radius={0.02} smoothness={3} position={[-0.18, 0.78, 0.125]}>
          <meshStandardMaterial color="#bfc9ba" />
        </RoundedBox>
        <RoundedBox args={[1.02, 0.63, 0.025]} radius={0.09} smoothness={4} position={[0, 0.14, 0.135]}>
          <meshStandardMaterial color="#eaf3e3" roughness={0.9} />
        </RoundedBox>
        <RoundedBox args={[0.61, 0.075, 0.02]} radius={0.03} smoothness={3} position={[-0.15, 0.28, 0.16]}>
          <meshStandardMaterial color="#73816f" />
        </RoundedBox>
        <RoundedBox args={[0.79, 0.19, 0.025]} radius={0.045} smoothness={4} position={[-0.1, 0.01, 0.16]}>
          <meshStandardMaterial color="#b7e875" roughness={0.45} />
        </RoundedBox>
        <RoundedBox args={[0.99, 0.36, 0.025]} radius={0.07} smoothness={4} position={[0, -0.48, 0.135]}>
          <meshStandardMaterial color="#ffffff" roughness={0.9} />
        </RoundedBox>
        <RoundedBox args={[0.72, 0.045, 0.018]} radius={0.02} smoothness={3} position={[-0.08, -0.42, 0.16]}>
          <meshStandardMaterial color="#a5afa4" />
        </RoundedBox>
        <RoundedBox args={[0.54, 0.045, 0.018]} radius={0.02} smoothness={3} position={[-0.17, -0.53, 0.16]}>
          <meshStandardMaterial color="#d5dcd2" />
        </RoundedBox>
        <mesh position={[0, -0.97, 0.16]}>
          <circleGeometry args={[0.07, 24]} />
          <meshStandardMaterial color="#8bbd5f" />
        </mesh>
      </group>

      <mesh position={[1.02, -0.97, 0.22]} rotation={[Math.PI / 2, 0.24, 0.2]}>
        <cylinderGeometry args={[0.29, 0.29, 0.09, 40]} />
        <meshStandardMaterial color="#b7e875" metalness={0.38} roughness={0.28} />
      </mesh>
      <mesh position={[0.95, 0.97, 0.28]}>
        <icosahedronGeometry args={[0.12, 1]} />
        <meshStandardMaterial color="#d8efb7" metalness={0.22} roughness={0.25} />
      </mesh>
    </group>
  );
}

export default function ThreeHeroCanvas() {
  return (
    <Canvas
      dpr={[1, 2]}
      camera={{ position: [0, 0, 5.3], fov: 38 }}
      gl={{ alpha: true, antialias: true, powerPreference: 'low-power' }}
      aria-hidden="true"
    >
      <ambientLight intensity={1.35} />
      <directionalLight position={[3, 4, 5]} intensity={2.3} />
      <directionalLight position={[-3, -2, 2]} intensity={0.75} color="#cbf39b" />
      <PhoneModel />
    </Canvas>
  );
}
