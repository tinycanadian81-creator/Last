import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';

export interface TankMeshParts {
  root: THREE.Group;
  suspensionGroup: THREE.Group;
  hullGroup: THREE.Group;
  turretPivot: THREE.Group;
  barrelPivot: THREE.Group;
  muzzleTip: THREE.Object3D;
  mgMuzzleTip: THREE.Object3D;
  leftWheels: THREE.Mesh[];
  rightWheels: THREE.Mesh[];
  updateTracks: (leftPhase: number, rightPhase: number) => void;
  setDamageFlash: (flashing: boolean) => void;
  setWetSurface?: (wetness: number) => void;
  disposables: {
    geometries: THREE.BufferGeometry[];
    materials: THREE.Material[];
    textures: THREE.Texture[];
  };
}

function createDesertCamoPbr(): {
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

  ctx.fillStyle = '#a89270';
  ctx.fillRect(0, 0, s, s);
  ctx.fillStyle = '#8b7556';
  const blotches: readonly [number, number, number, number][] = [
    [36, 44, 108, 68],
    [256, 24, 144, 76],
    [144, 184, 132, 84],
    [376, 216, 112, 96],
    [44, 336, 148, 88],
    [280, 372, 164, 84]
  ];
  for (const [x, y, w, h] of blotches) {
    ctx.beginPath();
    ctx.ellipse(x + w * 0.5, y + h * 0.5, w * 0.5, h * 0.42, 0.35, 0, Math.PI * 2);
    ctx.fill();
  }

  bCtx.fillStyle = '#888888';
  bCtx.fillRect(0, 0, s, s);

  ctx.strokeStyle = 'rgba(42, 34, 26, 0.34)';
  ctx.lineWidth = 2.5;
  bCtx.strokeStyle = '#303030';
  bCtx.lineWidth = 3;
  for (let y = 64; y < s; y += 128) {
    ctx.beginPath();
    ctx.moveTo(0, y);
    ctx.lineTo(s, y);
    ctx.stroke();
    bCtx.beginPath();
    bCtx.moveTo(0, y);
    bCtx.lineTo(s, y);
    bCtx.stroke();
  }
  for (let x = 64; x < s; x += 128) {
    ctx.beginPath();
    ctx.moveTo(x, 0);
    ctx.lineTo(x, s);
    ctx.stroke();
    bCtx.beginPath();
    bCtx.moveTo(x, 0);
    bCtx.lineTo(x, s);
    bCtx.stroke();
  }

  for (let i = 0; i < 1400; i++) {
    const px = (i * 137) % s;
    const py = (i * 251) % s;
    ctx.fillStyle = i % 3 === 0 ? 'rgba(225, 206, 175, 0.14)' : 'rgba(35, 28, 20, 0.16)';
    ctx.fillRect(px, py, 2, 2);
    bCtx.fillStyle = i % 2 === 0 ? '#a4a4a4' : '#646464';
    bCtx.fillRect(px, py, 2, 2);
  }

  const map = new THREE.CanvasTexture(canvas);
  map.wrapS = THREE.RepeatWrapping;
  map.wrapT = THREE.RepeatWrapping;
  map.colorSpace = THREE.SRGBColorSpace;

  const bumpMap = new THREE.CanvasTexture(bumpCanvas);
  bumpMap.wrapS = THREE.RepeatWrapping;
  bumpMap.wrapT = THREE.RepeatWrapping;
  bumpMap.colorSpace = THREE.NoColorSpace;
  return { map, bumpMap };
}



