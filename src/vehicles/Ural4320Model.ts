import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';

export interface Ural4320MeshParts {
  root: THREE.Group;
  hullGroup: THREE.Group;
  setWheelPhase: (phase: number) => void;
  setTailgateOpen: (open: boolean) => void;
  dispose: () => void;
}

function createUralCamoPbr(): {
  map: THREE.CanvasTexture | null;
  bumpMap: THREE.CanvasTexture | null;
} {
  if (typeof document === 'undefined') return { map: null, bumpMap: null };
  const s = 512;
  const canvas = document.createElement('canvas');
  canvas.width = s;
  canvas.height = s;
  const ctx = canvas.getContext('2d');
  const bumpCanvas = document.createElement('canvas');
  bumpCanvas.width = s;
  bumpCanvas.height = s;
  const bCtx = bumpCanvas.getContext('2d');
  if (!ctx || !bCtx) return { map: null, bumpMap: null };

  ctx.fillStyle = '#4c5938';
  ctx.fillRect(0, 0, s, s);

  ctx.fillStyle = '#384329';
  ctx.beginPath();
  ctx.ellipse(116, 128, 96, 64, 0.3, 0, Math.PI * 2);
  ctx.fill();
  ctx.beginPath();
  ctx.ellipse(392, 356, 104, 68, -0.4, 0, Math.PI * 2);
  ctx.fill();

  ctx.fillStyle = '#65704a';
  ctx.beginPath();
  ctx.ellipse(348, 116, 84, 52, -0.2, 0, Math.PI * 2);
  ctx.fill();
  ctx.beginPath();
  ctx.ellipse(164, 388, 92, 56, 0.25, 0, Math.PI * 2);
  ctx.fill();

  bCtx.fillStyle = '#848484';
  bCtx.fillRect(0, 0, s, s);
  ctx.strokeStyle = 'rgba(20, 24, 15, 0.36)';
  ctx.lineWidth = 2;
  bCtx.strokeStyle = '#303030';
  bCtx.lineWidth = 3;
  for (let p = 0; p < s; p += 128) {
    ctx.strokeRect(p, 0, 128, s);
    bCtx.strokeRect(p, 0, 128, s);
  }
  for (let i = 0; i < 1200; i++) {
    const px = (i * 149) % s;
    const py = (i * 227) % s;
    ctx.fillStyle = i % 3 === 0 ? 'rgba(130, 124, 92, 0.16)' : 'rgba(22, 24, 18, 0.14)';
    ctx.fillRect(px, py, 2, 2);
    bCtx.fillStyle = i % 2 === 0 ? '#9c9c9c' : '#646464';
    bCtx.fillRect(px, py, 2, 2);
  }

  const map = new THREE.CanvasTexture(canvas);
  map.wrapS = THREE.RepeatWrapping;
  map.wrapT = THREE.RepeatWrapping;
  map.magFilter = THREE.LinearFilter;
  map.minFilter = THREE.LinearMipmapLinearFilter;
  map.colorSpace = THREE.SRGBColorSpace;

  const bumpMap = new THREE.CanvasTexture(bumpCanvas);
  bumpMap.wrapS = THREE.RepeatWrapping;
  bumpMap.wrapT = THREE.RepeatWrapping;
  bumpMap.colorSpace = THREE.NoColorSpace;
  return { map, bumpMap };
}

