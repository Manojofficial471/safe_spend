import * as THREE from 'three';

/** Sunshine yellow: for what you touch. Coins are a deeper gold. */
export const SUN = '#FFC928';
const GOLD = '#EBB04C';
const SHADE = '#8A5E14';
const INK = '#1C1D20';

const cssFont = (name: string, fallback: string) =>
  getComputedStyle(document.documentElement).getPropertyValue(name).trim() || fallback;

/** Paints a coin face twice: once in colour, once as a height map to emboss it. */
function face(draw: (c: CanvasRenderingContext2D, ink: string, soft: string) => void, size: number) {
  const make = (base: string, ink: string, soft: string, srgb: boolean) => {
    const cv = document.createElement('canvas');
    cv.width = cv.height = size;
    const c = cv.getContext('2d')!;
    c.fillStyle = base;
    c.fillRect(0, 0, size, size);
    c.scale(size / 1000, size / 1000);
    c.translate(500, 500);
    draw(c, ink, soft);
    const t = new THREE.CanvasTexture(cv);
    if (srgb) t.colorSpace = THREE.SRGBColorSpace;
    t.anisotropy = 8;
    return t;
  };
  return { map: make(GOLD, INK, SHADE, true), bump: make('#808080', '#ffffff', '#e8e8e8', false) };
}

function rim(c: CanvasRenderingContext2D, soft: string) {
  c.strokeStyle = soft;
  c.lineWidth = 7;
  c.beginPath();
  c.arc(0, 0, 408, 0, 7);
  c.stroke();
  c.lineWidth = 4;
  c.beginPath();
  c.arc(0, 0, 306, 0, 7);
  c.stroke();
}

/** Letters set around the rim, like a real coin's legend. */
function legend(c: CanvasRenderingContext2D, color: string) {
  const latin = cssFont('--font-anek', 'system-ui');
  const tamil = cssFont('--font-anek-tamil', 'system-ui');
  c.fillStyle = color;
  c.textAlign = 'center';
  c.textBaseline = 'middle';
  const put = (text: string, from: number, font: string, gap: number) => {
    c.font = font;
    // Grapheme clusters, so Tamil vowel signs stay with their letters.
    const parts = [...new Intl.Segmenter('ta', { granularity: 'grapheme' }).segment(text)].map((s) => s.segment);
    let a = from;
    for (const g of parts) {
      const w = (c.measureText(g).width + gap) / 356;
      c.save();
      c.rotate(a + w / 2);
      c.fillText(g, 0, -356);
      c.restore();
      a += w;
    }
    return a;
  };
  const L = `800 66px ${latin}`;
  const T = `800 56px ${tamil}`;
  // Name, dot, Tamil name, dot, twice around with equal gaps.
  const words: [string, string, number][] = [['KAASUWISE', L, 12], ['காசுவைஸ்', T, 9]];
  const widths = words.map(([t, f, g]) => {
    c.font = f;
    return [...new Intl.Segmenter('ta', { granularity: 'grapheme' }).segment(t)].reduce((w, s) => w + c.measureText(s.segment).width + g, 0) / 356;
  });
  const gap = (Math.PI * 2 - 2 * (widths[0] + widths[1])) / 4;
  let a = -widths[0] / 2;
  for (let i = 0; i < 4; i++) {
    const [t, f, g] = words[i % 2];
    a = put(t, a, f, g);
    c.save();
    c.rotate(a + gap / 2);
    c.beginPath();
    c.arc(0, -356, 11, 0, 7);
    c.fill();
    c.restore();
    a += gap;
  }
}

export interface CoinKit {
  geometry: THREE.BufferGeometry;
  /** [edge, front, back] to match the geometry's groups. */
  materials: THREE.Material[];
  /** Front on both sides, for loose change. */
  loose: THREE.Material[];
}

let kit: CoinKit | null = null;

