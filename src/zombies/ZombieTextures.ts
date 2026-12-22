import * as THREE from 'three';
import { ZombieClassId, ZombieVariantId } from './ZombieTypes';

export type { ZombieVariantId };

export const CLASS_VARIANTS: Record<ZombieClassId, readonly ZombieVariantId[]> = {
  CIVILIAN: [
    'civ_suit',
    'civ_skirt',
    'civ_hoodie_green',
    'civ_flannel',
    'civ_labcoat',
    'civ_worker',
    'civ_hoodie_navy',
    'civ_hazmat'
  ],
  SOLDIER: ['sol_emr', 'sol_officer', 'sol_ghillie', 'sol_nbc'],
  POLICE: ['pol_patrol', 'pol_riot', 'pol_dps', 'pol_sobr'],
  RUNNER: ['run_feral', 'run_one_arm', 'run_ribcage'],
  ARMORED: ['arm_sobr_jug', 'arm_riot_heavy'],
  BRUTE: ['brute_mutant']
};

export interface VariantVisualSpec {
  id: ZombieVariantId;
  skinHex: number;
  torsoHex: number;
  sleeveHex: number;
  pantsHex: number;
  hairHex?: number;
  eyeHex?: number;
  bloodIntensity: number; // 0..1
  headStyle:
    | 'hair'
    | 'long_hair'
    | 'hood'
    | 'hardhat'
    | 'helmet_camo'
    | 'officer_cap'
    | 'police_cap'
    | 'riot_visor'
    | 'balaclava'
    | 'gasmask'
    | 'hazmat_hood'
    | 'ghillie'
    | 'flayed'
    | 'brute';
  torsoStyle:
    | 'suit'
    | 'blouse'
    | 'hoodie'
    | 'plaid'
    | 'labcoat'
    | 'hivis_orange'
    | 'hivis_lime'
    | 'hazmat'
    | 'emr_camo'
    | 'officer_tunic'
    | 'police_tunic'
    | 'sobr_vest'
    | 'ghillie'
    | 'feral_torn'
    | 'ribcage'
    | 'juggernaut'
    | 'brute';
}

