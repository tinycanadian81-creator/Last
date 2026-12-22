import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { BoxCollider, QualityPreset } from '../core/types';

export interface WindSample {
  strength: number;
  dirX: number;
  dirZ: number;
}

function buildGrassTuftGeometry(): THREE.BufferGeometry {
  const blades: THREE.BufferGeometry[] = [];
  const specs: [number, number, number, number, number][] = [
    [0, 0, 0, 0.24, 0.72],
    [0.14, 0.08, 1.05, 0.22, 0.62],
    [-0.14, 0.06, 2.15, 0.22, 0.66],
    [0.05, -0.14, 0.55, 0.2, 0.55]
  ];

  for (const [ox, oz, ry, w, h] of specs) {
    const plane = new THREE.PlaneGeometry(w, h, 1, 2);
    const pos = plane.attributes.position;
    for (let i = 0; i < pos.count; i++) {
      const py = pos.getY(i) + h * 0.5;
      const t = THREE.MathUtils.clamp(py / h, 0, 1);
      // Taper blade width toward top tip and add slight organic curve
      pos.setX(i, pos.getX(i) * (1 - t * 0.85));
      pos.setY(i, py);
      pos.setZ(i, t * t * 0.11);
    }
    plane.computeVertexNormals();
    plane.rotateY(ry);
    plane.translate(ox, 0, oz);
    blades.push(plane);
  }

  const merged = mergeGeometries(blades, false);
  for (const b of blades) b.dispose();
  return merged ?? new THREE.PlaneGeometry(0.25, 0.65);
}

