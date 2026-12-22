import * as THREE from 'three';

export interface ProceduralPbrMapPair {
  map: THREE.CanvasTexture | null;
  bumpMap: THREE.CanvasTexture | null;
  roughnessMap?: THREE.CanvasTexture | null;
  dispose: () => void;
}

function makeTexture(
  size: number,
  repeatX: number,
  repeatY: number,
  srgb: boolean,
  draw: (ctx: CanvasRenderingContext2D, s: number) => void
): THREE.CanvasTexture | null {
  if (typeof document === 'undefined') return null;
  const canvas = document.createElement('canvas');
  canvas.width = size;
  canvas.height = size;
  const ctx = canvas.getContext('2d');
  if (!ctx) return null;

  draw(ctx, size);

  const tex = new THREE.CanvasTexture(canvas);
  tex.wrapS = THREE.RepeatWrapping;
  tex.wrapT = THREE.RepeatWrapping;
  tex.repeat.set(repeatX, repeatY);
  tex.magFilter = THREE.LinearFilter;
  tex.minFilter = THREE.LinearMipmapLinearFilter;
  tex.anisotropy = 8;
  tex.colorSpace = srgb ? THREE.SRGBColorSpace : THREE.NoColorSpace;
  return tex;
}

export function createHighResAsphaltPbr(repeatX: number, repeatY: number): ProceduralPbrMapPair {
  const map = makeTexture(512, repeatX, repeatY, true, (ctx, s) => {
    ctx.fillStyle = '#383d39';
    ctx.fillRect(0, 0, s, s);
    const tones = ['#323733', '#3e433f', '#2f3430', '#444a45', '#363b37'];
    for (let i = 0; i < 11000; i++) {
      const px = (i * 73 + (i % 13) * 19) % s;
      const py = (i * 137 + (i % 11) * 17) % s;
      ctx.fillStyle = tones[i % tones.length];
      ctx.fillRect(px, py, (i % 3) + 1, (i % 3) + 1);
    }

    // Subtle organic asphalt wear clouds (low-contrast so tiling stays invisible)
    for (let i = 0; i < 12; i++) {
      const cx = (i * 157 + 44) % s;
      const cy = (i * 211 + 68) % s;
      const r = 36 + (i % 4) * 12;
      const g = ctx.createRadialGradient(cx, cy, 4, cx, cy, r);
      g.addColorStop(0, i % 2 === 0 ? 'rgba(26, 30, 29, 0.16)' : 'rgba(68, 72, 68, 0.12)');
      g.addColorStop(1, 'rgba(38, 42, 40, 0)');
      ctx.fillStyle = g;
      ctx.beginPath();
      ctx.arc(cx, cy, r, 0, Math.PI * 2);
      ctx.fill();
    }

    // Fine faint hairline asphalt cracks (low opacity)
    ctx.strokeStyle = 'rgba(20, 22, 20, 0.28)';
    ctx.lineWidth = 1.4;
    ctx.beginPath();
    ctx.moveTo(42, 78);
    ctx.quadraticCurveTo(132, 108, 210, 86);
    ctx.moveTo(270, 265);
    ctx.quadraticCurveTo(360, 286, 468, 250);
    ctx.moveTo(96, 404);
    ctx.quadraticCurveTo(188, 390, 284, 428);
    ctx.stroke();
  });

  const bumpMap = makeTexture(512, repeatX, repeatY, false, (ctx, s) => {
    ctx.fillStyle = '#808080';
    ctx.fillRect(0, 0, s, s);
    for (let i = 0; i < 8500; i++) {
      const px = (i * 73 + (i % 13) * 19) % s;
      const py = (i * 137 + (i % 11) * 17) % s;
      ctx.fillStyle = i % 2 === 0 ? '#9c9c9c' : '#646464';
      ctx.fillRect(px, py, (i % 2) + 1, (i % 2) + 1);
    }
  });

  const roughnessMap = makeTexture(512, repeatX, repeatY, false, (ctx, s) => {
    ctx.fillStyle = '#dcdcdc';
    ctx.fillRect(0, 0, s, s);
    for (let i = 0; i < 10; i++) {
      const cx = (i * 149 + 64) % s;
      const cy = (i * 193 + 52) % s;
      const r = 42 + (i % 3) * 16;
      const g = ctx.createRadialGradient(cx, cy, 4, cx, cy, r);
      g.addColorStop(0, '#9a9a9a');
      g.addColorStop(1, '#dcdcdc');
      ctx.fillStyle = g;
      ctx.beginPath();
      ctx.arc(cx, cy, r, 0, Math.PI * 2);
      ctx.fill();
    }
  });

  return {
    map,
    bumpMap,
    roughnessMap,
    dispose: () => {
      map?.dispose();
      bumpMap?.dispose();
      roughnessMap?.dispose();
    }
  };
}