export const VARIANT_SPECS: Record<ZombieVariantId, VariantVisualSpec> = {
  civ_suit: {
    id: 'civ_suit',
    skinHex: 0x737d6b,
    torsoHex: 0x2a313b,
    sleeveHex: 0x2a313b,
    pantsHex: 0x2a3a4a,
    hairHex: 0x3b2f26,
    bloodIntensity: 0.45,
    headStyle: 'hair',
    torsoStyle: 'suit'
  },
  civ_skirt: {
    id: 'civ_skirt',
    skinHex: 0x7d8474,
    torsoHex: 0x9b9994,
    sleeveHex: 0x7d8474,
    pantsHex: 0x2d3238,
    hairHex: 0x231d1a,
    bloodIntensity: 0.72,
    headStyle: 'long_hair',
    torsoStyle: 'blouse'
  },
  civ_hoodie_green: {
    id: 'civ_hoodie_green',
    skinHex: 0x748069,
    torsoHex: 0x3e5237,
    sleeveHex: 0x3e5237,
    pantsHex: 0x2b333d,
    hairHex: 0x5c4734,
    bloodIntensity: 0.5,
    headStyle: 'hair',
    torsoStyle: 'hoodie'
  },
  civ_flannel: {
    id: 'civ_flannel',
    skinHex: 0x76826b,
    torsoHex: 0x384354,
    sleeveHex: 0x384354,
    pantsHex: 0x252a30,
    hairHex: 0x3a2f28,
    bloodIntensity: 0.55,
    headStyle: 'hair',
    torsoStyle: 'plaid'
  },
  civ_labcoat: {
    id: 'civ_labcoat',
    skinHex: 0x7e8777,
    torsoHex: 0xbcbab5,
    sleeveHex: 0xbcbab5,
    pantsHex: 0x282d33,
    hairHex: 0x453b32,
    bloodIntensity: 0.85,
    headStyle: 'hair',
    torsoStyle: 'labcoat'
  },
  civ_worker: {
    id: 'civ_worker',
    skinHex: 0x757f6c,
    torsoHex: 0xc25b1d,
    sleeveHex: 0x364457,
    pantsHex: 0x2b3b4e,
    hairHex: 0xd1651b,
    bloodIntensity: 0.42,
    headStyle: 'hardhat',
    torsoStyle: 'hivis_orange'
  },
  civ_hoodie_navy: {
    id: 'civ_hoodie_navy',
    skinHex: 0x727e6a,
    torsoHex: 0x26354d,
    sleeveHex: 0x26354d,
    pantsHex: 0x25282e,
    hairHex: 0x26354d,
    bloodIntensity: 0.45,
    headStyle: 'hood',
    torsoStyle: 'hoodie'
  },
  civ_hazmat: {
    id: 'civ_hazmat',
    skinHex: 0x7c856e,
    torsoHex: 0xc9a227,
    sleeveHex: 0xc9a227,
    pantsHex: 0xb58f20,
    hairHex: 0xc9a227,
    bloodIntensity: 0.65,
    headStyle: 'hazmat_hood',
    torsoStyle: 'hazmat'
  },
  sol_emr: {
    id: 'sol_emr',
    skinHex: 0x6b775b,
    torsoHex: 0x495739,
    sleeveHex: 0x495739,
    pantsHex: 0x3d4a30,
    hairHex: 0x36422b,
    bloodIntensity: 0.45,
    headStyle: 'helmet_camo',
    torsoStyle: 'emr_camo'
  },
  sol_officer: {
    id: 'sol_officer',
    skinHex: 0x737e64,
    torsoHex: 0x4a5438,
    sleeveHex: 0x4a5438,
    pantsHex: 0x3f472f,
    hairHex: 0x434d33,
    bloodIntensity: 0.45,
    headStyle: 'officer_cap',
    torsoStyle: 'officer_tunic'
  },
  sol_ghillie: {
    id: 'sol_ghillie',
    skinHex: 0x5c684b,
    torsoHex: 0x4b5936,
    sleeveHex: 0x4b5936,
    pantsHex: 0x3e4b2c,
    hairHex: 0x465432,
    bloodIntensity: 0.35,
    headStyle: 'ghillie',
    torsoStyle: 'ghillie'
  },
  sol_nbc: {
    id: 'sol_nbc',
    skinHex: 0x687358,
    torsoHex: 0x4c5a3a,
    sleeveHex: 0x4c5a3a,
    pantsHex: 0x3f4b30,
    hairHex: 0x37422a,
    bloodIntensity: 0.4,
    headStyle: 'gasmask',
    torsoStyle: 'emr_camo'
  },
  pol_patrol: {
    id: 'pol_patrol',
    skinHex: 0x737f69,
    torsoHex: 0x223047,
    sleeveHex: 0x223047,
    pantsHex: 0x1b2434,
    hairHex: 0x1e2b40,
    bloodIntensity: 0.48,
    headStyle: 'police_cap',
    torsoStyle: 'police_tunic'
  },
  pol_riot: {
    id: 'pol_riot',
    skinHex: 0x6d7863,
    torsoHex: 0x1f2633,
    sleeveHex: 0x1f2633,
    pantsHex: 0x181d26,
    hairHex: 0x1d222b,
    bloodIntensity: 0.38,
    headStyle: 'riot_visor',
    torsoStyle: 'juggernaut'
  },
  pol_dps: {
    id: 'pol_dps',
    skinHex: 0x74806a,
    torsoHex: 0x24334b,
    sleeveHex: 0x24334b,
    pantsHex: 0x1c2638,
    hairHex: 0x212f45,
    bloodIntensity: 0.45,
    headStyle: 'police_cap',
    torsoStyle: 'hivis_lime'
  },
  pol_sobr: {
    id: 'pol_sobr',
    skinHex: 0x6c7762,
    torsoHex: 0x222428,
    sleeveHex: 0x222428,
    pantsHex: 0x1b1d21,
    hairHex: 0x1d1f24,
    bloodIntensity: 0.4,
    headStyle: 'balaclava',
    torsoStyle: 'sobr_vest'
  },
  run_feral: {
    id: 'run_feral',
    skinHex: 0x786f66,
    torsoHex: 0x725b56,
    sleeveHex: 0x786f66,
    pantsHex: 0x353230,
    hairHex: 0x3b2f29,
    bloodIntensity: 0.92,
    headStyle: 'hair',
    torsoStyle: 'feral_torn'
  },
  run_one_arm: {
    id: 'run_one_arm',
    skinHex: 0x74776c,
    torsoHex: 0x6b6760,
    sleeveHex: 0x74776c,
    pantsHex: 0x363432,
    hairHex: 0x3a2e27,
    bloodIntensity: 0.88,
    headStyle: 'hair',
    torsoStyle: 'feral_torn'
  },
  run_ribcage: {
    id: 'run_ribcage',
    skinHex: 0x7a332d,
    torsoHex: 0x6e231e,
    sleeveHex: 0x7a332d,
    pantsHex: 0x5c2420,
    hairHex: 0x4d1b18,
    eyeHex: 0xff6d00,
    bloodIntensity: 0.96,
    headStyle: 'flayed',
    torsoStyle: 'ribcage'
  },
  arm_sobr_jug: {
    id: 'arm_sobr_jug',
    skinHex: 0x636b59,
    torsoHex: 0x26292e,
    sleeveHex: 0x2b2e34,
    pantsHex: 0x1f2226,
    hairHex: 0x22252a,
    bloodIntensity: 0.35,
    headStyle: 'riot_visor',
    torsoStyle: 'juggernaut'
  },
  arm_riot_heavy: {
    id: 'arm_riot_heavy',
    skinHex: 0x66705d,
    torsoHex: 0x2f343b,
    sleeveHex: 0x272c33,
    pantsHex: 0x21252b,
    hairHex: 0x272c33,
    bloodIntensity: 0.42,
    headStyle: 'balaclava',
    torsoStyle: 'juggernaut'
  },
  brute_mutant: {
    id: 'brute_mutant',
    skinHex: 0x685a50,
    torsoHex: 0x685a50,
    sleeveHex: 0x685a50,
    pantsHex: 0x33302c,
    hairHex: 0x4d4038,
    eyeHex: 0xffab00,
    bloodIntensity: 0.68,
    headStyle: 'brute',
    torsoStyle: 'brute'
  }
};

