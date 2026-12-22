import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { TeardownDebrisSystem } from './TeardownDebrisSystem';

export type TreeSpeciesKind = 'conifer' | 'birch' | 'poplar' | 'scorched';

export interface TreeSpotSpec {
  x: number;
  z: number;
  kind?: TreeSpeciesKind;
  scale?: number;
}

type TreeState = 'standing' | 'falling' | 'felled' | 'shattered';

interface DestructibleTree {
  x: number;
  z: number;
  kind: TreeSpeciesKind;
  variantIdx: number; // index inside its species InstancedMesh pair
  baseYaw: number;
  crownScaleXZ: number;
  crownScaleY: number;
  state: TreeState;
  fallAngle: number;
  fallVel: number;
  fallDirX: number;
  fallDirZ: number;
  crownCrushed: number;
}

function createBarkTexture(isBirch: boolean, isCharred: boolean): THREE.CanvasTexture | null {
  if (typeof document === 'undefined') return null;
  const canvas = document.createElement('canvas');
  canvas.width = 128;
  canvas.height = 128;
  const ctx = canvas.getContext('2d');
  if (!ctx) return null;

  ctx.fillStyle = isBirch ? '#dcd8cc' : isCharred ? '#1e1916' : '#4a3525';
  ctx.fillRect(0, 0, 128, 128);
  for (let i = 0; i < 180; i++) {
    const px = (i * 47) % 128;
    const py = (i * 83) % 128;
    if (isBirch) {
      ctx.fillStyle = i % 3 === 0 ? '#242320' : '#aba596';
      ctx.fillRect(px, py, 8 + (i % 10), 2 + (i % 2));
    } else {
      ctx.fillStyle = i % 2 === 0 ? 'rgba(20, 14, 10, 0.35)' : 'rgba(110, 82, 58, 0.25)';
      ctx.fillRect(px, py, 2 + (i % 2), 10 + (i % 12));
    }
  }
  const tex = new THREE.CanvasTexture(canvas);
  tex.wrapS = THREE.RepeatWrapping;
  tex.wrapT = THREE.RepeatWrapping;
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

function createFoliageTexture(baseHex: string, lightHex: string, darkHex: string): THREE.CanvasTexture | null {
  if (typeof document === 'undefined') return null;
  const canvas = document.createElement('canvas');
  canvas.width = 128;
  canvas.height = 128;
  const ctx = canvas.getContext('2d');
  if (!ctx) return null;

  ctx.fillStyle = baseHex;
  ctx.fillRect(0, 0, 128, 128);
  for (let i = 0; i < 650; i++) {
    const px = (i * 43 + (i % 7) * 11) % 128;
    const py = (i * 79 + (i % 13) * 5) % 128;
    ctx.fillStyle = i % 3 === 0 ? lightHex : i % 3 === 1 ? darkHex : baseHex;
    ctx.fillRect(px, py, 3 + (i % 3), 2 + (i % 3));
  }
  const tex = new THREE.CanvasTexture(canvas);
  tex.wrapS = THREE.RepeatWrapping;
  tex.wrapT = THREE.RepeatWrapping;
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

function buildTrunkGeometry(height: number, botR: number, topR: number, leanZ: number): THREE.BufferGeometry {
  const g = new THREE.CylinderGeometry(topR, botR, height, 7, 2);
  g.translate(0, height * 0.5, 0);
  g.rotateZ(leanZ);
  return g;
}

function buildConiferCrownGeometry(): THREE.BufferGeometry {
  const parts: THREE.BufferGeometry[] = [];
  const tiers: [number, number, number][] = [
    [1.85, 2.2, 2.85],
    [1.45, 2.0, 4.1],
    [1.02, 1.8, 5.25],
    [0.58, 1.35, 6.2]
  ];
  for (const [rad, h, cy] of tiers) {
    const cone = new THREE.ConeGeometry(rad, h, 8, 1);
    cone.translate(0, cy, 0);
    parts.push(cone);
  }
  const merged = mergeGeometries(parts, false);
  for (const p of parts) p.dispose();
  return merged ?? new THREE.ConeGeometry(1.6, 4.0, 8);
}

function buildLeafyCrownGeometry(tall: boolean): THREE.BufferGeometry {
  const parts: THREE.BufferGeometry[] = [];
  const clusters: [number, number, number, number][] = tall
    ? [
        [0, 3.6, 0, 1.45],
        [-0.85, 3.25, 0.55, 1.05],
        [0.85, 3.3, -0.5, 1.08],
        [-0.45, 4.5, -0.65, 1.15],
        [0.5, 4.55, 0.65, 1.12],
        [0, 5.35, 0, 1.0]
      ]
    : [
        [0, 3.3, 0, 1.35],
        [-0.95, 2.95, 0.4, 0.98],
        [0.9, 3.0, -0.45, 1.0],
        [-0.35, 4.05, -0.55, 1.05],
        [0.45, 4.15, 0.55, 0.96],
        [0, 4.7, 0, 0.85]
      ];
  for (const [cx, cy, cz, rad] of clusters) {
    const dodeca = new THREE.DodecahedronGeometry(rad, 1);
    dodeca.scale(1.06, 0.88, 1.02);
    dodeca.translate(cx, cy, cz);
    parts.push(dodeca);
  }
  const merged = mergeGeometries(parts, false);
  for (const p of parts) p.dispose();
  return merged ?? new THREE.DodecahedronGeometry(1.6, 1);
}

function buildBareDeadCrownGeometry(): THREE.BufferGeometry {
  const parts: THREE.BufferGeometry[] = [];
  const addBranch = (
    topR: number,
    botR: number,
    len: number,
    rx: number,
    ry: number,
    rz: number,
    px: number,
    py: number,
    pz: number
  ): void => {
    const seg = new THREE.CylinderGeometry(topR, botR, len, 5, 1);
    seg.translate(0, len * 0.5, 0);
    seg.rotateX(rx);
    seg.rotateZ(rz);
    seg.rotateY(ry);
    seg.translate(px, py, pz);
    parts.push(seg);
  };

  addBranch(0.08, 0.14, 1.75, 0.48, 0.2, 0.18, 0.04, 2.05, 0.02);
  addBranch(0.075, 0.13, 1.85, -0.42, 2.2, -0.22, -0.05, 2.1, -0.03);
  addBranch(0.07, 0.125, 1.65, 0.36, 4.15, -0.15, 0.02, 2.18, -0.05);
  addBranch(0.055, 0.1, 1.55, 0.14, 1.1, 0.32, 0.0, 2.25, 0.04);
  addBranch(0.04, 0.075, 1.35, 0.78, 0.55, 0.25, 0.35, 3.25, 0.75);
  addBranch(0.035, 0.068, 1.25, 0.25, -0.35, -0.52, -0.12, 3.35, 0.65);
  addBranch(0.04, 0.072, 1.38, -0.75, 2.45, -0.3, -0.68, 3.38, -0.45);
  addBranch(0.035, 0.065, 1.2, -0.22, 1.85, 0.55, -0.42, 3.45, -0.62);

  const merged = mergeGeometries(parts, false);
  for (const p of parts) p.dispose();
  return merged ?? new THREE.CylinderGeometry(0.06, 0.14, 2.6, 5);
}

interface WindUniformSet {
  uWindTime: { value: number };
  uWindStrength: { value: number };
  uWindDir: { value: THREE.Vector2 };
}

function attachWindSwayShader(
  mat: THREE.MeshStandardMaterial,
  uniforms: WindUniformSet,
  swayScale: number,
  cacheKey: string
): void {
  mat.customProgramCacheKey = () => cacheKey;
  mat.onBeforeCompile = (shader) => {
    shader.uniforms.uWindTime = uniforms.uWindTime;
    shader.uniforms.uWindStrength = uniforms.uWindStrength;
    shader.uniforms.uWindDir = uniforms.uWindDir;
    shader.vertexShader =
      `
      uniform float uWindTime;
      uniform float uWindStrength;
      uniform vec2 uWindDir;
      ` + shader.vertexShader;
    shader.vertexShader = shader.vertexShader.replace(
      '#include <begin_vertex>',
      `
      #include <begin_vertex>
      float hFactor = max(0.0, transformed.y - 1.5);
      float instPhase = 0.0;
      #ifdef USE_INSTANCING
        instPhase = instanceMatrix[3][0] * 0.27 + instanceMatrix[3][2] * 0.31;
      #endif
      float gust = sin(uWindTime * 1.9 + instPhase + transformed.y * 0.65)
                 + 0.45 * cos(uWindTime * 3.3 + instPhase * 1.7 + transformed.x * 1.2);
      float disp = hFactor * hFactor * 0.016 * ${swayScale.toFixed(3)} * uWindStrength * (0.45 + 0.55 * gust);
      transformed.x += uWindDir.x * disp;
      transformed.z += uWindDir.y * disp;
      `
    );
  };
}

interface SpeciesBucket {
  trunkInst: THREE.InstancedMesh;
  crownInst: THREE.InstancedMesh;
  crownMat: THREE.MeshStandardMaterial;
}

/**
 * Multi-species wind-animated destructible trees (Ural spruces/pines, birches, poplars,
 * and occasional scorched roadside trees) that sway in GPU shaders, snap on vehicle or
 * blast impact, shed wood & foliage splinters, and crush flat under armored tracks.
 */
export class DestructibleTreeSystem {
  public readonly group = new THREE.Group();

  private readonly trees: DestructibleTree[] = [];
  private readonly geometries: THREE.BufferGeometry[] = [];
  private readonly materials: THREE.Material[] = [];
  private readonly textures: THREE.Texture[] = [];
  private readonly buckets: Record<TreeSpeciesKind, SpeciesBucket>;

  private readonly windUniforms: WindUniformSet = {
    uWindTime: { value: 0 },
    uWindStrength: { value: 1.0 },
    uWindDir: { value: new THREE.Vector2(0.85, 0.52) }
  };

  private readonly rootScratch = new THREE.Object3D();
  private readonly childScratch = new THREE.Object3D();
  private readonly upVec = new THREE.Vector3(0, 1, 0);
  private readonly axisScratch = new THREE.Vector3();
  private readonly dirScratch = new THREE.Vector3();
  private readonly zeroMatrix = new THREE.Matrix4().makeScale(0, 0, 0);

  constructor(spots: readonly TreeSpotSpec[]) {
    this.rootScratch.add(this.childScratch);

    const regularBarkTex = createBarkTexture(false, false);
    const birchBarkTex = createBarkTexture(true, false);
    const scorchedBarkTex = createBarkTexture(false, true);
    const pineNeedleTex = createFoliageTexture('#29492f', '#3c6844', '#1b3120');
    const birchLeafTex = createFoliageTexture('#587933', '#789e47', '#3f5a22');
    const poplarLeafTex = createFoliageTexture('#3c5e2c', '#537b3d', '#29421d');

    for (const tex of [
      regularBarkTex,
      birchBarkTex,
      scorchedBarkTex,
      pineNeedleTex,
      birchLeafTex,
      poplarLeafTex
    ]) {
      if (tex) this.textures.push(tex);
    }

    const coniferTrunkGeo = buildTrunkGeometry(2.6, 0.25, 0.14, 0.015);
    const birchTrunkGeo = buildTrunkGeometry(2.8, 0.21, 0.11, 0.03);
    const poplarTrunkGeo = buildTrunkGeometry(3.0, 0.27, 0.15, 0.02);
    const scorchedTrunkGeo = buildTrunkGeometry(2.4, 0.28, 0.14, 0.06);

    const coniferCrownGeo = buildConiferCrownGeometry();
    const birchCrownGeo = buildLeafyCrownGeometry(false);
    const poplarCrownGeo = buildLeafyCrownGeometry(true);
    const scorchedCrownGeo = buildBareDeadCrownGeometry();

    this.geometries.push(
      coniferTrunkGeo,
      birchTrunkGeo,
      poplarTrunkGeo,
      scorchedTrunkGeo,
      coniferCrownGeo,
      birchCrownGeo,
      poplarCrownGeo,
      scorchedCrownGeo
    );

    const makeTrunkMat = (tex: THREE.CanvasTexture | null, color: number, swayScale: number, key: string) => {
      const m = new THREE.MeshStandardMaterial({
        color: tex ? 0xffffff : color,
        map: tex ?? null,
        roughness: 0.9,
        metalness: 0.03
      });
      attachWindSwayShader(m, this.windUniforms, swayScale, key);
      this.materials.push(m);
      return m;
    };

    const makeCrownMat = (
      tex: THREE.CanvasTexture | null,
      color: number,
      roughness: number,
      swayScale: number,
      key: string
    ) => {
      const m = new THREE.MeshStandardMaterial({
        color: tex ? 0xffffff : color,
        map: tex ?? null,
        roughness,
        metalness: 0.02
      });
      attachWindSwayShader(m, this.windUniforms, swayScale, key);
      this.materials.push(m);
      return m;
    };

    const counts: Record<TreeSpeciesKind, number> = {
      conifer: 0,
      birch: 0,
      poplar: 0,
      scorched: 0
    };

    const assignedKinds: TreeSpeciesKind[] = spots.map((sp, i) => {
      if (sp.kind) return sp.kind;
      const mod = i % 7;
      if (mod === 0 || mod === 3) return 'conifer';
      if (mod === 1 || mod === 5) return 'birch';
      if (mod === 6) return 'scorched';
      return 'poplar';
    });

    for (const k of assignedKinds) counts[k]++;

    const makeBucket = (
      kind: TreeSpeciesKind,
      trunkGeo: THREE.BufferGeometry,
      trunkMat: THREE.MeshStandardMaterial,
      crownGeo: THREE.BufferGeometry,
      crownMat: THREE.MeshStandardMaterial
    ): SpeciesBucket => {
      const len = Math.max(1, counts[kind]);
      const trunkInst = new THREE.InstancedMesh(trunkGeo, trunkMat, len);
      const crownInst = new THREE.InstancedMesh(crownGeo, crownMat, len);
      trunkInst.castShadow = true;
      trunkInst.receiveShadow = true;
      crownInst.castShadow = true;
      crownInst.receiveShadow = true;
      trunkInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
      crownInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
      // Initialize unused slot (when count == 0) to zero matrix
      if (counts[kind] === 0) {
        trunkInst.setMatrixAt(0, this.zeroMatrix);
        crownInst.setMatrixAt(0, this.zeroMatrix);
      }
      this.group.add(trunkInst, crownInst);
      return { trunkInst, crownInst, crownMat };
    };

    this.buckets = {
      conifer: makeBucket(
        'conifer',
        coniferTrunkGeo,
        makeTrunkMat(regularBarkTex, 0x4a3525, 0.45, 'tree_trunk_conifer'),
        coniferCrownGeo,
        makeCrownMat(pineNeedleTex, 0x2c4e32, 0.88, 0.85, 'tree_crown_conifer')
      ),
      birch: makeBucket(
        'birch',
        birchTrunkGeo,
        makeTrunkMat(birchBarkTex, 0xdad6ca, 0.75, 'tree_trunk_birch'),
        birchCrownGeo,
        makeCrownMat(birchLeafTex, 0x5c7f36, 0.86, 1.35, 'tree_crown_birch')
      ),
      poplar: makeBucket(
        'poplar',
        poplarTrunkGeo,
        makeTrunkMat(regularBarkTex, 0x4a3525, 0.55, 'tree_trunk_poplar'),
        poplarCrownGeo,
        makeCrownMat(poplarLeafTex, 0x3f612d, 0.86, 1.15, 'tree_crown_poplar')
      ),
      scorched: makeBucket(
        'scorched',
        scorchedTrunkGeo,
        makeTrunkMat(scorchedBarkTex, 0x1e1916, 0.25, 'tree_trunk_scorched'),
        scorchedCrownGeo,
        makeCrownMat(scorchedBarkTex, 0x181512, 0.92, 0.35, 'tree_crown_scorched')
      )
    };

    const nextIdx: Record<TreeSpeciesKind, number> = {
      conifer: 0,
      birch: 0,
      poplar: 0,
      scorched: 0
    };

    for (let i = 0; i < spots.length; i++) {
      const kind = assignedKinds[i];
      const vIdx = nextIdx[kind]++;
      const customScale = spots[i].scale ?? 1.0;
      const tree: DestructibleTree = {
        x: spots[i].x,
        z: spots[i].z,
        kind,
        variantIdx: vIdx,
        baseYaw: i * 1.13,
        crownScaleXZ: (0.92 + ((i * 7) % 5) * 0.08) * customScale,
        crownScaleY: (0.95 + ((i * 11) % 4) * 0.09) * customScale,
        state: 'standing',
        fallAngle: 0,
        fallVel: 0,
        fallDirX: 1,
        fallDirZ: 0,
        crownCrushed: 0
      };
      this.trees.push(tree);
      if (kind === 'conifer') {
        const tint = new THREE.Color(i % 2 === 0 ? 0xffffff : 0xd0eadb);
        this.buckets.conifer.crownInst.setColorAt(vIdx, tint);
      } else if (kind === 'birch') {
        const tint = new THREE.Color(i % 2 === 0 ? 0xffffff : 0xeef2b8);
        this.buckets.birch.crownInst.setColorAt(vIdx, tint);
      }
    }

    if (this.buckets.conifer.crownInst.instanceColor) {
      this.buckets.conifer.crownInst.instanceColor.needsUpdate = true;
    }
    if (this.buckets.birch.crownInst.instanceColor) {
      this.buckets.birch.crownInst.instanceColor.needsUpdate = true;
    }

    this.syncAll();
  }

  public setWind(elapsedSec: number, strength: number, dirX: number, dirZ: number): void {
    this.windUniforms.uWindTime.value = elapsedSec;
    this.windUniforms.uWindStrength.value = strength;
    this.windUniforms.uWindDir.value.set(dirX, dirZ);
  }

  public setWetSurface(wetness: number): void {
    const r = THREE.MathUtils.lerp(0.87, 0.56, wetness);
    this.buckets.conifer.crownMat.roughness = r;
    this.buckets.birch.crownMat.roughness = r;
    this.buckets.poplar.crownMat.roughness = r;
  }

  private syncAll(): void {
    for (let i = 0; i < this.trees.length; i++) {
      this.syncTree(i);
    }
    for (const k of ['conifer', 'birch', 'poplar', 'scorched'] as TreeSpeciesKind[]) {
      this.buckets[k].trunkInst.instanceMatrix.needsUpdate = true;
      this.buckets[k].crownInst.instanceMatrix.needsUpdate = true;
    }
  }

  private syncTree(idx: number): void {
    const t = this.trees[idx];
    const bucket = this.buckets[t.kind];
    if (t.state === 'shattered') {
      bucket.trunkInst.setMatrixAt(t.variantIdx, this.zeroMatrix);
      bucket.crownInst.setMatrixAt(t.variantIdx, this.zeroMatrix);
      return;
    }

    this.rootScratch.position.set(t.x, 0.14, t.z);
    if (t.fallAngle > 0.001) {
      this.dirScratch.set(t.fallDirX, 0, t.fallDirZ).normalize();
      this.axisScratch.crossVectors(this.upVec, this.dirScratch).normalize();
      this.rootScratch.quaternion.setFromAxisAngle(this.axisScratch, t.fallAngle);
    } else {
      this.rootScratch.quaternion.identity();
    }
    this.rootScratch.updateMatrixWorld(true);

    this.childScratch.position.set(0, 0, 0);
    this.childScratch.rotation.set(0, t.baseYaw, 0);
    this.childScratch.scale.set(1, 1, 1);
    this.childScratch.updateMatrixWorld(true);
    bucket.trunkInst.setMatrixAt(t.variantIdx, this.childScratch.matrixWorld);

    if (t.crownCrushed >= 0.98) {
      bucket.crownInst.setMatrixAt(t.variantIdx, this.zeroMatrix);
    } else {
      const squash = 1 - t.crownCrushed * 0.72;
      this.childScratch.scale.set(
        t.crownScaleXZ * (1 + t.crownCrushed * 0.25),
        t.crownScaleY * squash,
        t.crownScaleXZ * (1 + t.crownCrushed * 0.25)
      );
      this.childScratch.updateMatrixWorld(true);
      bucket.crownInst.setMatrixAt(t.variantIdx, this.childScratch.matrixWorld);
    }
  }

  public findSegmentHit(
    start: THREE.Vector3,
    end: THREE.Vector3,
    shellRadius: number,
    outHit: THREE.Vector3
  ): boolean {
    const dx = end.x - start.x;
    const dy = end.y - start.y;
    const dz = end.z - start.z;
    const steps = Math.max(1, Math.ceil(Math.hypot(dx, dy, dz) / 0.8));

    for (let s = 1; s <= steps; s++) {
      const t = s / steps;
      const px = start.x + dx * t;
      const py = start.y + dy * t;
      const pz = start.z + dz * t;
      if (py > 5.4) continue;

      for (let i = 0; i < this.trees.length; i++) {
        const tree = this.trees[i];
        if (tree.state !== 'standing') continue;
        const tx = px - tree.x;
        const tz = pz - tree.z;
        const hitRad = (py > 2.2 ? 1.55 : 0.45) + shellRadius;
        if (tx * tx + tz * tz <= hitRad * hitRad && py >= 0.2) {
          outHit.set(px, py, pz);
          return true;
        }
      }
    }
    return false;
  }

  public isPointBlockedByTree(x: number, z: number, radius: number): boolean {
    const r = radius + 0.55;
    const rSq = r * r;
    for (let i = 0; i < this.trees.length; i++) {
      const t = this.trees[i];
      if (t.state !== 'standing') continue;
      const dx = x - t.x;
      const dz = z - t.z;
      if (dx * dx + dz * dz < rSq) {
        return true;
      }
    }
    return false;
  }

  public interactWithTank(
    tankPos: THREE.Vector3,
    tankRadius: number,
    tankVx: number,
    tankVz: number,
    tankSpeed: number,
    debris: TeardownDebrisSystem,
    onCrushBump: (intensity: number) => void
  ): number {
    let speedMult = 1.0;
    const absSpeed = Math.abs(tankSpeed);

    for (let i = 0; i < this.trees.length; i++) {
      const t = this.trees[i];
      if (t.state === 'shattered') continue;

      if (t.state === 'standing') {
        const dx = t.x - tankPos.x;
        const dz = t.z - tankPos.z;
        const hitR = tankRadius + 0.55;
        if (dx * dx + dz * dz < hitR * hitR) {
          const dirLen = Math.hypot(tankVx, tankVz);
          const dirX = dirLen > 0.4 ? tankVx / dirLen : dx / Math.max(0.1, Math.hypot(dx, dz));
          const dirZ = dirLen > 0.4 ? tankVz / dirLen : dz / Math.max(0.1, Math.hypot(dx, dz));

          t.state = 'falling';
          t.fallDirX = dirX;
          t.fallDirZ = dirZ;
          t.fallVel = 2.6 + Math.min(3.5, absSpeed * 0.28);
          debris.spawnTreeSplinters(t.x, t.z, dirX, dirZ, 12);
          onCrushBump(0.32);
          speedMult = Math.min(speedMult, 0.92);
        }
      } else if (t.state === 'felled' && absSpeed > 1.2) {
        const crownX = t.x + t.fallDirX * 3.1;
        const crownZ = t.z + t.fallDirZ * 3.1;
        const trunkMidX = t.x + t.fallDirX * 1.4;
        const trunkMidZ = t.z + t.fallDirZ * 1.4;
        const dCrownSq = (crownX - tankPos.x) ** 2 + (crownZ - tankPos.z) ** 2;
        const dTrunkSq = (trunkMidX - tankPos.x) ** 2 + (trunkMidZ - tankPos.z) ** 2;
        const crushR = tankRadius + 1.3;

        if (absSpeed >= 6.0 && (dTrunkSq < crushR * crushR || dCrownSq < crushR * crushR)) {
          t.state = 'shattered';
          t.crownCrushed = 1.0;
          debris.spawnTreeSplinters(trunkMidX, trunkMidZ, tankVx * 0.18, tankVz * 0.18, 12);
          onCrushBump(0.28);
          this.syncTree(i);
          this.buckets[t.kind].trunkInst.instanceMatrix.needsUpdate = true;
          this.buckets[t.kind].crownInst.instanceMatrix.needsUpdate = true;
          speedMult = Math.min(speedMult, 0.94);
        } else if (t.crownCrushed < 1.0 && dCrownSq < crushR * crushR) {
          t.crownCrushed = 1.0;
          debris.spawnTreeSplinters(crownX, crownZ, tankVx * 0.15, tankVz * 0.15, 7);
          this.syncTree(i);
          this.buckets[t.kind].crownInst.instanceMatrix.needsUpdate = true;
        }
      }
    }
    return speedMult;
  }

  public applyExplosion(
    center: THREE.Vector3,
    blastRadius: number,
    debris: TeardownDebrisSystem
  ): void {
    const r = blastRadius + 1.6;
    const rSq = r * r;
    const dirtyKinds = new Set<TreeSpeciesKind>();

    for (let i = 0; i < this.trees.length; i++) {
      const t = this.trees[i];
      if (t.state === 'shattered') continue;
      const dx = t.x - center.x;
      const dz = t.z - center.z;
      const distSq = dx * dx + dz * dz;
      if (distSq > rSq) continue;

      const dist = Math.max(0.15, Math.sqrt(distSq));
      const nx = dx / dist;
      const nz = dz / dist;

      if (dist < blastRadius * 0.55) {
        t.state = 'shattered';
        debris.spawnTreeSplinters(t.x, t.z, nx, nz, 14);
        this.syncTree(i);
        dirtyKinds.add(t.kind);
      } else if (t.state === 'standing') {
        t.state = 'falling';
        t.fallDirX = nx;
        t.fallDirZ = nz;
        t.fallVel = 4.2;
        debris.spawnTreeSplinters(t.x, t.z, nx, nz, 8);
      }
    }

    for (const k of dirtyKinds) {
      this.buckets[k].trunkInst.instanceMatrix.needsUpdate = true;
      this.buckets[k].crownInst.instanceMatrix.needsUpdate = true;
    }
  }

  public update(dt: number): void {
    const dirtyKinds = new Set<TreeSpeciesKind>();
    const targetFallAngle = Math.PI * 0.47;

    for (let i = 0; i < this.trees.length; i++) {
      const t = this.trees[i];
      if (t.state !== 'falling') continue;

      dirtyKinds.add(t.kind);
      t.fallVel += (5.8 + Math.sin(t.fallAngle) * 7.5) * dt;
      t.fallAngle += t.fallVel * dt;

      if (t.fallAngle >= targetFallAngle) {
        t.fallAngle = targetFallAngle;
        if (Math.abs(t.fallVel) > 2.8) {
          t.fallVel = -Math.abs(t.fallVel) * 0.22;
        } else {
          t.fallVel = 0;
          t.state = 'felled';
        }
      }

      this.syncTree(i);
    }

    for (const k of dirtyKinds) {
      this.buckets[k].trunkInst.instanceMatrix.needsUpdate = true;
      this.buckets[k].crownInst.instanceMatrix.needsUpdate = true;
    }
  }

  public reset(): void {
    for (let i = 0; i < this.trees.length; i++) {
      const t = this.trees[i];
      t.state = 'standing';
      t.fallAngle = 0;
      t.fallVel = 0;
      t.crownCrushed = 0;
    }
    this.syncAll();
  }

  public dispose(): void {
    for (const g of this.geometries) g.dispose();
    for (const m of this.materials) m.dispose();
    for (const t of this.textures) t.dispose();
  }
}