/**
 * Seamless Russian 2-lane asphalt road surface with subtle wheel-track polishing
 * along U and fine aggregate texture without repeating square seams.
 */
export function createRoadLanePbr(repeatX: number, repeatY: number): ProceduralPbrMapPair {
  const map = makeTexture(512, repeatX, repeatY, true, (ctx, s) => {
    ctx.fillStyle = '#363b38';
    ctx.fillRect(0, 0, s, s);

    // Worn tire-polishing bands along traffic lanes (V axis = width across road)
    const laneBands: ReadonlyArray<[number, number, string]> = [
      [0.24 * s, 0.14 * s, 'rgba(26, 29, 28, 0.22)'],
      [0.39 * s, 0.14 * s, 'rgba(26, 29, 28, 0.20)'],
      [0.61 * s, 0.14 * s, 'rgba(26, 29, 28, 0.20)'],
      [0.76 * s, 0.14 * s, 'rgba(26, 29, 28, 0.22)']
    ];
    for (const [cy, halfH, color] of laneBands) {
      const grad = ctx.createLinearGradient(0, cy - halfH, 0, cy + halfH);
      grad.addColorStop(0, 'rgba(26,29,28,0)');
      grad.addColorStop(0.5, color);
      grad.addColorStop(1, 'rgba(26,29,28,0)');
      ctx.fillStyle = grad;
      ctx.fillRect(0, cy - halfH, s, halfH * 2);
    }

    // Fine aggregate gravel speckles
    const grains = ['#2c302e', '#414643', '#4b504d', '#313633'];
    for (let i = 0; i < 9500; i++) {
      const px = (i * 89 + (i % 17) * 13) % s;
      const py = (i * 149 + (i % 11) * 19) % s;
      ctx.fillStyle = grains[i % grains.length];
      ctx.fillRect(px, py, 2, 2);
    }

    // Faint longitudinal tar repair seams
    ctx.strokeStyle = 'rgba(20, 22, 21, 0.34)';
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.moveTo(0, s * 0.5);
    ctx.lineTo(s, s * 0.5);
    ctx.stroke();

    // Crisp weathered dashed center line along U
    ctx.fillStyle = 'rgba(218, 220, 212, 0.85)';
    for (let x = 22; x < s; x += 128) {
      ctx.fillRect(x, s * 0.5 - 5, 72, 10);
    }
    // Faint dusty white edge lines near curbs
    ctx.fillStyle = 'rgba(186, 190, 182, 0.35)';
    ctx.fillRect(0, 16, s, 6);
    ctx.fillRect(0, s - 22, s, 6);
  });

  const bumpMap = makeTexture(512, repeatX, repeatY, false, (ctx, s) => {
    ctx.fillStyle = '#808080';
    ctx.fillRect(0, 0, s, s);
    for (let i = 0; i < 7000; i++) {
      const px = (i * 89 + (i % 17) * 13) % s;
      const py = (i * 149 + (i % 11) * 19) % s;
      ctx.fillStyle = i % 2 === 0 ? '#9c9c9c' : '#646464';
      ctx.fillRect(px, py, 2, 2);
    }
  });

  const roughnessMap = makeTexture(512, repeatX, repeatY, false, (ctx, s) => {
    ctx.fillStyle = '#d4d4d4';
    ctx.fillRect(0, 0, s, s);
    ctx.fillStyle = '#ababab';
    ctx.fillRect(0, s * 0.18, s, s * 0.24);
    ctx.fillRect(0, s * 0.58, s, s * 0.24);
  });

  return {
    map,
    bumpMap,
    roughnessMap,
    dispose: () => {
      map?.dispose();
      bumpMap?.dispose();
      roughnessMap?.dispose();
    }
  };
}