/**
 * Remaps the 6 faces of a BoxGeometry onto a 64x64 pixel-art quadrant atlas:
 * - Face 5 (-Z front): top-left [0..32, 0..32]
 * - Face 4 (+Z back): top-right [32..64, 0..32]
 * - Faces 0,1 (+X/-X sides): bottom-left [0..32, 32..64]
 * - Faces 2,3 (+Y/-Y top/bottom): bottom-right [32..64, 32..64]
 */
export function applyAtlasUVs(geo: THREE.BoxGeometry): THREE.BoxGeometry {
  const uv = geo.attributes.uv;
  if (!uv) return geo;

  const pad = 0.3 / 64;
  const setQuad = (
    faceIdx: number,
    u0: number,
    vBot: number,
    u1: number,
    vTop: number
  ): void => {
    const base = faceIdx * 4;
    // Verified Three.js BoxGeometry UV order per face: TL(0,1), TR(1,1), BL(0,0), BR(1,0)
    uv.setXY(base + 0, u0 + pad, vTop - pad);
    uv.setXY(base + 1, u1 - pad, vTop - pad);
    uv.setXY(base + 2, u0 + pad, vBot + pad);
    uv.setXY(base + 3, u1 - pad, vBot + pad);
  };

  setQuad(5, 0.0, 0.5, 0.5, 1.0); // Front (-Z)
  setQuad(4, 0.5, 0.5, 1.0, 1.0); // Back (+Z)
  setQuad(0, 0.0, 0.0, 0.5, 0.5); // Right (+X)
  setQuad(1, 0.0, 0.0, 0.5, 0.5); // Left (-X)
  setQuad(2, 0.5, 0.0, 1.0, 0.5); // Top (+Y)
  setQuad(3, 0.5, 0.0, 1.0, 0.5); // Bottom (-Y)
  uv.needsUpdate = true;
  return geo;
}

function hexToRgb(hex: number): [number, number, number] {
  return [(hex >> 16) & 255, (hex >> 8) & 255, hex & 255];
}

function rgba(r: number, g: number, b: number, a = 1): string {
  return `rgba(${Math.max(0, Math.min(255, r | 0))},${Math.max(0, Math.min(255, g | 0))},${Math.max(0, Math.min(255, b | 0))},${a})`;
}