function createTrackTreadTexture(): THREE.CanvasTexture | null {
  if (typeof document === 'undefined') return null;
  const canvas = document.createElement('canvas');
  canvas.width = 64;
  canvas.height = 128;
  const ctx = canvas.getContext('2d');
  if (!ctx) return null;

  ctx.fillStyle = '#1c1d1f';
  ctx.fillRect(0, 0, 64, 128);

  for (let y = 0; y < 128; y += 16) {
    ctx.fillStyle = '#383a3e';
    ctx.fillRect(4, y + 2, 56, 8);
    ctx.fillStyle = '#252729';
    ctx.fillRect(8, y + 3, 20, 6);
    ctx.fillRect(36, y + 3, 20, 6);
    ctx.fillStyle = '#4e5258';
    ctx.fillRect(29, y + 1, 6, 10);
  }

  const tex = new THREE.CanvasTexture(canvas);
  tex.wrapS = THREE.RepeatWrapping;
  tex.wrapT = THREE.RepeatWrapping;
  tex.repeat.set(1, 7);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

function sampleTrackLoop(
  tNorm: number,
  outPos: { y: number; z: number; rx: number }
): void {
  const t = ((tNorm % 1) + 1) % 1;
  if (t < 0.38) {
    const u = t / 0.38;
    outPos.z = -2.3 + u * 4.6;
    outPos.y = 0.06;
    outPos.rx = 0;
  } else if (t < 0.5) {
    const u = (t - 0.38) / 0.12;
    const angle = -Math.PI * 0.5 + u * Math.PI;
    outPos.z = 2.32 + Math.cos(angle) * 0.58;
    outPos.y = 0.47 + Math.sin(angle) * 0.41;
    outPos.rx = -angle - Math.PI * 0.5;
  } else if (t < 0.88) {
    const u = (t - 0.5) / 0.38;
    outPos.z = 2.35 - u * 4.7;
    outPos.y = 0.88;
    outPos.rx = Math.PI;
  } else {
    const u = (t - 0.88) / 0.12;
    const angle = Math.PI * 0.5 + u * Math.PI;
    outPos.z = -2.32 + Math.cos(angle) * 0.58;
    outPos.y = 0.47 + Math.sin(angle) * 0.41;
    outPos.rx = -angle - Math.PI * 0.5;
  }
}

class MeshBatchCollector {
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
    castShadowMats?: Set<THREE.Material>,
    receiveShadowMats?: Set<THREE.Material>
  ): void {
    for (const [mat, parts] of this.buckets.entries()) {
      const merged = mergeGeometries(parts, false);
      for (const p of parts) p.dispose();
      if (!merged) continue;
      trackGeo(merged);
      const mesh = new THREE.Mesh(merged, mat);
      if (castShadowMats?.has(mat)) mesh.castShadow = true;
      if (receiveShadowMats?.has(mat)) mesh.receiveShadow = true;
      parent.add(mesh);
    }
    this.buckets.clear();
  }
}