export function createHighResGrassPbr(repeatX: number, repeatY: number): ProceduralPbrMapPair {
  const map = makeTexture(512, repeatX, repeatY, true, (ctx, s) => {
    ctx.fillStyle = '#3f5129';
    ctx.fillRect(0, 0, s, s);
    const palette = ['#324220', '#4c6231', '#5a703a', '#394a24', '#697b42', '#2b381b'];
    for (let i = 0; i < 12000; i++) {
      const px = (i * 53 + (i % 19) * 17) % s;
      const py = (i * 97 + (i % 11) * 23) % s;
      ctx.fillStyle = palette[i % palette.length];
      ctx.fillRect(px, py, (i % 4) + 1, (i % 5) + 2);
    }
    // Subtle dark soil mottling
    for (let i = 0; i < 24; i++) {
      const cx = (i * 173 + 31) % s;
      const cy = (i * 229 + 47) % s;
      const g = ctx.createRadialGradient(cx, cy, 2, cx, cy, 34);
      g.addColorStop(0, 'rgba(66, 52, 34, 0.34)');
      g.addColorStop(1, 'rgba(66, 52, 34, 0)');
      ctx.fillStyle = g;
      ctx.beginPath();
      ctx.arc(cx, cy, 34, 0, Math.PI * 2);
      ctx.fill();
    }
  });

  const bumpMap = makeTexture(512, repeatX, repeatY, false, (ctx, s) => {
    ctx.fillStyle = '#787878';
    ctx.fillRect(0, 0, s, s);
    for (let i = 0; i < 9000; i++) {
      const px = (i * 53 + (i % 19) * 17) % s;
      const py = (i * 97 + (i % 11) * 23) % s;
      ctx.fillStyle = i % 2 === 0 ? '#b8b8b8' : '#4a4a4a';
      ctx.fillRect(px, py, 2, 4);
    }
  });

  return {
    map,
    bumpMap,
    dispose: () => {
      map?.dispose();
      bumpMap?.dispose();
    }
  };
}

export function createHighResCobblePbr(repeatX: number, repeatY: number): ProceduralPbrMapPair {
  const map = makeTexture(512, repeatX, repeatY, true, (ctx, s) => {
    ctx.fillStyle = '#5e635b';
    ctx.fillRect(0, 0, s, s);
    const tile = 32;
    for (let y = 0; y < s; y += tile) {
      const rowShift = ((y / tile) % 2) * (tile * 0.5);
      for (let x = -tile; x < s + tile; x += tile) {
        const hash = Math.abs(Math.sin(x * 12.98 + y * 78.23) * 43758.5) % 1;
        const v = Math.round(94 + hash * 26);
        ctx.fillStyle = `rgb(${v}, ${v + 3}, ${v - 4})`;
        ctx.fillRect(x + rowShift + 2, y + 2, tile - 4, tile - 4);
      }
    }
    for (let i = 0; i < 2400; i++) {
      ctx.fillStyle = i % 4 === 0 ? 'rgba(64, 78, 42, 0.25)' : 'rgba(30, 32, 28, 0.16)';
      ctx.fillRect((i * 89) % s, (i * 149) % s, 3, 2);
    }
  });

  const bumpMap = makeTexture(512, repeatX, repeatY, false, (ctx, s) => {
    ctx.fillStyle = '#383838';
    ctx.fillRect(0, 0, s, s);
    const tile = 32;
    for (let y = 0; y < s; y += tile) {
      const rowShift = ((y / tile) % 2) * (tile * 0.5);
      for (let x = -tile; x < s + tile; x += tile) {
        ctx.fillStyle = '#c8c8c8';
        ctx.fillRect(x + rowShift + 3, y + 3, tile - 6, tile - 6);
      }
    }
  });

  return {
    map,
    bumpMap,
    dispose: () => {
      map?.dispose();
      bumpMap?.dispose();
    }
  };
}