function createRibbedCanvasTarpPbr(): {
  map: THREE.CanvasTexture | null;
  bumpMap: THREE.CanvasTexture | null;
} {
  if (typeof document === 'undefined') return { map: null, bumpMap: null };
  const s = 512;
  const canvas = document.createElement('canvas');
  canvas.width = s;
  canvas.height = s;
  const ctx = canvas.getContext('2d');
  const bumpCanvas = document.createElement('canvas');
  bumpCanvas.width = s;
  bumpCanvas.height = s;
  const bCtx = bumpCanvas.getContext('2d');
  if (!ctx || !bCtx) return { map: null, bumpMap: null };

  ctx.fillStyle = '#736d4b';
  ctx.fillRect(0, 0, s, s);
  bCtx.fillStyle = '#808080';
  bCtx.fillRect(0, 0, s, s);

  for (let x = 0; x < s; x += 36) {
    ctx.fillStyle = 'rgba(42, 40, 26, 0.28)';
    ctx.fillRect(x, 0, 6, s);
    ctx.fillStyle = 'rgba(155, 148, 108, 0.22)';
    ctx.fillRect(x + 6, 0, 5, s);

    bCtx.fillStyle = '#c8c8c8';
    bCtx.fillRect(x, 0, 7, s);
    bCtx.fillStyle = '#484848';
    bCtx.fillRect(x + 8, 0, 6, s);
  }
  for (let y = 0; y < s; y += 64) {
    ctx.fillStyle = 'rgba(48, 45, 30, 0.16)';
    ctx.fillRect(0, y, s, 3);
  }

  const grad = ctx.createLinearGradient(0, 340, 0, s);
  grad.addColorStop(0, 'rgba(54, 48, 32, 0)');
  grad.addColorStop(1, 'rgba(54, 48, 32, 0.36)');
  ctx.fillStyle = grad;
  ctx.fillRect(0, 340, s, 172);

  const map = new THREE.CanvasTexture(canvas);
  map.wrapS = THREE.RepeatWrapping;
  map.wrapT = THREE.RepeatWrapping;
  map.magFilter = THREE.LinearFilter;
  map.minFilter = THREE.LinearMipmapLinearFilter;
  map.colorSpace = THREE.SRGBColorSpace;

  const bumpMap = new THREE.CanvasTexture(bumpCanvas);
  bumpMap.wrapS = THREE.RepeatWrapping;
  bumpMap.wrapT = THREE.RepeatWrapping;
  bumpMap.colorSpace = THREE.NoColorSpace;
  return { map, bumpMap };
}

class UralBatchCollector {
  private readonly buckets = new Map<THREE.Material, THREE.BufferGeometry[]>();
  private readonly tmpMatrix = new THREE.Matrix4();
  private readonly tmpQuat = new THREE.Quaternion();
  private readonly tmpEuler = new THREE.Euler();
  private readonly tmpPos = new THREE.Vector3();
  private readonly tmpScale = new THREE.Vector3(1, 1, 1);

  public add(
    geo: THREE.BufferGeometry,
    mat: THREE.Material,
    px: number,
    py: number,
    pz: number,
    rx = 0,
    ry = 0,
    rz = 0
  ): void {
    const g = geo.index ? geo.toNonIndexed() : geo.clone();
    this.tmpPos.set(px, py, pz);
    this.tmpEuler.set(rx, ry, rz);
    this.tmpQuat.setFromEuler(this.tmpEuler);
    this.tmpMatrix.compose(this.tmpPos, this.tmpQuat, this.tmpScale);
    g.applyMatrix4(this.tmpMatrix);

    let list = this.buckets.get(mat);
    if (!list) {
      list = [];
      this.buckets.set(mat, list);
    }
    list.push(g);
  }

  public flushInto(
    parent: THREE.Group,
    trackGeo: <T extends THREE.BufferGeometry>(g: T) => T,
    castShadow = true
  ): void {
    for (const [mat, parts] of this.buckets.entries()) {
      const merged = mergeGeometries(parts, false);
      for (const p of parts) p.dispose();
      if (!merged) continue;
      trackGeo(merged);
      const mesh = new THREE.Mesh(merged, mat);
      mesh.castShadow = castShadow;
      mesh.receiveShadow = true;
      parent.add(mesh);
    }
    this.buckets.clear();
  }
}

/**
 * Builds a military Ural-4320 6x6 cargo truck matching the user's reference image:
 * - Long olive-camo hood with 8-slat vertical radiator grille, side cooling louvers & flared fenders
 * - Split windshield, 3 amber roof clearance lights, mirrors, fuel tank & rear-cab spare tire
 * - Ribbed khaki canvas cargo tent with wooden sideboards, interior supply crates & hinged rear tailgate
 * - 6x6 spinning lugged off-road tires
 */