function fillPixelNoise(
  ctx: CanvasRenderingContext2D,
  ox: number,
  oy: number,
  w: number,
  h: number,
  baseHex: number,
  seed: number,
  step = 2,
  variance = 18
): void {
  const [br, bg, bb] = hexToRgb(baseHex);
  for (let py = 0; py < h; py += step) {
    for (let px = 0; px < w; px += step) {
      const n = (((px * 37 + py * 73 + seed * 19) & 31) / 31 - 0.5) * 2 * variance;
      ctx.fillStyle = rgba(br + n, bg + n, bb + n);
      ctx.fillRect(ox + px, oy + py, step, step);
    }
  }
}

function makePixelTexture(
  draw: (ctx: CanvasRenderingContext2D) => void,
  trackedTextures: THREE.Texture[]
): THREE.CanvasTexture | null {
  if (typeof document === 'undefined') return null;
  const canvas = document.createElement('canvas');
  canvas.width = 64;
  canvas.height = 64;
  const ctx = canvas.getContext('2d');
  if (!ctx) return null;
  ctx.imageSmoothingEnabled = false;
  draw(ctx);

  const tex = new THREE.CanvasTexture(canvas);
  tex.magFilter = THREE.NearestFilter;
  tex.minFilter = THREE.NearestFilter;
  tex.generateMipmaps = false;
  tex.colorSpace = THREE.SRGBColorSpace;
  trackedTextures.push(tex);
  return tex;
}