export function buildProceduralTankModel(): TankMeshParts {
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

  const { map: desertTex, bumpMap: desertBump } = createDesertCamoPbr();
  if (desertTex) textures.push(desertTex);
  if (desertBump) textures.push(desertBump);
  const leftTrackTex = createTrackTreadTexture();
  if (leftTrackTex) textures.push(leftTrackTex);
  const rightTrackTex = createTrackTreadTexture();
  if (rightTrackTex) textures.push(rightTrackTex);

  const armorMainMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: desertTex ? 0xffffff : 0xa58f6d,
      map: desertTex ?? null,
      bumpMap: desertBump ?? null,
      bumpScale: 0.015,
      roughness: 0.72,
      metalness: 0.22
    })
  );
  const armorAccentMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0xb39e7a,
      bumpMap: desertBump ?? null,
      bumpScale: 0.01,
      roughness: 0.74,
      metalness: 0.2
    })
  );
  const armorDarkMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x6f5e46, roughness: 0.76, metalness: 0.22 })
  );
  const seamLineMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x3b3227, roughness: 0.8, metalness: 0.24 })
  );
  const gunMetalMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x2a2d30, roughness: 0.36, metalness: 0.68 })
  );
  const trackCleatMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x26282a, roughness: 0.52, metalness: 0.45 })
  );

  const leftTrackBeltMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: leftTrackTex ? 0xffffff : 0x1e2022,
      map: leftTrackTex ?? null,
      roughness: 0.82,
      metalness: 0.25
    })
  );
  const rightTrackBeltMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: rightTrackTex ? 0xffffff : 0x1e2022,
      map: rightTrackTex ?? null,
      roughness: 0.82,
      metalness: 0.25
    })
  );

  const sightRedMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0xd32f2f,
      emissive: 0x7f0000,
      emissiveIntensity: 0.75,
      roughness: 0.2,
      metalness: 0.6
    })
  );
  const headlightMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0xfff3b0,
      emissive: 0xffd54f,
      emissiveIntensity: 1.05,
      roughness: 0.2
    })
  );
  const taillightMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0xef5350,
      emissive: 0xc62828,
      emissiveIntensity: 0.9,
      roughness: 0.3
    })
  );

  const shadowCastMats = new Set<THREE.Material>([
    armorMainMat,
    armorAccentMat,
    armorDarkMat
  ]);
  const shadowRecvMats = new Set<THREE.Material>([
    armorMainMat,
    armorAccentMat,
    armorDarkMat
  ]);

  const root = new THREE.Group();
  const suspensionGroup = new THREE.Group();
  root.add(suspensionGroup);
  const hullGroup = new THREE.Group();
  suspensionGroup.add(hullGroup);

  // 1. Batched Abrams Hull Geometry (merged per material -> 7 draw calls instead of 40+)
  const hullBatch = new MeshBatchCollector();
  const tmpGeos: THREE.BufferGeometry[] = [];
  const tempGeo = <T extends THREE.BufferGeometry>(g: T): T => {
    tmpGeos.push(g);
    return g;
  };

  hullBatch.add(tempGeo(new THREE.BoxGeometry(2.42, 0.58, 5.4)), armorDarkMat, 0, 0.62, 0.05);
  hullBatch.add(tempGeo(new THREE.BoxGeometry(3.02, 0.44, 5.35)), armorMainMat, 0, 1.08, 0.08);
  hullBatch.add(tempGeo(new THREE.BoxGeometry(2.96, 0.3, 1.55)), armorAccentMat, 0, 0.92, -2.55, 0.28);
  hullBatch.add(tempGeo(new THREE.BoxGeometry(2.46, 0.36, 0.56)), armorDarkMat, 0, 0.62, -2.85, -0.42);

  const fenderGeo = tempGeo(new THREE.BoxGeometry(0.66, 0.16, 0.56));
  const hlBoxGeo = tempGeo(new THREE.BoxGeometry(0.28, 0.2, 0.24));
  const hlLensGeo = tempGeo(new THREE.BoxGeometry(0.18, 0.12, 0.06));
  for (const sx of [-1.28, 1.28]) {
    hullBatch.add(fenderGeo, armorDarkMat, sx, 0.96, -2.84, 0.38);
    hullBatch.add(hlBoxGeo, armorDarkMat, sx * 0.88, 1.14, -2.62);
    hullBatch.add(hlLensGeo, headlightMat, sx * 0.88, 1.14, -2.74);
  }

  hullBatch.add(tempGeo(new THREE.BoxGeometry(0.46, 0.12, 0.28)), gunMetalMat, 0, 1.31, -2.1);
  hullBatch.add(tempGeo(new THREE.BoxGeometry(2.38, 0.14, 1.55)), armorDarkMat, 0, 1.32, 1.85);

  const grilleGeo = tempGeo(new THREE.BoxGeometry(1.9, 0.08, 0.12));
  for (let i = 0; i < 6; i++) {
    hullBatch.add(grilleGeo, seamLineMat, 0, 1.39, 1.32 + i * 0.22);
  }

  hullBatch.add(tempGeo(new THREE.BoxGeometry(0.95, 0.44, 0.18)), seamLineMat, 0, 0.84, 2.8);
  const tailGeo = tempGeo(new THREE.BoxGeometry(0.24, 0.13, 0.1));
  for (const sx of [-1.14, 1.14]) {
    hullBatch.add(tailGeo, taillightMat, sx, 0.96, 2.8);
  }

  const skirtPanelGeo = tempGeo(new THREE.BoxGeometry(0.16, 0.62, 0.74));
  const skirtSeamGeo = tempGeo(new THREE.BoxGeometry(0.18, 0.6, 0.05));
  for (const sideX of [-1.54, 1.54]) {
    for (let p = 0; p < 7; p++) {
      const pz = -2.35 + p * 0.78;
      hullBatch.add(skirtPanelGeo, p % 2 === 0 ? armorMainMat : armorAccentMat, sideX, 0.86, pz);
      if (p < 6) {
        hullBatch.add(skirtSeamGeo, seamLineMat, sideX, 0.86, pz + 0.39);
      }
    }
  }
  hullBatch.flushInto(hullGroup, trackGeo, shadowCastMats, shadowRecvMats);

  // 2. Track Cores + Instanced Spinning Roadwheels & Hubs (4 draw calls total!)
  const trackCoreGeo = trackGeo(new THREE.BoxGeometry(0.56, 0.78, 5.15));
  const leftCore = new THREE.Mesh(trackCoreGeo, leftTrackBeltMat);
  leftCore.position.set(-1.28, 0.47, 0);
  leftCore.castShadow = true;
  const rightCore = new THREE.Mesh(trackCoreGeo, rightTrackBeltMat);
  rightCore.position.set(1.28, 0.47, 0);
  rightCore.castShadow = true;
  hullGroup.add(leftCore, rightCore);

  const wheelGeo = trackGeo(new THREE.CylinderGeometry(0.32, 0.32, 0.58, 10));
  wheelGeo.rotateZ(Math.PI * 0.5);
  const hubGeo = trackGeo(new THREE.CylinderGeometry(0.14, 0.14, 0.62, 6));
  hubGeo.rotateZ(Math.PI * 0.5);

  interface WheelMeta {
    x: number;
    y: number;
    z: number;
    scale: number;
    side: 0 | 1;
  }
  const wheelMetas: WheelMeta[] = [];
  const roadZ = [-2.25, -1.5, -0.75, 0.0, 0.75, 1.5, 2.25];
  [-1.28, 1.28].forEach((sideX, sideIdx) => {
    const side = sideIdx === 0 ? 0 : 1;
    for (const wz of roadZ) {
      wheelMetas.push({ x: sideX, y: 0.38, z: wz, scale: 1.0, side });
    }
    wheelMetas.push({ x: sideX, y: 0.52, z: -2.76, scale: 0.84375, side });
    wheelMetas.push({ x: sideX, y: 0.54, z: 2.76, scale: 0.84375, side });
  });

  const wheelInst = new THREE.InstancedMesh(wheelGeo, armorDarkMat, wheelMetas.length);
  const hubInst = new THREE.InstancedMesh(hubGeo, seamLineMat, wheelMetas.length);
  wheelInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
  hubInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
  wheelInst.frustumCulled = false;
  hubInst.frustumCulled = false;
  hullGroup.add(wheelInst, hubInst);

  // Instanced moving track cleats (1 draw call!)
  const cleatsPerSide = 32;
  const cleatGeo = trackGeo(new THREE.BoxGeometry(0.6, 0.08, 0.22));
  const cleatsInst = new THREE.InstancedMesh(cleatGeo, trackCleatMat, cleatsPerSide * 2);
  cleatsInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
  cleatsInst.frustumCulled = false;
  hullGroup.add(cleatsInst);

  const cleatScratch = new THREE.Object3D();
  const sampleOut = { y: 0, z: 0, rx: 0 };

  const updateTracks = (leftPhase: number, rightPhase: number): void => {
    if (leftTrackTex) leftTrackTex.offset.y = -(leftPhase * 0.9);
    if (rightTrackTex) rightTrackTex.offset.y = -(rightPhase * 0.9);

    for (let i = 0; i < wheelMetas.length; i++) {
      const wm = wheelMetas[i];
      const phase = wm.side === 0 ? leftPhase : rightPhase;
      cleatScratch.position.set(wm.x, wm.y, wm.z);
      cleatScratch.rotation.set(-phase * 3.2, 0, 0);
      cleatScratch.scale.set(1, wm.scale, wm.scale);
      cleatScratch.updateMatrix();
      wheelInst.setMatrixAt(i, cleatScratch.matrix);
      cleatScratch.scale.set(1, 1, 1);
      cleatScratch.updateMatrix();
      hubInst.setMatrixAt(i, cleatScratch.matrix);
    }
    wheelInst.instanceMatrix.needsUpdate = true;
    hubInst.instanceMatrix.needsUpdate = true;

    let instIdx = 0;
    for (let side = 0; side < 2; side++) {
      const sideX = side === 0 ? -1.28 : 1.28;
      const phase = side === 0 ? leftPhase : rightPhase;
      for (let k = 0; k < cleatsPerSide; k++) {
        sampleTrackLoop(k / cleatsPerSide + phase * 0.11, sampleOut);
        cleatScratch.position.set(sideX, sampleOut.y, sampleOut.z);
        cleatScratch.rotation.set(sampleOut.rx, 0, 0);
        cleatScratch.scale.set(1, 1, 1);
        cleatScratch.updateMatrix();
        cleatsInst.setMatrixAt(instIdx++, cleatScratch.matrix);
      }
    }
    cleatsInst.instanceMatrix.needsUpdate = true;
  };
  updateTracks(0, 0);

  // 3. Independent M1A2 Abrams Turret (batched per material -> 6 draw calls instead of 28!)
  const turretPivot = new THREE.Group();
  turretPivot.position.set(0, 1.32, -0.1);
  suspensionGroup.add(turretPivot);

  const turretBatch = new MeshBatchCollector();
  turretBatch.add(tempGeo(new THREE.CylinderGeometry(1.16, 1.22, 0.14, 14)), seamLineMat, 0, 0.06, 0);
  turretBatch.add(tempGeo(new THREE.BoxGeometry(2.45, 0.68, 2.95)), armorMainMat, 0, 0.48, 0.25);
  turretBatch.add(tempGeo(new THREE.BoxGeometry(2.26, 0.14, 2.7)), armorAccentMat, 0, 0.85, 0.26);

  const cheekGeo = tempGeo(new THREE.BoxGeometry(1.06, 0.62, 1.38));
  turretBatch.add(cheekGeo, armorMainMat, -0.66, 0.45, -1.22, 0, 0.42, 0);
  turretBatch.add(cheekGeo, armorMainMat, 0.66, 0.45, -1.22, 0, -0.42, 0);
  turretBatch.add(tempGeo(new THREE.BoxGeometry(2.34, 0.56, 1.12)), armorDarkMat, 0, 0.5, 2.08);

  const rackRailGeo = tempGeo(new THREE.BoxGeometry(0.14, 0.06, 2.05));
  const rackPostGeo = tempGeo(new THREE.BoxGeometry(0.14, 0.42, 0.06));
  const stowBoxGeo = tempGeo(new THREE.BoxGeometry(0.24, 0.32, 0.42));
  for (const sx of [-1.32, 1.32]) {
    for (const ry of [0.34, 0.52, 0.7]) {
      turretBatch.add(rackRailGeo, armorDarkMat, sx, ry, 1.15);
    }
    for (let p = 0; p < 5; p++) {
      turretBatch.add(rackPostGeo, seamLineMat, sx, 0.52, 0.25 + p * 0.45);
    }
    turretBatch.add(stowBoxGeo, gunMetalMat, sx * 0.96, 0.5, -0.1);
  }

  turretBatch.add(tempGeo(new THREE.BoxGeometry(2.1, 0.34, 0.36)), seamLineMat, 0, 0.54, 2.75);
  const antBaseGeo = tempGeo(new THREE.CylinderGeometry(0.06, 0.08, 0.14, 6));
  const antRodGeo = tempGeo(new THREE.CylinderGeometry(0.018, 0.025, 1.85, 5));
  for (const ax of [-0.95, 0.95]) {
    turretBatch.add(antBaseGeo, gunMetalMat, ax, 0.92, 2.28);
    turretBatch.add(antRodGeo, gunMetalMat, ax, 1.88, 2.28);
  }

  turretBatch.add(tempGeo(new THREE.CylinderGeometry(0.4, 0.44, 0.28, 10)), armorAccentMat, 0.54, 1.02, 0.32);
  turretBatch.add(tempGeo(new THREE.CylinderGeometry(0.32, 0.32, 0.08, 10)), gunMetalMat, 0.54, 1.15, 0.32);

  turretBatch.add(tempGeo(new THREE.BoxGeometry(0.24, 0.24, 0.3)), gunMetalMat, 0.35, 1.18, -0.08);
  turretBatch.add(tempGeo(new THREE.BoxGeometry(0.18, 0.18, 0.72)), gunMetalMat, 0.35, 1.32, -0.22);
  turretBatch.add(tempGeo(new THREE.CylinderGeometry(0.032, 0.038, 1.05, 6)), gunMetalMat, 0.35, 1.33, -0.96, Math.PI * 0.5);

  const mgMuzzleTip = new THREE.Object3D();
  mgMuzzleTip.position.set(0.35, 1.33, -1.52);
  turretPivot.add(mgMuzzleTip);

  turretBatch.add(tempGeo(new THREE.BoxGeometry(0.42, 0.26, 0.44)), armorAccentMat, 0.58, 0.98, -0.82);
  turretBatch.add(tempGeo(new THREE.BoxGeometry(0.3, 0.14, 0.06)), sightRedMat, 0.58, 0.99, -1.04);
  turretBatch.add(tempGeo(new THREE.CylinderGeometry(0.2, 0.22, 0.28, 8)), gunMetalMat, -0.56, 1.02, -0.45);

  const smokePodGeo = tempGeo(new THREE.CylinderGeometry(0.055, 0.055, 0.32, 6));
  for (const sx of [-1.24, 1.24]) {
    for (let k = 0; k < 2; k++) {
      turretBatch.add(
        smokePodGeo,
        gunMetalMat,
        sx,
        0.54,
        -0.68 + k * 0.16,
        Math.PI * 0.32,
        0,
        Math.sign(sx) * -0.35
      );
    }
  }
  turretBatch.flushInto(turretPivot, trackGeo, shadowCastMats, shadowRecvMats);

  // 4. Gun Mantlet, 120mm Barrel & Bore Evacuator (3 draw calls)
  const barrelPivot = new THREE.Group();
  barrelPivot.position.set(0, 0.46, -1.5);
  turretPivot.add(barrelPivot);

  const barrelBatch = new MeshBatchCollector();
  barrelBatch.add(tempGeo(new THREE.BoxGeometry(0.68, 0.46, 0.66)), armorDarkMat, 0, 0, -0.18);
  const barrelTubeGeo = tempGeo(new THREE.CylinderGeometry(0.11, 0.135, 3.85, 10));
  barrelTubeGeo.rotateX(Math.PI * 0.5);
  barrelBatch.add(barrelTubeGeo, armorMainMat, 0, 0, -2.18);
  const evacuatorGeo = tempGeo(new THREE.CylinderGeometry(0.19, 0.19, 0.66, 10));
  evacuatorGeo.rotateX(Math.PI * 0.5);
  barrelBatch.add(evacuatorGeo, armorAccentMat, 0, 0, -1.96);
  barrelBatch.add(tempGeo(new THREE.BoxGeometry(0.3, 0.26, 0.5)), armorDarkMat, 0, 0, -4.18);
  barrelBatch.flushInto(barrelPivot, trackGeo, shadowCastMats);

  for (const g of tmpGeos) g.dispose();

  const muzzleTip = new THREE.Object3D();
  muzzleTip.position.set(0, 0, -4.48);
  barrelPivot.add(muzzleTip);

  return {
    root,
    suspensionGroup,
    hullGroup,
    turretPivot,
    barrelPivot,
    muzzleTip,
    mgMuzzleTip,
    leftWheels: [],
    rightWheels: [],
    updateTracks,
    setDamageFlash: (flashing: boolean) => {
      armorMainMat.emissive.setHex(flashing ? 0x7f1d1d : 0x000000);
      armorAccentMat.emissive.setHex(flashing ? 0x5f1212 : 0x000000);
    },
    setWetSurface: (wetness: number) => {
      const r = THREE.MathUtils.lerp(0.72, 0.34, wetness);
      armorMainMat.roughness = r;
      armorAccentMat.roughness = r + 0.02;
      armorDarkMat.roughness = r + 0.04;
    },
    disposables: { geometries, materials, textures }
  };
}