export function buildProceduralUral4320Model(): Ural4320MeshParts {
  const geometries: THREE.BufferGeometry[] = [];
  const materials: THREE.Material[] = [];
  const textures: THREE.Texture[] = [];

  const trackGeo = <T extends THREE.BufferGeometry>(g: T): T => {
    geometries.push(g);
    return g;
  };
  const trackMat = <T extends THREE.Material>(m: T): T => {
    materials.push(m);
    return m;
  };

  const { map: camoTex, bumpMap: camoBump } = createUralCamoPbr();
  const { map: tarpTex, bumpMap: tarpBump } = createRibbedCanvasTarpPbr();
  if (camoTex) textures.push(camoTex);
  if (camoBump) textures.push(camoBump);
  if (tarpTex) textures.push(tarpTex);
  if (tarpBump) textures.push(tarpBump);

  const cabPaintMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: camoTex ? 0xffffff : 0x4c5938,
      map: camoTex ?? null,
      bumpMap: camoBump ?? null,
      bumpScale: 0.012,
      roughness: 0.68,
      metalness: 0.2
    })
  );
  const darkMetalMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x222624, roughness: 0.56, metalness: 0.42 })
  );
  const rimOliveMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x445032, roughness: 0.72, metalness: 0.22 })
  );
  const tarpMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: tarpTex ? 0xffffff : 0x746e4c,
      map: tarpTex ?? null,
      bumpMap: tarpBump ?? null,
      bumpScale: 0.022,
      roughness: 0.88,
      metalness: 0.04
    })
  );
  const crateWoodMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x7f6845, roughness: 0.88, metalness: 0.04 })
  );
  const glassMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x192c38, roughness: 0.16, metalness: 0.75 })
  );
  const tireMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x17191b, roughness: 0.9, metalness: 0.05 })
  );
  const headlightMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0xfff5c0,
      emissive: 0xffd54f,
      emissiveIntensity: 1.0,
      roughness: 0.2
    })
  );
  const amberLightMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0xff9800,
      emissive: 0xff6f00,
      emissiveIntensity: 0.95
    })
  );
  const taillightMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0xe53935,
      emissive: 0xb71c1c,
      emissiveIntensity: 0.85
    })
  );
  const plateMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x202225, roughness: 0.6 })
  );

  const root = new THREE.Group();
  const hullGroup = new THREE.Group();
  root.add(hullGroup);

  const batch = new UralBatchCollector();
  const tmpGeos: THREE.BufferGeometry[] = [];
  const tempGeo = <T extends THREE.BufferGeometry>(g: T): T => {
    tmpGeos.push(g);
    return g;
  };

  // Frame rails & heavy front steel bumper with tow hooks & license plate
  batch.add(tempGeo(new THREE.BoxGeometry(1.12, 0.26, 6.45)), darkMetalMat, 0, 0.78, 0.25);
  batch.add(tempGeo(new THREE.BoxGeometry(2.38, 0.26, 0.26)), darkMetalMat, 0, 0.86, -3.14);
  batch.add(tempGeo(new THREE.BoxGeometry(0.46, 0.14, 0.04)), plateMat, 0, 0.84, -3.28);

  // Characteristic long Ural-4320 engine hood + nose radiator cowling
  batch.add(tempGeo(new THREE.BoxGeometry(1.42, 0.82, 1.56)), cabPaintMat, 0, 1.52, -2.18);
  batch.add(tempGeo(new THREE.BoxGeometry(1.36, 0.76, 0.12)), darkMetalMat, 0, 1.48, -2.95);
  // 8 vertical radiator grille slats
  const slatGeo = tempGeo(new THREE.BoxGeometry(0.05, 0.64, 0.06));
  for (let i = -3.5; i <= 3.5; i += 1.0) {
    batch.add(slatGeo, cabPaintMat, i * 0.15, 1.48, -3.02);
  }
  // Side hood louvers
  const hoodLouverGeo = tempGeo(new THREE.BoxGeometry(0.04, 0.28, 0.07));
  for (const sx of [-0.72, 0.72]) {
    for (let k = 0; k < 6; k++) {
      batch.add(hoodLouverGeo, darkMetalMat, sx, 1.54, -2.65 + k * 0.17);
    }
  }

  // Wide flared front fenders + twin round headlights & bumper mudguards
  const fenderGeo = tempGeo(new THREE.BoxGeometry(0.56, 0.12, 1.38));
  const fenderLipGeo = tempGeo(new THREE.BoxGeometry(0.56, 0.34, 0.1));
  const hlPodGeo = tempGeo(new THREE.BoxGeometry(0.24, 0.2, 0.2));
  const hlLensGeo = tempGeo(new THREE.CylinderGeometry(0.075, 0.075, 0.05, 10));
  hlLensGeo.rotateX(Math.PI * 0.5);
  for (const sx of [-0.94, 0.94]) {
    batch.add(fenderGeo, cabPaintMat, sx, 1.32, -2.18);
    batch.add(fenderLipGeo, cabPaintMat, sx, 1.18, -2.84, 0.32);
    batch.add(hlPodGeo, darkMetalMat, sx * 0.98, 1.24, -2.88);
    batch.add(hlLensGeo, headlightMat, sx * 0.98, 1.24, -2.99);
  }

  // Cab body, split angled windshield, side doors, steps, mirrors & 3 roof amber clearance lights
  batch.add(tempGeo(new THREE.BoxGeometry(2.14, 0.78, 1.32)), cabPaintMat, 0, 1.56, -0.84);
  batch.add(tempGeo(new THREE.BoxGeometry(2.06, 0.62, 1.18)), cabPaintMat, 0, 2.24, -0.78);
  batch.add(tempGeo(new THREE.BoxGeometry(2.1, 0.1, 1.26)), cabPaintMat, 0, 2.56, -0.78);
  // Windshield glass + center pillar
  batch.add(tempGeo(new THREE.BoxGeometry(1.78, 0.44, 0.08)), glassMat, 0, 2.24, -1.36, -0.18);
  batch.add(tempGeo(new THREE.BoxGeometry(0.08, 0.48, 0.1)), cabPaintMat, 0, 2.24, -1.37, -0.18);
  // Side door windows + mirrors + boarding steps + saddle fuel tanks
  const doorGlassGeo = tempGeo(new THREE.BoxGeometry(0.06, 0.38, 0.72));
  const mirrorArmGeo = tempGeo(new THREE.BoxGeometry(0.24, 0.03, 0.04));
  const mirrorHeadGeo = tempGeo(new THREE.BoxGeometry(0.05, 0.34, 0.16));
  const stepGeo = tempGeo(new THREE.BoxGeometry(0.22, 0.06, 0.48));
  for (const sx of [-1.05, 1.05]) {
    const sign = Math.sign(sx);
    batch.add(doorGlassGeo, glassMat, sx, 2.24, -0.74);
    batch.add(mirrorArmGeo, darkMetalMat, sx + sign * 0.14, 2.28, -1.24);
    batch.add(mirrorHeadGeo, darkMetalMat, sx + sign * 0.26, 2.16, -1.24, 0, sign * -0.2);
    batch.add(stepGeo, darkMetalMat, sx + sign * 0.06, 0.88, -0.96);
  }
  // Right-side fuel tank & left-side battery/tool box between cab and rear axles
  batch.add(tempGeo(new THREE.BoxGeometry(0.46, 0.42, 0.96)), darkMetalMat, 0.9, 0.92, 0.12);
  batch.add(tempGeo(new THREE.BoxGeometry(0.44, 0.38, 0.84)), darkMetalMat, -0.9, 0.92, 0.12);

  // 3 Amber roof clearance lights
  const roofLampGeo = tempGeo(new THREE.BoxGeometry(0.11, 0.08, 0.11));
  for (const lx of [-0.26, 0, 0.26]) {
    batch.add(roofLampGeo, amberLightMat, lx, 2.64, -1.32);
  }

  // Upright spare tire mounted behind the cab (distinctive silhouette in photo!)
  const spareTire = tempGeo(new THREE.CylinderGeometry(0.54, 0.54, 0.36, 14));
  batch.add(spareTire, tireMat, -0.42, 1.82, 0.08, Math.PI * 0.5, 0, 0);
  const spareRim = tempGeo(new THREE.CylinderGeometry(0.28, 0.28, 0.39, 10));
  batch.add(spareRim, rimOliveMat, -0.42, 1.82, 0.08, Math.PI * 0.5, 0, 0);

  // Rear flatbed wooden body + interior supply crates + arched ribbed khaki canvas canopy
  batch.add(tempGeo(new THREE.BoxGeometry(2.38, 0.18, 3.62)), darkMetalMat, 0, 1.24, 1.88);
  // Left & right sideboards + front bulkhead
  batch.add(tempGeo(new THREE.BoxGeometry(0.12, 0.72, 3.58)), cabPaintMat, -1.14, 1.68, 1.88);
  batch.add(tempGeo(new THREE.BoxGeometry(0.12, 0.72, 3.58)), cabPaintMat, 1.14, 1.68, 1.88);
  batch.add(tempGeo(new THREE.BoxGeometry(2.34, 0.72, 0.12)), cabPaintMat, 0, 1.68, 0.14);

  // Interior crates & ammo boxes visible when tailgate is open
  const crateGeo = tempGeo(new THREE.BoxGeometry(0.76, 0.46, 0.92));
  batch.add(crateGeo, crateWoodMat, -0.52, 1.56, 2.84);
  batch.add(crateGeo, crateWoodMat, 0.5, 1.56, 2.74);
  batch.add(tempGeo(new THREE.BoxGeometry(0.68, 0.4, 0.68)), crateWoodMat, -0.42, 2.0, 2.75);

  // Ribbed canvas tent body (arched roof + straight side tarps, open at rear)
  batch.add(tempGeo(new THREE.BoxGeometry(0.1, 1.16, 3.56)), tarpMat, -1.18, 2.26, 1.88);
  batch.add(tempGeo(new THREE.BoxGeometry(0.1, 1.16, 3.56)), tarpMat, 1.18, 2.26, 1.88);
  batch.add(tempGeo(new THREE.BoxGeometry(2.36, 1.16, 0.1)), tarpMat, 0, 2.26, 0.16);
  // Arched canopy roof made from 3 pitched facets
  batch.add(tempGeo(new THREE.BoxGeometry(1.52, 0.12, 3.58)), tarpMat, 0, 3.04, 1.88);
  batch.add(tempGeo(new THREE.BoxGeometry(0.64, 0.12, 3.58)), tarpMat, -0.92, 2.9, 1.88, 0, 0, 0.44);
  batch.add(tempGeo(new THREE.BoxGeometry(0.64, 0.12, 3.58)), tarpMat, 0.92, 2.9, 1.88, 0, 0, -0.44);
  // Visible canvas rib straps along roof
  const ribGeo = tempGeo(new THREE.BoxGeometry(2.38, 0.06, 0.07));
  for (let r = 0; r < 6; r++) {
    batch.add(ribGeo, tarpMat, 0, 3.09, 0.35 + r * 0.62);
  }
  // Taillights
  const tailGeo = tempGeo(new THREE.BoxGeometry(0.22, 0.12, 0.08));
  for (const sx of [-0.92, 0.92]) {
    batch.add(tailGeo, taillightMat, sx, 1.16, 3.68);
  }

  batch.flushInto(hullGroup, trackGeo, true);

  // Hinged rear tailgate (drops open smoothly for boarding civilians)
  const tailgatePivot = new THREE.Group();
  tailgatePivot.position.set(0, 1.32, 3.68);
  const tailgateMesh = new THREE.Mesh(
    trackGeo(new THREE.BoxGeometry(2.28, 0.7, 0.1)),
    cabPaintMat
  );
  tailgateMesh.position.set(0, 0.36, 0);
  tailgateMesh.castShadow = true;
  tailgatePivot.add(tailgateMesh);
  hullGroup.add(tailgatePivot);

  // 6x6 Heavy Spinning Off-Road Tires
  const wheelGeo = trackGeo(new THREE.CylinderGeometry(0.56, 0.56, 0.4, 16));
  wheelGeo.rotateZ(Math.PI * 0.5);
  const rimGeo = trackGeo(new THREE.CylinderGeometry(0.29, 0.29, 0.43, 10));
  rimGeo.rotateZ(Math.PI * 0.5);
  const hubGeo = trackGeo(new THREE.CylinderGeometry(0.12, 0.12, 0.46, 8));
  hubGeo.rotateZ(Math.PI * 0.5);

  const axleZ = [-2.12, 1.12, 2.46];
  const wheelPositions: Array<{ x: number; y: number; z: number }> = [];
  for (const sx of [-1.06, 1.06]) {
    for (const wz of axleZ) {
      wheelPositions.push({ x: sx, y: 0.56, z: wz });
    }
  }

  const wheelInst = new THREE.InstancedMesh(wheelGeo, tireMat, wheelPositions.length);
  const rimInst = new THREE.InstancedMesh(rimGeo, rimOliveMat, wheelPositions.length);
  const hubInst = new THREE.InstancedMesh(hubGeo, darkMetalMat, wheelPositions.length);
  for (const im of [wheelInst, rimInst, hubInst]) {
    im.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    im.frustumCulled = false;
    im.castShadow = true;
    im.receiveShadow = true;
  }
  hullGroup.add(wheelInst, rimInst, hubInst);

  const wheelObj = new THREE.Object3D();
  const applyWheelPhase = (phase: number): void => {
    for (let i = 0; i < wheelPositions.length; i++) {
      const wp = wheelPositions[i];
      wheelObj.position.set(wp.x, wp.y, wp.z);
      wheelObj.rotation.set(-phase * 1.9, 0, 0);
      wheelObj.scale.set(1, 1, 1);
      wheelObj.updateMatrix();
      wheelInst.setMatrixAt(i, wheelObj.matrix);
      rimInst.setMatrixAt(i, wheelObj.matrix);
      hubInst.setMatrixAt(i, wheelObj.matrix);
    }
    wheelInst.instanceMatrix.needsUpdate = true;
    rimInst.instanceMatrix.needsUpdate = true;
    hubInst.instanceMatrix.needsUpdate = true;
  };
  applyWheelPhase(0);

  for (const g of tmpGeos) g.dispose();

  return {
    root,
    hullGroup,
    setWheelPhase: applyWheelPhase,
    setTailgateOpen: (open: boolean) => {
      tailgatePivot.rotation.x = open ? 1.52 : 0;
    },
    dispose: () => {
      for (const g of geometries) g.dispose();
      for (const m of materials) m.dispose();
      for (const t of textures) t.dispose();
    }
  };
}
