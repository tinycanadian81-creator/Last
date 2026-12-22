import * as THREE from 'three';

const MAX_RUTS = 420;
const MAX_BLOOD_RUTS = 180;
const MAX_SPLATTERS = 240;

function sampleGroundSurfaceY(x: number, z: number): number {
  // Olive park lawns (topY = 0.26)
  if (z >= 13 && z <= 35 && ((x >= -31 && x <= -1) || (x >= 5 && x <= 39))) {
    return 0.26;
  }
  if (z >= -17.5 && z <= -10.5 && ((x >= -49 && x <= -27) || (x >= 27 && x <= 49))) {
    return 0.26;
  }
  // Central square plaza (topY = 0.245)
  if (x >= -28 && x <= 28 && z >= -39 && z <= -9) {
    return 0.245;
  }
  // Sidewalk pads (topY = 0.22)
  const inSidewalkX =
    (x >= -54 && x <= 54) ||
    (x >= -116 && x <= -68) ||
    (x >= 68 && x <= 116);
  if (inSidewalkX) {
    if (
      (z >= -70 && z <= -10) ||
      (z >= 10 && z <= 44) ||
      (z >= 58 && z <= 114) ||
      (z >= -116 && z <= -84)
    ) {
      return 0.22;
    }
  }
  // Weathered Miass asphalt roads
  return 0.02;
}