export function createHeadAtlasMaterial(
  spec: VariantVisualSpec,
  seed: number,
  trackedMats: THREE.Material[],
  trackedTex: THREE.Texture[]
): THREE.MeshLambertMaterial {
  const tex = makePixelTexture((ctx) => {
    // Base decayed skin across all 4 quadrants
    fillPixelNoise(ctx, 0, 0, 64, 64, spec.skinHex, seed + 3, 2, 16);

    const eyeColor = rgba(...hexToRgb(spec.eyeHex ?? 0xffd54f));
    const socketColor = 'rgba(20, 14, 14, 0.9)';
    const mouthColor = 'rgba(72, 14, 14, 0.92)';
    const hairRgb = hexToRgb(spec.hairHex ?? 0x3b2f26);

    // Front quadrant (0, 0, 32, 32)
    // Dark hollow sockets + glowing yellow zombie eyes
    ctx.fillStyle = socketColor;
    ctx.fillRect(5, 11, 7, 5);
    ctx.fillRect(20, 11, 7, 5);
    ctx.fillStyle = eyeColor;
    ctx.fillRect(7, 13, 3, 2);
    ctx.fillRect(22, 13, 3, 2);

    // Bloodied mouth & jaw grime
    ctx.fillStyle = mouthColor;
    ctx.fillRect(9, 21, 14, 5);
    ctx.fillStyle = 'rgba(180, 168, 145, 0.85)';
    ctx.fillRect(10, 22, 2, 2);
    ctx.fillRect(15, 22, 2, 2);
    ctx.fillRect(20, 22, 2, 2);

    if (spec.bloodIntensity > 0.5) {
      ctx.fillStyle = 'rgba(115, 18, 18, 0.72)';
      ctx.fillRect(10, 26, 4, 5);
      ctx.fillRect(18, 25, 3, 5);
    }

    // Style-specific headwear / mask / hair across quadrants
    if (spec.headStyle === 'hair' || spec.headStyle === 'long_hair') {
      fillPixelNoise(ctx, 32, 32, 32, 32, spec.hairHex ?? 0x3b2f26, seed + 7, 2, 12); // Top hair
      fillPixelNoise(ctx, 32, 0, 32, 24, spec.hairHex ?? 0x3b2f26, seed + 8, 2, 12); // Back hair
      if (spec.headStyle === 'long_hair') {
        fillPixelNoise(ctx, 32, 0, 32, 32, spec.hairHex ?? 0x231d1a, seed + 9, 2, 10);
        fillPixelNoise(ctx, 0, 32, 14, 28, spec.hairHex ?? 0x231d1a, seed + 10, 2, 10);
      }
      // Bangs on front top
      ctx.fillStyle = rgba(...hairRgb);
      ctx.fillRect(0, 0, 32, 7);
      ctx.fillRect(2, 7, 6, 3);
      ctx.fillRect(22, 7, 8, 3);
    } else if (spec.headStyle === 'hood' || spec.headStyle === 'hazmat_hood') {
      const hoodHex = spec.hairHex ?? spec.torsoHex;
      fillPixelNoise(ctx, 32, 0, 32, 32, hoodHex, seed + 11, 2, 14);
      fillPixelNoise(ctx, 0, 32, 32, 32, hoodHex, seed + 12, 2, 14);
      fillPixelNoise(ctx, 32, 32, 32, 32, hoodHex, seed + 13, 2, 14);
      ctx.fillStyle = rgba(...hexToRgb(hoodHex));
      ctx.fillRect(0, 0, 32, 6);
      ctx.fillRect(0, 0, 4, 32);
      ctx.fillRect(28, 0, 4, 32);
      if (spec.headStyle === 'hazmat_hood') {
        // Dark protective visor around glowing eyes
        ctx.fillStyle = 'rgba(20, 26, 32, 0.88)';
        ctx.fillRect(4, 7, 24, 14);
        ctx.fillStyle = eyeColor;
        ctx.fillRect(8, 13, 3, 2);
        ctx.fillRect(21, 13, 3, 2);
      }
    } else if (
      spec.headStyle === 'balaclava' ||
      spec.headStyle === 'gasmask' ||
      spec.headStyle === 'riot_visor'
    ) {
      // Tactical mask / balaclava wrapping lower face & back
      fillPixelNoise(ctx, 32, 0, 32, 32, 0x1e2226, seed + 15, 2, 8);
      fillPixelNoise(ctx, 0, 32, 32, 32, 0x1e2226, seed + 16, 2, 8);
      ctx.fillStyle = 'rgba(26, 30, 34, 0.94)';
      ctx.fillRect(0, 17, 32, 15);
      ctx.fillRect(0, 0, 32, 8);
      if (spec.headStyle === 'gasmask') {
        ctx.fillStyle = '#15181b';
        ctx.fillRect(5, 10, 9, 8);
        ctx.fillRect(18, 10, 9, 8);
        ctx.fillStyle = '#39464d';
        ctx.fillRect(7, 12, 5, 4);
        ctx.fillRect(20, 12, 5, 4);
        ctx.fillStyle = '#25292e';
        ctx.fillRect(12, 19, 8, 9);
      }
    } else if (spec.headStyle === 'ghillie') {
      fillPixelNoise(ctx, 0, 0, 64, 64, 0x455431, seed + 20, 2, 22);
      // Draped moss overhang over face with peeking eyes
      ctx.fillStyle = 'rgba(22, 26, 18, 0.85)';
      ctx.fillRect(5, 11, 22, 7);
      ctx.fillStyle = eyeColor;
      ctx.fillRect(8, 13, 3, 2);
      ctx.fillRect(21, 13, 3, 2);
    } else if (spec.headStyle === 'flayed') {
      ctx.fillStyle = 'rgba(135, 32, 28, 0.72)';
      ctx.fillRect(4, 18, 24, 12);
      ctx.fillStyle = 'rgba(205, 195, 175, 0.85)';
      ctx.fillRect(10, 21, 12, 4);
    } else if (spec.headStyle === 'brute') {
      // Heavy brow ridge & snarling maw
      ctx.fillStyle = 'rgba(38, 28, 24, 0.9)';
      ctx.fillRect(3, 8, 26, 4);
      ctx.fillRect(7, 20, 18, 7);
      ctx.fillStyle = '#e5dcc5';
      ctx.fillRect(8, 20, 3, 3);
      ctx.fillRect(21, 20, 3, 3);
      ctx.fillStyle = eyeColor;
      ctx.fillRect(7, 13, 4, 2);
      ctx.fillRect(21, 13, 4, 2);
    }
  }, trackedTex);

  const mat = new THREE.MeshLambertMaterial({
    color: tex ? 0xffffff : spec.skinHex,
    map: tex
  });
  trackedMats.push(mat);
  return mat;
}