export function createHighResBrickPbr(
  baseHex: string,
  mortarHex: string,
  repeatX: number,
  repeatY: number
): ProceduralPbrMapPair {
  const map = makeTexture(512, repeatX, repeatY, true, (ctx, s) => {
    ctx.fillStyle = mortarHex;
    ctx.fillRect(0, 0, s, s);
    const bh = 24;
    const bw = 56;
    for (let y = 0; y < s; y += bh) {
      const shift = ((y / bh) % 2) * (bw * 0.5);
      for (let x = -bw; x < s + bw; x += bw) {
        ctx.fillStyle = baseHex;
        ctx.fillRect(x + shift + 2, y + 2, bw - 4, bh - 4);
        const shade = ((x * 7 + y * 13) % 19) - 9;
        if (shade > 0) {
          ctx.fillStyle = `rgba(255, 240, 215, ${(shade / 90).toFixed(2)})`;
          ctx.fillRect(x + shift + 2, y + 2, bw - 4, bh - 4);
        } else {
          ctx.fillStyle = `rgba(18, 16, 14, ${((-shade) / 70).toFixed(2)})`;
          ctx.fillRect(x + shift + 2, y + 2, bw - 4, bh - 4);
        }
      }
    }
    // Weathering grime streaks
    for (let i = 0; i < 48; i++) {
      const gx = (i * 97 + 19) % s;
      const gy = (i * 151) % s;
      ctx.fillStyle = 'rgba(28, 26, 22, 0.16)';
      ctx.fillRect(gx, gy, 4, 28 + (i % 34));
    }
  });

  const bumpMap = makeTexture(512, repeatX, repeatY, false, (ctx, s) => {
    ctx.fillStyle = '#404040';
    ctx.fillRect(0, 0, s, s);
    const bh = 24;
    const bw = 56;
    for (let y = 0; y < s; y += bh) {
      const shift = ((y / bh) % 2) * (bw * 0.5);
      for (let x = -bw; x < s + bw; x += bw) {
        ctx.fillStyle = '#d4d4d4';
        ctx.fillRect(x + shift + 3, y + 3, bw - 6, bh - 6);
      }
    }
  });

  return {
    map,
    bumpMap,
    dispose: () => {
      map?.dispose();
      bumpMap?.dispose();
    }
  };
}

export function createHighResWoodLogPbr(repeatX: number, repeatY: number): ProceduralPbrMapPair {
  const map = makeTexture(512, repeatX, repeatY, true, (ctx, s) => {
    ctx.fillStyle = '#7b583a';
    ctx.fillRect(0, 0, s, s);
    const plankH = 32;
    for (let y = 0; y < s; y += plankH) {
      ctx.fillStyle = y % 64 === 0 ? '#775437' : '#835f40';
      ctx.fillRect(0, y + 2, s, plankH - 4);
      ctx.fillStyle = 'rgba(34, 22, 12, 0.55)';
      ctx.fillRect(0, y, s, 3);
      ctx.fillStyle = 'rgba(175, 134, 92, 0.24)';
      ctx.fillRect(0, y + 4, s, 3);
      for (let g = 0; g < 16; g++) {
        ctx.fillStyle = g % 2 === 0 ? 'rgba(42, 26, 14, 0.2)' : 'rgba(160, 120, 82, 0.14)';
        ctx.fillRect((g * 67 + y * 3) % s, y + 6 + (g % 18), 44, 2);
      }
    }
  });

  const bumpMap = makeTexture(512, repeatX, repeatY, false, (ctx, s) => {
    ctx.fillStyle = '#b4b4b4';
    ctx.fillRect(0, 0, s, s);
    for (let y = 0; y < s; y += 32) {
      ctx.fillStyle = '#252525';
      ctx.fillRect(0, y, s, 4);
      ctx.fillStyle = '#dfdfdf';
      ctx.fillRect(0, y + 8, s, 14);
    }
  });

  return {
    map,
    bumpMap,
    dispose: () => {
      map?.dispose();
      bumpMap?.dispose();
    }
  };
}

export function createHighResCorrugatedMetalPbr(
  baseHex: string,
  repeatX: number,
  repeatY: number
): ProceduralPbrMapPair {
  const map = makeTexture(512, repeatX, repeatY, true, (ctx, s) => {
    ctx.fillStyle = baseHex;
    ctx.fillRect(0, 0, s, s);
    for (let x = 0; x < s; x += 16) {
      ctx.fillStyle = 'rgba(255, 255, 255, 0.14)';
      ctx.fillRect(x, 0, 5, s);
      ctx.fillStyle = 'rgba(18, 22, 26, 0.24)';
      ctx.fillRect(x + 8, 0, 6, s);
    }
    for (let i = 0; i < 650; i++) {
      ctx.fillStyle = i % 3 === 0 ? 'rgba(130, 72, 42, 0.18)' : 'rgba(20, 22, 24, 0.12)';
      ctx.fillRect((i * 83) % s, (i * 127) % s, 5, 14);
    }
  });

  const bumpMap = makeTexture(512, repeatX, repeatY, false, (ctx, s) => {
    ctx.fillStyle = '#808080';
    ctx.fillRect(0, 0, s, s);
    for (let x = 0; x < s; x += 16) {
      ctx.fillStyle = '#d8d8d8';
      ctx.fillRect(x + 1, 0, 6, s);
      ctx.fillStyle = '#383838';
      ctx.fillRect(x + 9, 0, 6, s);
    }
  });

  return {
    map,
    bumpMap,
    dispose: () => {
      map?.dispose();
      bumpMap?.dispose();
    }
  };
}