/** A coin of radius 1 facing +z: reeded edge, raised rim, ₹ on one side and a clock on the other. */
export function coinKit(): CoinKit {
  if (kit) return kit;
  const latin = cssFont('--font-anek', 'system-ui');

  const front = face((c, ink, soft) => {
    rim(c, soft);
    legend(c, soft);
    c.fillStyle = ink;
    c.font = `800 430px ${latin}`;
    c.textAlign = 'center';
    c.textBaseline = 'alphabetic';
    const m = c.measureText('₹');
    c.fillText('₹', 0, (m.actualBoundingBoxAscent - m.actualBoundingBoxDescent) / 2);
  }, 1536);

  const back = face((c, ink, soft) => {
    c.scale(-1, 1); // seen from behind
    rim(c, soft);
    c.strokeStyle = ink;
    c.lineCap = 'round';
    for (let i = 0; i < 60; i++) {
      const big = i % 5 === 0;
      c.save();
      c.rotate((i / 60) * Math.PI * 2);
      c.lineWidth = big ? 20 : 6;
      c.beginPath();
      c.moveTo(0, -392);
      c.lineTo(0, big ? -318 : -364);
      c.stroke();
      c.restore();
    }
  }, 1024);

  // Reeded cylinder with a raised rim on both faces.
  const T = 0.085;
  const profile = [
    [0, T - 0.02],
    [0.87, T - 0.02],
    [0.895, T],
    [0.965, T],
    [1, T - 0.03],
  ];
  const ring = [...profile, ...[...profile].reverse().map(([r, z]) => [r, -z])];
  const SEG = 320;
  const pos: number[] = [];
  const uv: number[] = [];
  const idx: number[] = [];
  const groups: [number, number, number][] = [];
  ring.forEach(([r, z]) => {
    for (let i = 0; i <= SEG; i++) {
      const a = (i / SEG) * Math.PI * 2;
      const ridge = r > 0.99 && i % 2 ? 0.9955 : 1;
      const x = Math.cos(a) * r * ridge;
      const y = Math.sin(a) * r * ridge;
      pos.push(x, y, z);
      uv.push(x / 2 + 0.5, y / 2 + 0.5);
    }
  });
  const band = (j: number) => {
    for (let i = 0; i < SEG; i++) {
      const a = j * (SEG + 1) + i;
      const b = a + SEG + 1;
      idx.push(a, b, a + 1, b, b + 1, a + 1);
    }
  };
  const bands: [number[], number][] = [
    [[0], 1], // front face
    [[1, 2, 3, 4, 5, 6, 7], 0], // rim and edge
    [[8], 2], // back face
  ];
  for (const [js, mat] of bands) {
    const start = idx.length;
    js.forEach(band);
    groups.push([start, idx.length - start, mat]);
  }
  const indexed = new THREE.BufferGeometry();
  indexed.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  indexed.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
  indexed.setIndex(idx);
  // Split vertices so the rim and reeding keep crisp, struck-metal edges.
  const geometry = indexed.toNonIndexed();
  geometry.computeVertexNormals();
  groups.forEach(([s, n, m]) => geometry.addGroup(s, n, m));

  // Polished gold: mostly reflection, with a little of its own light so it never goes black.
  const metal = { color: '#ffffff', metalness: 0.75, roughness: 0.36, envMapIntensity: 0.9, emissive: '#ffffff', emissiveIntensity: 0.34 } as const;
  const edge = new THREE.MeshStandardMaterial({ ...metal, color: GOLD, emissive: GOLD, emissiveIntensity: 0.22, metalness: 0.9 });
  const f = new THREE.MeshStandardMaterial({ ...metal, map: front.map, emissiveMap: front.map, bumpMap: front.bump, bumpScale: 2 });
  const b = new THREE.MeshStandardMaterial({ ...metal, map: back.map, emissiveMap: back.map, bumpMap: back.bump, bumpScale: 2 });
  // The ₹ side again for the back of loose change, flipped so it reads the right way round.
  const flip = (t: THREE.Texture) => {
    const c = t.clone();
    c.wrapS = THREE.RepeatWrapping;
    c.repeat.x = -1;
    c.offset.x = 1;
    return c;
  };
  const turned = flip(front.map);
  const r = new THREE.MeshStandardMaterial({ ...metal, map: turned, emissiveMap: turned, bumpMap: flip(front.bump), bumpScale: 2 });
  kit = { geometry, materials: [edge, f, b], loose: [edge, f, r] };
  return kit;
}