export function createTorsoAtlasMaterial(
  spec: VariantVisualSpec,
  seed: number,
  trackedMats: THREE.Material[],
  trackedTex: THREE.Texture[]
): THREE.MeshLambertMaterial {
  const tex = makePixelTexture((ctx) => {
    fillPixelNoise(ctx, 0, 0, 64, 64, spec.torsoHex, seed + 31, 2, 14);

    // Subtle torso edge shading (pixel-voxel bevel)
    for (const [qx, qy] of [
      [0, 0],
      [32, 0],
      [0, 32]
    ]) {
      ctx.fillStyle = 'rgba(0,0,0,0.16)';
      ctx.fillRect(qx, qy, 32, 2);
      ctx.fillRect(qx, qy + 30, 32, 2);
      ctx.fillRect(qx, qy, 2, 32);
      ctx.fillRect(qx + 30, qy, 2, 32);
    }

    // Front chest details inside (0, 0, 32, 32)
    if (spec.torsoStyle === 'suit') {
      ctx.fillStyle = '#cfd4da';
      ctx.fillRect(12, 2, 8, 12);
      ctx.fillStyle = '#5c1f24';
      ctx.fillRect(15, 4, 2, 12);
    } else if (spec.torsoStyle === 'plaid') {
      ctx.fillStyle = 'rgba(24, 30, 40, 0.58)';
      for (let x = 4; x < 32; x += 6) ctx.fillRect(x, 0, 2, 32);
      for (let y = 4; y < 32; y += 6) ctx.fillRect(0, y, 32, 2);
    } else if (spec.torsoStyle === 'labcoat') {
      ctx.fillStyle = 'rgba(55, 65, 75, 0.6)';
      ctx.fillRect(15, 2, 2, 30);
      ctx.fillStyle = '#731919';
      ctx.fillRect(6, 8, 7, 6);
      ctx.fillRect(18, 16, 8, 7);
    } else if (spec.torsoStyle === 'hivis_orange' || spec.torsoStyle === 'hivis_lime') {
      const vest = spec.torsoStyle === 'hivis_lime' ? '#99b82c' : '#d6661a';
      ctx.fillStyle = vest;
      ctx.fillRect(2, 2, 28, 28);
      ctx.fillRect(34, 2, 28, 28);
      // Reflective grey-silver safety stripes
      ctx.fillStyle = '#cdd6dc';
      ctx.fillRect(2, 10, 28, 3);
      ctx.fillRect(2, 21, 28, 3);
      ctx.fillRect(34, 10, 28, 3);
      ctx.fillRect(34, 21, 28, 3);
      if (spec.torsoStyle === 'hivis_lime') {
        // Dark navy collar/shirt peeking at neck
        ctx.fillStyle = '#1f2d42';
        ctx.fillRect(11, 0, 10, 8);
      }
    } else if (spec.torsoStyle === 'hazmat') {
      // Zipper + black biohazard symbol on chest & back
      ctx.fillStyle = '#252628';
      ctx.fillRect(15, 2, 2, 28);
      ctx.fillRect(11, 9, 10, 8);
      ctx.fillStyle = '#c9a227';
      ctx.fillRect(14, 12, 4, 2);
      // Blood smears on yellow hazmat
      ctx.fillStyle = 'rgba(122, 18, 18, 0.78)';
      ctx.fillRect(5, 16, 6, 8);
      ctx.fillRect(20, 6, 6, 7);
    } else if (spec.torsoStyle === 'emr_camo' || spec.torsoStyle === 'ghillie') {
      fillPixelNoise(ctx, 0, 0, 64, 64, spec.torsoHex, seed + 44, 2, 24);
      // Digital camo blotches + tactical mag pouches
      ctx.fillStyle = '#27301e';
      ctx.fillRect(4, 16, 6, 8);
      ctx.fillRect(13, 16, 6, 8);
      ctx.fillRect(22, 16, 6, 8);
      ctx.fillStyle = '#1b2016';
      ctx.fillRect(2, 24, 28, 3);
    } else if (spec.torsoStyle === 'officer_tunic') {
      ctx.fillStyle = '#8b1e1e';
      ctx.fillRect(10, 2, 4, 5);
      ctx.fillRect(18, 2, 4, 5);
      ctx.fillStyle = '#d4af37';
      ctx.fillRect(5, 9, 6, 3);
      ctx.fillRect(15, 8, 2, 14);
      ctx.fillRect(14, 22, 4, 3);
    } else if (spec.torsoStyle === 'police_tunic') {
      ctx.fillStyle = '#cfd4d8';
      ctx.fillRect(12, 2, 8, 5);
      ctx.fillStyle = '#151c26';
      ctx.fillRect(15, 5, 2, 14);
      ctx.fillStyle = '#d4af37';
      ctx.fillRect(20, 8, 4, 4);
    } else if (spec.torsoStyle === 'sobr_vest' || spec.torsoStyle === 'juggernaut') {
      ctx.fillStyle = '#181a1e';
      ctx.fillRect(3, 5, 26, 22);
      ctx.fillStyle = '#33373e';
      ctx.fillRect(5, 7, 22, 6);
      ctx.fillRect(5, 16, 10, 8);
      ctx.fillRect(17, 16, 10, 8);
      if (spec.torsoStyle === 'sobr_vest') {
        // White "СОБР" chest patch
        ctx.fillStyle = '#e8ecef';
        ctx.fillRect(7, 8, 18, 4);
      }
    } else if (spec.torsoStyle === 'ribcage') {
      // Exposed ivory ribcage over crimson gore
      ctx.fillStyle = '#4f1210';
      ctx.fillRect(6, 4, 20, 24);
      ctx.fillStyle = '#cfc3ad';
      for (let ry = 6; ry <= 20; ry += 5) {
        ctx.fillRect(7, ry, 7, 2);
        ctx.fillRect(18, ry, 7, 2);
      }
      ctx.fillRect(15, 5, 2, 18);
    } else if (spec.torsoStyle === 'feral_torn' || spec.torsoStyle === 'brute') {
      ctx.fillStyle = 'rgba(110, 20, 18, 0.78)';
      ctx.fillRect(6, 7, 9, 10);
      ctx.fillRect(16, 14, 8, 9);
    }

    // Randomize realistic pixel blood splatters proportional to bloodIntensity
    if (spec.bloodIntensity > 0.35) {
      const splatters = Math.round(spec.bloodIntensity * 7);
      ctx.fillStyle = 'rgba(108, 16, 16, 0.72)';
      for (let i = 0; i < splatters; i++) {
        const bx = 4 + ((seed * 17 + i * 29) % 20);
        const by = 4 + ((seed * 31 + i * 19) % 22);
        ctx.fillRect(bx, by, 3, 4);
      }
    }
  }, trackedTex);

  const mat = new THREE.MeshLambertMaterial({
    color: tex ? 0xffffff : spec.torsoHex,
    map: tex
  });
  trackedMats.push(mat);
  return mat;
}