function createTrackRutTexture(): THREE.CanvasTexture | null {
  if (typeof document === 'undefined') return null;
  const canvas = document.createElement('canvas');
  canvas.width = 32;
  canvas.height = 64;
  const ctx = canvas.getContext('2d');
  if (!ctx) return null;

  ctx.clearRect(0, 0, 32, 64);
  const grad = ctx.createLinearGradient(0, 0, 0, 64);
  grad.addColorStop(0, 'rgba(26, 25, 22, 0)');
  grad.addColorStop(0.22, 'rgba(26, 25, 22, 0.65)');
  grad.addColorStop(0.78, 'rgba(26, 25, 22, 0.65)');
  grad.addColorStop(1, 'rgba(26, 25, 22, 0)');
  ctx.fillStyle = grad;
  // Smooth twin rubber tire ribs instead of harsh square blocks
  ctx.fillRect(6, 2, 7, 60);
  ctx.fillRect(19, 2, 7, 60);

  ctx.fillStyle = 'rgba(18, 17, 15, 0.35)';
  for (let y = 6; y < 58; y += 8) {
    ctx.fillRect(7, y, 5, 4);
    ctx.fillRect(20, y + 3, 5, 4);
  }

  const tex = new THREE.CanvasTexture(canvas);
  tex.magFilter = THREE.LinearFilter;
  tex.minFilter = THREE.LinearFilter;
  tex.generateMipmaps = false;
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

function createBloodRutTexture(): THREE.CanvasTexture | null {
  if (typeof document === 'undefined') return null;
  const canvas = document.createElement('canvas');
  canvas.width = 16;
  canvas.height = 32;
  const ctx = canvas.getContext('2d');
  if (!ctx) return null;

  ctx.clearRect(0, 0, 16, 32);
  for (let y = 0; y < 32; y += 2) {
    const shade = y % 4 === 0 ? 'rgba(116, 12, 16, 0.88)' : 'rgba(78, 8, 11, 0.76)';
    ctx.fillStyle = shade;
    ctx.fillRect(1, y, 14, 2);
    if (y % 6 === 0) {
      ctx.fillStyle = 'rgba(155, 20, 24, 0.85)';
      ctx.fillRect(2 + (y % 5), y, 5, 2);
    }
  }

  const tex = new THREE.CanvasTexture(canvas);
  tex.magFilter = THREE.NearestFilter;
  tex.minFilter = THREE.NearestFilter;
  tex.generateMipmaps = false;
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

function createBloodSplatterTexture(): THREE.CanvasTexture | null {
  if (typeof document === 'undefined') return null;
  const canvas = document.createElement('canvas');
  canvas.width = 32;
  canvas.height = 32;
  const ctx = canvas.getContext('2d');
  if (!ctx) return null;

  ctx.clearRect(0, 0, 32, 32);
  const blobs: readonly [number, number, number, string][] = [
    [16, 16, 8, 'rgba(84, 8, 12, 0.9)'],
    [12, 14, 5, 'rgba(128, 16, 20, 0.86)'],
    [20, 19, 4, 'rgba(104, 12, 16, 0.88)'],
    [15, 22, 3.5, 'rgba(72, 7, 10, 0.82)'],
    [23, 12, 3, 'rgba(148, 22, 26, 0.8)'],
    [8, 20, 2.5, 'rgba(98, 10, 14, 0.76)']
  ];
  for (const [cx, cy, r, col] of blobs) {
    ctx.fillStyle = col;
    ctx.beginPath();
    ctx.arc(cx, cy, r, 0, Math.PI * 2);
    ctx.fill();
  }
  // Pixelated outer gore flecks
  ctx.fillStyle = 'rgba(120, 14, 18, 0.82)';
  for (let i = 0; i < 18; i++) {
    const px = 4 + ((i * 19) % 24);
    const py = 4 + ((i * 29) % 24);
    ctx.fillRect(px, py, 2, 2);
  }

  const tex = new THREE.CanvasTexture(canvas);
  tex.magFilter = THREE.NearestFilter;
  tex.minFilter = THREE.NearestFilter;
  tex.generateMipmaps = false;
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

/**
 * Persistent GPU-instanced ground track ruts, smeared bloody tank tread trails,
 * and zombie gore puddles matching the gritty RESTAND visual aesthetic.
 */
export class GroundTrailSystem {
  public readonly group = new THREE.Group();

  private readonly geometries: THREE.BufferGeometry[] = [];
  private readonly materials: THREE.Material[] = [];
  private readonly textures: THREE.Texture[] = [];

  private readonly rutInst: THREE.InstancedMesh;
  private readonly bloodRutInst: THREE.InstancedMesh;
  private readonly splatterInst: THREE.InstancedMesh;

  private rutCursor = 0;
  private bloodRutCursor = 0;
  private splatterCursor = 0;
  private rutCount = 0;
  private bloodRutCount = 0;
  private splatterCount = 0;

  private hasLastTankStamp = false;
  private lastStampX = 0;
  private lastStampZ = 0;
  private bloodyTreadTimer = 0;

  private readonly posScratch = new THREE.Vector3();
  private readonly eulerScratch = new THREE.Euler();
  private readonly quatScratch = new THREE.Quaternion();
  private readonly scaleScratch = new THREE.Vector3();
  private readonly matScratch = new THREE.Matrix4();
  private readonly zeroMatrix = new THREE.Matrix4().makeScale(0, 0, 0);

  constructor() {
    const rutGeo = new THREE.PlaneGeometry(0.68, 1.05);
    rutGeo.rotateX(-Math.PI * 0.5);
    const bloodRutGeo = new THREE.PlaneGeometry(0.82, 1.24);
    bloodRutGeo.rotateX(-Math.PI * 0.5);
    const splatterGeo = new THREE.PlaneGeometry(2.15, 2.15);
    splatterGeo.rotateX(-Math.PI * 0.5);
    this.geometries.push(rutGeo, bloodRutGeo, splatterGeo);

    const rutTex = createTrackRutTexture();
    if (rutTex) this.textures.push(rutTex);
    const bloodRutTex = createBloodRutTexture();
    if (bloodRutTex) this.textures.push(bloodRutTex);
    const splatterTex = createBloodSplatterTexture();
    if (splatterTex) this.textures.push(splatterTex);

    const rutMat = new THREE.MeshLambertMaterial({
      color: rutTex ? 0xffffff : 0x242018,
      map: rutTex ?? null,
      transparent: true,
      alphaTest: 0.02,
      opacity: rutTex ? 0.36 : 0.34,
      depthWrite: false,
      polygonOffset: true,
      polygonOffsetFactor: -1
    });

    const bloodRutMat = new THREE.MeshLambertMaterial({
      color: bloodRutTex ? 0xffffff : 0x6e0d12,
      map: bloodRutTex ?? null,
      transparent: true,
      alphaTest: 0.04,
      opacity: bloodRutTex ? 0.68 : 0.62,
      depthWrite: false,
      polygonOffset: true,
      polygonOffsetFactor: -2
    });

    const splatterMat = new THREE.MeshLambertMaterial({
      color: splatterTex ? 0xffffff : 0x680b10,
      map: splatterTex ?? null,
      transparent: true,
      alphaTest: 0.04,
      opacity: splatterTex ? 0.84 : 0.78,
      depthWrite: false,
      polygonOffset: true,
      polygonOffsetFactor: -3
    });

    this.materials.push(rutMat, bloodRutMat, splatterMat);

    this.rutInst = new THREE.InstancedMesh(rutGeo, rutMat, MAX_RUTS);
    this.rutInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.rutInst.frustumCulled = false;

    this.bloodRutInst = new THREE.InstancedMesh(bloodRutGeo, bloodRutMat, MAX_BLOOD_RUTS);
    this.bloodRutInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.bloodRutInst.frustumCulled = false;

    this.splatterInst = new THREE.InstancedMesh(splatterGeo, splatterMat, MAX_SPLATTERS);
    this.splatterInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.splatterInst.frustumCulled = false;

    this.clearAllMatrices();
    this.group.add(this.rutInst, this.bloodRutInst, this.splatterInst);
  }

  private clearAllMatrices(): void {
    this.rutCount = 0;
    this.bloodRutCount = 0;
    this.splatterCount = 0;
    this.rutInst.count = 0;
    this.bloodRutInst.count = 0;
    this.splatterInst.count = 0;
    this.rutInst.visible = false;
    this.bloodRutInst.visible = false;
    this.splatterInst.visible = false;
    for (let i = 0; i < MAX_RUTS; i++) {
      this.rutInst.setMatrixAt(i, this.zeroMatrix);
    }
    this.rutInst.instanceMatrix.needsUpdate = true;

    for (let i = 0; i < MAX_BLOOD_RUTS; i++) {
      this.bloodRutInst.setMatrixAt(i, this.zeroMatrix);
    }
    this.bloodRutInst.instanceMatrix.needsUpdate = true;

    for (let i = 0; i < MAX_SPLATTERS; i++) {
      this.splatterInst.setMatrixAt(i, this.zeroMatrix);
    }
    this.splatterInst.instanceMatrix.needsUpdate = true;
  }

  public notifyZombieCrushed(x: number, z: number, hullYaw: number): void {
    this.bloodyTreadTimer = 2.8;
    this.stampZombieSplatter(x, z, 1.32, hullYaw);
  }

  public stampZombieSplatter(x: number, z: number, scale = 1.0, yaw = 0): void {
    const idx = this.splatterCursor;
    this.splatterCursor = (this.splatterCursor + 1) % MAX_SPLATTERS;
    if (this.splatterCount < MAX_SPLATTERS) {
      this.splatterCount++;
      this.splatterInst.count = this.splatterCount;
    }
    this.splatterInst.visible = true;

    const surfaceY = sampleGroundSurfaceY(x, z) + 0.032;
    this.posScratch.set(x, surfaceY, z);
    this.eulerScratch.set(0, yaw || (idx * 1.37), 0);
    this.quatScratch.setFromEuler(this.eulerScratch);
    const jitter = 0.88 + (idx % 5) * 0.11;
    this.scaleScratch.set(scale * jitter, 1, scale * (jitter * 1.15));
    this.matScratch.compose(this.posScratch, this.quatScratch, this.scaleScratch);
    this.splatterInst.setMatrixAt(idx, this.matScratch);
    this.splatterInst.instanceMatrix.needsUpdate = true;
  }

  public updateTankMovement(
    dt: number,
    tankX: number,
    tankZ: number,
    hullYaw: number,
    isWheeled = false
  ): void {
    if (this.bloodyTreadTimer > 0) {
      this.bloodyTreadTimer = Math.max(0, this.bloodyTreadTimer - dt);
    }

    if (!this.hasLastTankStamp) {
      this.hasLastTankStamp = true;
      this.lastStampX = tankX;
      this.lastStampZ = tankZ;
      return;
    }

    const dx = tankX - this.lastStampX;
    const dz = tankZ - this.lastStampZ;
    if (dx * dx + dz * dz < (isWheeled ? 0.46 : 0.34)) {
      return;
    }

    this.lastStampX = tankX;
    this.lastStampZ = tankZ;

    // Right vector perpendicular to hull forward (-sin, -cos)
    const rightX = Math.cos(hullYaw);
    const rightZ = -Math.sin(hullYaw);
    const trackHalfWidth = isWheeled ? 1.18 : 1.28;
    const rutScaleX = isWheeled ? 0.62 : 1.05;
    const rutScaleZ = isWheeled ? 0.88 : 1.0;

    this.eulerScratch.set(0, hullYaw, 0);
    this.quatScratch.setFromEuler(this.eulerScratch);

    for (const sideSign of [-1, 1]) {
      const tx = tankX + rightX * (trackHalfWidth * sideSign);
      const tz = tankZ + rightZ * (trackHalfWidth * sideSign);
      const ty = sampleGroundSurfaceY(tx, tz) + 0.022;

      const idx = this.rutCursor;
      this.rutCursor = (this.rutCursor + 1) % MAX_RUTS;
      if (this.rutCount < MAX_RUTS) {
        this.rutCount++;
        this.rutInst.count = this.rutCount;
      }
      this.rutInst.visible = true;
      this.posScratch.set(tx, ty, tz);
      this.scaleScratch.set(rutScaleX, 1, rutScaleZ);
      this.matScratch.compose(this.posScratch, this.quatScratch, this.scaleScratch);
      this.rutInst.setMatrixAt(idx, this.matScratch);

      if (this.bloodyTreadTimer > 0) {
        const bIdx = this.bloodRutCursor;
        this.bloodRutCursor = (this.bloodRutCursor + 1) % MAX_BLOOD_RUTS;
        if (this.bloodRutCount < MAX_BLOOD_RUTS) {
          this.bloodRutCount++;
          this.bloodRutInst.count = this.bloodRutCount;
        }
        this.bloodRutInst.visible = true;
        const bloodScale = Math.min(1.05, 0.55 + this.bloodyTreadTimer * 0.25);
        this.posScratch.set(tx, ty + 0.006, tz);
        this.scaleScratch.set(bloodScale * rutScaleX, 1, bloodScale * rutScaleZ);
        this.matScratch.compose(this.posScratch, this.quatScratch, this.scaleScratch);
        this.bloodRutInst.setMatrixAt(bIdx, this.matScratch);
      }
    }

    this.rutInst.instanceMatrix.needsUpdate = true;
    if (this.bloodyTreadTimer > 0) {
      this.bloodRutInst.instanceMatrix.needsUpdate = true;
    }
  }

  private readonly secondaryTrails = new Map<
    string,
    { hasLast: boolean; lastX: number; lastZ: number; bloodTimer: number }
  >();

  public notifySecondaryBloodyTires(id: string, x: number, z: number, hullYaw: number): void {
    let entry = this.secondaryTrails.get(id);
    if (!entry) {
      entry = { hasLast: true, lastX: x, lastZ: z, bloodTimer: 2.2 };
      this.secondaryTrails.set(id, entry);
    } else {
      entry.bloodTimer = 2.2;
    }
    this.stampZombieSplatter(x, z, 1.12, hullYaw);
  }

  public updateSecondaryVehicleTrail(
    id: string,
    dt: number,
    x: number,
    z: number,
    hullYaw: number,
    trackHalfWidth = 1.04,
    rutScaleX = 0.48
  ): void {
    let entry = this.secondaryTrails.get(id);
    if (!entry) {
      entry = { hasLast: true, lastX: x, lastZ: z, bloodTimer: 0 };
      this.secondaryTrails.set(id, entry);
      return;
    }
    if (entry.bloodTimer > 0) {
      entry.bloodTimer = Math.max(0, entry.bloodTimer - dt);
    }
    const dx = x - entry.lastX;
    const dz = z - entry.lastZ;
    if (dx * dx + dz * dz < 0.56) {
      return;
    }
    entry.lastX = x;
    entry.lastZ = z;

    const rightX = Math.cos(hullYaw);
    const rightZ = -Math.sin(hullYaw);
    this.eulerScratch.set(0, hullYaw, 0);
    this.quatScratch.setFromEuler(this.eulerScratch);

    for (const sideSign of [-1, 1]) {
      const tx = x + rightX * (trackHalfWidth * sideSign);
      const tz = z + rightZ * (trackHalfWidth * sideSign);
      const ty = sampleGroundSurfaceY(tx, tz) + 0.022;

      const idx = this.rutCursor;
      this.rutCursor = (this.rutCursor + 1) % MAX_RUTS;
      if (this.rutCount < MAX_RUTS) {
        this.rutCount++;
        this.rutInst.count = this.rutCount;
      }
      this.rutInst.visible = true;
      this.posScratch.set(tx, ty, tz);
      this.scaleScratch.set(rutScaleX, 1, 0.88);
      this.matScratch.compose(this.posScratch, this.quatScratch, this.scaleScratch);
      this.rutInst.setMatrixAt(idx, this.matScratch);

      if (entry.bloodTimer > 0) {
        const bIdx = this.bloodRutCursor;
        this.bloodRutCursor = (this.bloodRutCursor + 1) % MAX_BLOOD_RUTS;
        if (this.bloodRutCount < MAX_BLOOD_RUTS) {
          this.bloodRutCount++;
          this.bloodRutInst.count = this.bloodRutCount;
        }
        this.bloodRutInst.visible = true;
        const bScale = Math.min(0.9, 0.48 + entry.bloodTimer * 0.2);
        this.posScratch.set(tx, ty + 0.006, tz);
        this.scaleScratch.set(bScale * rutScaleX, 1, bScale * 0.88);
        this.matScratch.compose(this.posScratch, this.quatScratch, this.scaleScratch);
        this.bloodRutInst.setMatrixAt(bIdx, this.matScratch);
      }
    }

    this.rutInst.instanceMatrix.needsUpdate = true;
    if (entry.bloodTimer > 0) {
      this.bloodRutInst.instanceMatrix.needsUpdate = true;
    }
  }

  public reset(): void {
    this.rutCursor = 0;
    this.bloodRutCursor = 0;
    this.splatterCursor = 0;
    this.hasLastTankStamp = false;
    this.bloodyTreadTimer = 0;
    this.secondaryTrails.clear();
    this.clearAllMatrices();
  }

  public dispose(): void {
    for (const g of this.geometries) g.dispose();
    for (const m of this.materials) m.dispose();
    for (const t of this.textures) t.dispose();
  }
}