function createGrassBladeTexture(): THREE.CanvasTexture | null {
  if (typeof document === 'undefined') return null;
  const canvas = document.createElement('canvas');
  canvas.width = 64;
  canvas.height = 128;
  const ctx = canvas.getContext('2d');
  if (!ctx) return null;

  const grad = ctx.createLinearGradient(0, 128, 0, 0);
  grad.addColorStop(0, '#1e2c12');
  grad.addColorStop(0.55, '#466428');
  grad.addColorStop(1, '#799944');
  ctx.fillStyle = grad;
  ctx.fillRect(0, 0, 64, 128);

  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

/**
 * Renders thousands of GPU wind-animated 3D grass tufts in 1 InstancedMesh draw call
 * across village meadows, highway embankments, Miass parks & riverbanks, plus bends grass
 * away under the player vehicle hull.
 */
export class WindAndFoliageSystem {
  public readonly group = new THREE.Group();

  private readonly grassInst: THREE.InstancedMesh;
  private readonly grassGeo: THREE.BufferGeometry;
  private readonly grassMat: THREE.MeshStandardMaterial;
  private readonly grassTex: THREE.CanvasTexture | null;
  private readonly maxTufts: number;

  private readonly uniforms = {
    uWindTime: { value: 0 },
    uWindStrength: { value: 1.0 },
    uWindDir: { value: new THREE.Vector2(0.86, 0.51) },
    uVehiclePos: { value: new THREE.Vector3(9999, 0, 9999) }
  };

  constructor(colliders: readonly BoxCollider[]) {
    this.grassGeo = buildGrassTuftGeometry();
    this.grassTex = createGrassBladeTexture();
    this.grassMat = new THREE.MeshStandardMaterial({
      color: this.grassTex ? 0xffffff : 0x567732,
      map: this.grassTex ?? null,
      roughness: 0.85,
      metalness: 0.02,
      side: THREE.DoubleSide
    });

    this.grassMat.customProgramCacheKey = () => 'wind_grass_tufts_v1';
    this.grassMat.onBeforeCompile = (shader) => {
      shader.uniforms.uWindTime = this.uniforms.uWindTime;
      shader.uniforms.uWindStrength = this.uniforms.uWindStrength;
      shader.uniforms.uWindDir = this.uniforms.uWindDir;
      shader.uniforms.uVehiclePos = this.uniforms.uVehiclePos;

      shader.vertexShader =
        `
        uniform float uWindTime;
        uniform float uWindStrength;
        uniform vec2 uWindDir;
        uniform vec3 uVehiclePos;
        ` + shader.vertexShader;

      shader.vertexShader = shader.vertexShader.replace(
        '#include <begin_vertex>',
        `
        #include <begin_vertex>
        float bladeH = clamp(transformed.y / 0.72, 0.0, 1.0);
        vec2 worldXZ = vec2(0.0);
        #ifdef USE_INSTANCING
          worldXZ = vec2(instanceMatrix[3][0], instanceMatrix[3][2]);
        #endif
        float wave = sin(uWindTime * 2.9 + worldXZ.x * 0.24 + worldXZ.y * 0.19) * 0.65
                   + cos(uWindTime * 4.7 + worldXZ.x * 0.51 - worldXZ.y * 0.37) * 0.35;
        float bend = bladeH * bladeH * 0.28 * uWindStrength * (0.45 + 0.55 * wave);
        transformed.x += uWindDir.x * bend;
        transformed.z += uWindDir.y * bend;

        vec2 away = worldXZ - uVehiclePos.xz;
        float distSq = dot(away, away);
        if (distSq < 9.0) {
          float push = (1.0 - distSq / 9.0) * bladeH;
          vec2 pushDir = distSq > 0.01 ? normalize(away) : vec2(1.0, 0.0);
          transformed.x += pushDir.x * push * 0.65;
          transformed.z += pushDir.y * push * 0.65;
          transformed.y *= (1.0 - push * 0.68);
        }
        `
      );
    };

    // Candidate grass zones (clear of asphalt lanes, buildings, and river water)
    const placements: { x: number; y: number; z: number; s: number; ry: number; tint: number }[] = [];

    const isBlocked = (x: number, z: number): boolean => {
      // Main E-W Prospekt/Highway asphalt & shoulders
      if (z > -8.6 && z < 10.6) return true;
      // River Canal & Railway ballast
      if (z < -66.5 && z > -91.0) return true;
      // City avenues
      if (x > -148 && x < 148) {
        if (Math.abs(x + 61) < 8.2 || Math.abs(x - 61) < 8.2) return true;
        if (Math.abs(x + 114) < 7.5 || Math.abs(x - 114) < 7.5) return true;
        if (Math.abs(z + 62) < 7.8 || Math.abs(z - 51) < 7.8 || Math.abs(z - 104) < 7.8) return true;
      }
      // Village dirt lanes
      if (x > -362 && x < -204) {
        if (Math.abs(z + 26) < 3.4 || Math.abs(z + 48) < 3.2 || Math.abs(z - 22) < 3.2) return true;
        if (Math.abs(x + 336) < 3.6 || Math.abs(x + 284) < 3.6 || Math.abs(x + 236) < 3.6) return true;
        if (Math.abs(x + 324) < 3.4 || Math.abs(x + 270) < 3.4 || Math.abs(x + 228) < 3.4) return true;
      }
      for (let i = 0; i < colliders.length; i++) {
        const c = colliders[i];
        if (c.active === false) continue;
        if (x >= c.minX - 0.6 && x <= c.maxX + 0.6 && z >= c.minZ - 0.6 && z <= c.maxZ + 0.6) {
          return true;
        }
      }
      return false;
    };

    const addRectPatch = (
      minX: number,
      maxX: number,
      minZ: number,
      maxZ: number,
      baseY: number,
      count: number,
      seedOffset: number
    ) => {
      for (let i = 0; i < count; i++) {
        const h1 = Math.abs(Math.sin((i + seedOffset) * 12.9898) * 43758.5453) % 1;
        const h2 = Math.abs(Math.sin((i + seedOffset) * 78.233) * 29431.712) % 1;
        const h3 = Math.abs(Math.sin((i + seedOffset) * 39.425) * 15731.321) % 1;
        const x = minX + h1 * (maxX - minX);
        const z = minZ + h2 * (maxZ - minZ);
        if (isBlocked(x, z)) continue;
        placements.push({
          x,
          y: baseY,
          z,
          s: 0.78 + h3 * 0.68,
          ry: h3 * Math.PI * 2,
          tint: i % 3 === 0 ? 0xffffff : i % 3 === 1 ? 0xdbe8b8 : 0xc5d6a4
        });
      }
    };

    // Miass Central Square lawns & Skver 250-letiya Miassa
    addRectPatch(-49, -27, -17.5, -10.5, 0.25, 190, 11);
    addRectPatch(27, 49, -17.5, -10.5, 0.25, 190, 223);
    addRectPatch(-31, -1, 13, 35, 0.25, 420, 417);
    addRectPatch(5, 39, 13, 35, 0.25, 460, 881);
    addRectPatch(-102, -74, 65, 83, 0.25, 220, 1103);
    addRectPatch(74, 102, 65, 83, 0.25, 220, 1409);

    // Highway Stretch 1 & Stretch 2 grassy embankments
    addRectPatch(-468, -362, -24, -10.2, 0.03, 520, 1733);
    addRectPatch(-468, -362, 12.2, 26, 0.03, 520, 2311);
    addRectPatch(-204, -130, -24, -10.2, 0.03, 380, 2903);
    addRectPatch(-204, -130, 12.2, 26, 0.03, 380, 3407);

    // Expanded Village meadows & front/back homestead borders
    addRectPatch(-358, -206, -68, -10.5, 0.05, 820, 4001);
    addRectPatch(-358, -206, 12.5, 56, 0.05, 680, 4909);

    this.maxTufts = Math.max(1, placements.length);
    this.grassInst = new THREE.InstancedMesh(this.grassGeo, this.grassMat, this.maxTufts);
    this.grassInst.receiveShadow = true;
    this.grassInst.castShadow = false;

    const dummy = new THREE.Object3D();
    const color = new THREE.Color();
    for (let i = 0; i < placements.length; i++) {
      const p = placements[i];
      dummy.position.set(p.x, p.y, p.z);
      dummy.rotation.set(0, p.ry, 0);
      dummy.scale.set(p.s, p.s, p.s);
      dummy.updateMatrix();
      this.grassInst.setMatrixAt(i, dummy.matrix);
      this.grassInst.setColorAt(i, color.setHex(p.tint));
    }
    this.grassInst.instanceMatrix.needsUpdate = true;
    if (this.grassInst.instanceColor) {
      this.grassInst.instanceColor.needsUpdate = true;
    }

    this.group.add(this.grassInst);
  }

  public setQualityPreset(preset: QualityPreset): void {
    const ratio = preset === 'low' ? 0.35 : preset === 'medium' ? 0.72 : 1.0;
    this.grassInst.count = Math.max(1, Math.floor(this.maxTufts * ratio));
  }

  public sampleWind(elapsedSec: number, weatherBoost = 1.0): WindSample {
    const angle = 0.36 + Math.sin(elapsedSec * 0.17) * 0.38;
    const base =
      0.72 +
      0.32 * Math.sin(elapsedSec * 0.45) +
      0.22 * Math.sin(elapsedSec * 1.25 + 1.1);
    return {
      strength: Math.max(0.35, base * weatherBoost),
      dirX: Math.cos(angle),
      dirZ: Math.sin(angle)
    };
  }

  public update(elapsedSec: number, vehiclePos: THREE.Vector3, wind: WindSample): void {
    this.uniforms.uWindTime.value = elapsedSec;
    this.uniforms.uWindStrength.value = wind.strength;
    this.uniforms.uWindDir.value.set(wind.dirX, wind.dirZ);
    this.uniforms.uVehiclePos.value.copy(vehiclePos);
  }

  public setWetSurface(wetness: number): void {
    this.grassMat.roughness = THREE.MathUtils.lerp(0.86, 0.48, wetness);
  }

  public dispose(): void {
    this.grassGeo.dispose();
    this.grassMat.dispose();
    this.grassTex?.dispose();
  }
}