export function createHighResWaterRippleTexture(repeatX: number, repeatY: number): THREE.CanvasTexture | null {
  return makeTexture(512, repeatX, repeatY, true, (ctx, s) => {
    ctx.fillStyle = '#295664';
    ctx.fillRect(0, 0, s, s);
    for (let i = 0; i < 520; i++) {
      const px = (i * 61) % s;
      const py = (i * 109) % s;
      ctx.fillStyle = i % 2 === 0 ? 'rgba(155, 214, 228, 0.26)' : 'rgba(16, 42, 52, 0.34)';
      ctx.fillRect(px, py, 26 + (i % 24), 3);
    }
  });
}

export function createDirtRoadPbr(repeatX: number, repeatY: number): ProceduralPbrMapPair {
  const map = makeTexture(512, repeatX, repeatY, true, (ctx, s) => {
    ctx.fillStyle = '#6d5840';
    ctx.fillRect(0, 0, s, s);
    const tones = ['#5a4834', '#7a644a', '#4d3d2b', '#877055'];
    for (let i = 0; i < 7200; i++) {
      ctx.fillStyle = tones[i % tones.length];
      ctx.fillRect((i * 71) % s, (i * 119) % s, (i % 4) + 1, (i % 3) + 1);
    }
    ctx.fillStyle = 'rgba(42, 32, 20, 0.28)';
    ctx.fillRect(0, 128, s, 44);
    ctx.fillRect(0, 320, s, 44);
  });

  const bumpMap = makeTexture(512, repeatX, repeatY, false, (ctx, s) => {
    ctx.fillStyle = '#808080';
    ctx.fillRect(0, 0, s, s);
    for (let i = 0; i < 4500; i++) {
      ctx.fillStyle = i % 2 === 0 ? '#a8a8a8' : '#585858';
      ctx.fillRect((i * 71) % s, (i * 119) % s, 3, 2);
    }
  });

  return {
    map,
    bumpMap,
    dispose: () => {
      map?.dispose();
      bumpMap?.dispose();
    }
  };
}

export interface AtmosphericSkyDome {
  mesh: THREE.Mesh;
  setColors: (zenithHex: number, horizonHex: number, sunGlowHex: number) => void;
  dispose: () => void;
}

export function createAtmosphericSkyDome(): AtmosphericSkyDome {
  const geo = new THREE.SphereGeometry(520, 24, 16);
  const uniforms = {
    uZenithColor: { value: new THREE.Color(0x3a4d5f) },
    uHorizonColor: { value: new THREE.Color(0x6c6e68) },
    uSunGlowColor: { value: new THREE.Color(0xdc9a5e) }
  };

  const mat = new THREE.ShaderMaterial({
    side: THREE.BackSide,
    depthWrite: false,
    fog: false,
    uniforms,
    vertexShader: `
      varying vec3 vWorldDir;
      void main() {
        vec4 wp = modelMatrix * vec4(position, 1.0);
        vWorldDir = normalize(position);
        gl_Position = projectionMatrix * viewMatrix * wp;
      }
    `,
    fragmentShader: `
      uniform vec3 uZenithColor;
      uniform vec3 uHorizonColor;
      uniform vec3 uSunGlowColor;
      varying vec3 vWorldDir;
      void main() {
        float h = clamp(vWorldDir.y, 0.0, 1.0);
        vec3 base = mix(uHorizonColor, uZenithColor, pow(h, 0.55));
        float sunDot = max(0.0, dot(normalize(vWorldDir), normalize(vec3(0.65, 0.42, 0.35))));
        base += uSunGlowColor * pow(sunDot, 5.0) * 0.38;
        gl_FragColor = vec4(base, 1.0);
      }
    `
  });

  const mesh = new THREE.Mesh(geo, mat);
  mesh.frustumCulled = false;

  return {
    mesh,
    setColors: (zenithHex: number, horizonHex: number, sunGlowHex: number) => {
      uniforms.uZenithColor.value.setHex(zenithHex);
      uniforms.uHorizonColor.value.setHex(horizonHex);
      uniforms.uSunGlowColor.value.setHex(sunGlowHex);
    },
    dispose: () => {
      geo.dispose();
      mat.dispose();
    }
  };
}