export function createPixelFabricMaterial(
  baseHex: number,
  seed: number,
  bloodIntensity: number,
  trackedMats: THREE.Material[],
  trackedTex: THREE.Texture[]
): THREE.MeshLambertMaterial {
  const tex = makePixelTexture((ctx) => {
    fillPixelNoise(ctx, 0, 0, 64, 64, baseHex, seed, 4, 16);
    if (bloodIntensity > 0.55) {
      ctx.fillStyle = 'rgba(105, 18, 18, 0.62)';
      ctx.fillRect(8, 36, 14, 18);
      ctx.fillRect(40, 42, 12, 14);
    }
  }, trackedTex);

  const mat = new THREE.MeshLambertMaterial({
    color: tex ? 0xffffff : baseHex,
    map: tex
  });
  trackedMats.push(mat);
  return mat;
}

export function createPoliceShieldMaterial(
  label: 'ПОЛИЦИЯ' | 'СОБР',
  trackedMats: THREE.Material[],
  trackedTex: THREE.Texture[]
): THREE.MeshLambertMaterial {
  const tex = makePixelTexture((ctx) => {
    fillPixelNoise(ctx, 0, 0, 64, 64, 0x22262c, 91, 2, 10);
    // Border & viewport slit
    ctx.fillStyle = '#14171a';
    ctx.fillRect(0, 0, 64, 4);
    ctx.fillRect(0, 60, 64, 4);
    ctx.fillRect(0, 0, 4, 64);
    ctx.fillRect(60, 0, 4, 64);
    ctx.fillStyle = '#384654';
    ctx.fillRect(10, 7, 44, 7);

    // White stencil lettering across center
    ctx.fillStyle = '#e8edf2';
    ctx.font = 'bold 11px monospace';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText(label, 32, 30);
    ctx.fillText(label, 32, 30);
  }, trackedTex);

  const mat = new THREE.MeshLambertMaterial({
    color: tex ? 0xffffff : 0x22262c,
    map: tex
  });
  trackedMats.push(mat);
  return mat;
}
