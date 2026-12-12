'use client';

import { useMemo, useRef } from 'react';
import * as THREE from 'three';
import { useFrame, useThree } from '@react-three/fiber';
import { director } from '@/lib/director';
import { money, smooth } from '@/lib/money';
import { Painter } from '@/phone/painter';
import { Glass, JAR_R } from './Glass';
import { flight, jar, savedAt } from './flight';

const TOTAL = 38320; // what the phone's home screen says is left

/** The jar the coins are saved in, halfway between two scenes. Its label counts what is inside. */
export function SaveJar() {
  const group = useRef<THREE.Group>(null!);
  const { viewport } = useThree();
  const shown = useRef('');

  const label = useMemo(() => {
    const cv = document.createElement('canvas');
    cv.width = 768;
    cv.height = 384;
    const font = getComputedStyle(document.documentElement).getPropertyValue('--font-anek').trim() || 'system-ui';
    const p = new Painter(cv.getContext('2d')!, font);
    const tex = new THREE.CanvasTexture(cv);
    tex.colorSpace = THREE.SRGBColorSpace;
    tex.anisotropy = 8;
    const write = (amount: string) => {
      p.ctx.fillStyle = '#F2F4F1';
      p.ctx.fillRect(0, 0, 768, 384);
      p.ctx.strokeStyle = '#1C1D20';
      p.ctx.lineWidth = 8;
      p.ctx.strokeRect(20, 20, 728, 344);
      p.text('Saved', 384, 136, { size: 84, weight: 600, color: '#565A5E', align: 'center' });
      p.text(amount, 384, 290, { size: 160, weight: 800, color: '#1C1D20', align: 'center', ls: -4 });
      tex.needsUpdate = true;
    };
    return { tex, write };
  }, []);

  useFrame((state) => {
    const { k } = flight;
    const g = group.current;
    g.visible = k > 0 && director.fx === 'save' && !director.reduced;
    if (!g.visible) return;
    const t = state.clock.elapsedTime;
    const size = 0.78 * Math.min(1, viewport.width / 5);
    const up = smooth(0, 0.14, k) * (1 - smooth(0.86, 1, k));
    const x = (flight.a.elements[12] + flight.b.elements[12]) / 2;
    g.position.set(x, -2.35 - (1 - up) * 3.6, 0.9);
    // A good shake once everything is in.
    const shake = smooth(0.43, 0.46, k) * (1 - smooth(0.53, 0.57, k));
    g.rotation.set(0.06, Math.sin(t * 0.9) * 0.08, Math.sin(k * 190) * 0.07 * shake);
    g.scale.setScalar(size);
    jar.copy(g, false);
    jar.updateMatrix();

    const amount = money(k > 0.5 ? TOTAL : Math.round((TOTAL * savedAt()) / 10) * 10);
    if (amount !== shown.current) label.write((shown.current = amount));
  });

  return (
    <group ref={group} visible={false}>
      <Glass />
      <mesh position={[0, 1.2, 0]} renderOrder={6}>
        <cylinderGeometry args={[JAR_R + 0.11, JAR_R + 0.11, 0.8, 32, 1, true, -0.6, 1.2]} />
        <meshBasicMaterial map={label.tex} toneMapped={false} />
      </mesh>
    </group>
  );
}
