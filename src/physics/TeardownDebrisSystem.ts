import * as THREE from 'three';

export type DetachedCarPartKind = 'hood' | 'door' | 'bumper' | 'wheel';

interface VoxelChunk {
  active: boolean;
  settled: boolean;
  x: number;
  y: number;
  z: number;
  vx: number;
  vy: number;
  vz: number;
  rx: number;
  ry: number;
  rz: number;
  avx: number;
  avy: number;
  avz: number;
  sx: number;
  sy: number;
  sz: number;
  halfY: number;
  life: number;
  maxLife: number;
}

interface DetachedPart {
  active: boolean;
  settled: boolean;
  x: number;
  y: number;
  z: number;
  vx: number;
  vy: number;
  vz: number;
  rx: number;
  ry: number;
  rz: number;
  avx: number;
  avy: number;
  avz: number;
  sx: number;
  sy: number;
  sz: number;
  halfY: number;
  life: number;
}

const MAX_VOXEL_CHUNKS = 320;
const MAX_PANEL_PARTS = 56;
const MAX_WHEEL_PARTS = 48;

/**
 * Teardown-inspired GPU-instanced rigid-body debris & detached car parts pool.
 * Renders up to 320 colored voxel chunks + 104 detached car parts in only 3 draw calls
 * with zero per-frame heap allocations.
 */
export class TeardownDebrisSystem {
  public readonly group = new THREE.Group();

  private readonly geometries: THREE.BufferGeometry[] = [];
  private readonly materials: THREE.Material[] = [];

  private readonly chunkInst: THREE.InstancedMesh;
  private readonly panelInst: THREE.InstancedMesh;
  private readonly wheelInst: THREE.InstancedMesh;

  private readonly chunks: VoxelChunk[] = [];
  private readonly panels: DetachedPart[] = [];
  private readonly wheels: DetachedPart[] = [];

  private chunkCursor = 0;
  private panelCursor = 0;
  private wheelCursor = 0;

  // Scratch transform objects (zero GC)
  private readonly posScratch = new THREE.Vector3();
  private readonly eulerScratch = new THREE.Euler();
  private readonly quatScratch = new THREE.Quaternion();
  private readonly scaleScratch = new THREE.Vector3();
  private readonly matScratch = new THREE.Matrix4();
  private readonly colorScratch = new THREE.Color();
  private readonly zeroMatrix = new THREE.Matrix4().makeScale(0, 0, 0);

  constructor() {
    const unitBoxGeo = new THREE.BoxGeometry(1, 1, 1);
    const wheelGeo = new THREE.CylinderGeometry(0.35, 0.35, 0.26, 8);
    wheelGeo.rotateZ(Math.PI * 0.5);
    this.geometries.push(unitBoxGeo, wheelGeo);

    const chunkMat = new THREE.MeshLambertMaterial({ color: 0xffffff });
    const panelMat = new THREE.MeshLambertMaterial({ color: 0xffffff });
    const wheelMat = new THREE.MeshLambertMaterial({ color: 0x191b1e });
    this.materials.push(chunkMat, panelMat, wheelMat);

    this.chunkInst = new THREE.InstancedMesh(unitBoxGeo, chunkMat, MAX_VOXEL_CHUNKS);
    this.chunkInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.chunkInst.frustumCulled = false;
    this.chunkInst.visible = false;

    for (let i = 0; i < MAX_VOXEL_CHUNKS; i++) {
      this.chunkInst.setMatrixAt(i, this.zeroMatrix);
      this.chunkInst.setColorAt(i, this.colorScratch.setHex(0x888888));
      this.chunks.push({
        active: false,
        settled: false,
        x: 0, y: 0, z: 0,
        vx: 0, vy: 0, vz: 0,
        rx: 0, ry: 0, rz: 0,
        avx: 0, avy: 0, avz: 0,
        sx: 0.5, sy: 0.5, sz: 0.5,
        halfY: 0.25,
        life: 0,
        maxLife: 14
      });
    }
    this.chunkInst.instanceMatrix.needsUpdate = true;
    if (this.chunkInst.instanceColor) this.chunkInst.instanceColor.needsUpdate = true;
    this.group.add(this.chunkInst);

    this.panelInst = new THREE.InstancedMesh(unitBoxGeo, panelMat, MAX_PANEL_PARTS);
    this.panelInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.panelInst.frustumCulled = false;
    this.panelInst.visible = false;

    for (let i = 0; i < MAX_PANEL_PARTS; i++) {
      this.panelInst.setMatrixAt(i, this.zeroMatrix);
      this.panelInst.setColorAt(i, this.colorScratch.setHex(0x666666));
      this.panels.push({
        active: false,
        settled: false,
        x: 0, y: 0, z: 0,
        vx: 0, vy: 0, vz: 0,
        rx: 0, ry: 0, rz: 0,
        avx: 0, avy: 0, avz: 0,
        sx: 1, sy: 0.12, sz: 1,
        halfY: 0.1,
        life: 0
      });
    }
    this.panelInst.instanceMatrix.needsUpdate = true;
    if (this.panelInst.instanceColor) this.panelInst.instanceColor.needsUpdate = true;
    this.group.add(this.panelInst);

    this.wheelInst = new THREE.InstancedMesh(wheelGeo, wheelMat, MAX_WHEEL_PARTS);
    this.wheelInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.wheelInst.frustumCulled = false;
    this.wheelInst.visible = false;

    for (let i = 0; i < MAX_WHEEL_PARTS; i++) {
      this.wheelInst.setMatrixAt(i, this.zeroMatrix);
      this.wheels.push({
        active: false,
        settled: false,
        x: 0, y: 0, z: 0,
        vx: 0, vy: 0, vz: 0,
        rx: 0, ry: 0, rz: 0,
        avx: 0, avy: 0, avz: 0,
        sx: 1, sy: 1, sz: 1,
        halfY: 0.35,
        life: 0
      });
    }
    this.wheelInst.instanceMatrix.needsUpdate = true;
    this.group.add(this.wheelInst);
  }

  public spawnVoxelChunk(
    x: number,
    y: number,
    z: number,
    vx: number,
    vy: number,
    vz: number,
    sx: number,
    sy: number,
    sz: number,
    colorHex: number,
    maxLife = 15.0
  ): void {
    const idx = this.chunkCursor;
    this.chunkCursor = (this.chunkCursor + 1) % MAX_VOXEL_CHUNKS;

    const c = this.chunks[idx];
    c.active = true;
    c.settled = false;
    c.x = x;
    c.y = Math.max(0.25, y);
    c.z = z;
    c.vx = vx;
    c.vy = vy;
    c.vz = vz;
    c.rx = Math.random() * Math.PI;
    c.ry = Math.random() * Math.PI;
    c.rz = Math.random() * Math.PI;
    c.avx = (Math.random() - 0.5) * 9.5;
    c.avy = (Math.random() - 0.5) * 9.5;
    c.avz = (Math.random() - 0.5) * 9.5;
    c.sx = sx;
    c.sy = sy;
    c.sz = sz;
    c.halfY = Math.max(0.12, Math.min(sx, sy, sz) * 0.45);
    c.maxLife = maxLife;
    c.life = maxLife;

    this.colorScratch.setHex(colorHex);
    this.chunkInst.setColorAt(idx, this.colorScratch);
    if (this.chunkInst.instanceColor) this.chunkInst.instanceColor.needsUpdate = true;

    this.chunkInst.visible = true;
    this.writeTransform(this.chunkInst, idx, c);
  }

  public spawnCarPart(
    kind: DetachedCarPartKind,
    x: number,
    y: number,
    z: number,
    vx: number,
    vy: number,
    vz: number,
    yaw: number,
    colorHex: number
  ): void {
    if (kind === 'wheel') {
      const idx = this.wheelCursor;
      this.wheelCursor = (this.wheelCursor + 1) % MAX_WHEEL_PARTS;
      const w = this.wheels[idx];
      w.active = true;
      w.settled = false;
      w.x = x;
      w.y = Math.max(0.35, y);
      w.z = z;
      w.vx = vx;
      w.vy = vy;
      w.vz = vz;
      w.rx = 0;
      w.ry = yaw;
      w.rz = Math.random() * 0.4;
      w.avx = (Math.random() - 0.5) * 14;
      w.avy = (Math.random() - 0.5) * 7;
      w.avz = (Math.random() - 0.5) * 9;
      w.sx = 1;
      w.sy = 1;
      w.sz = 1;
      w.halfY = 0.34;
      w.life = 22.0;
      this.wheelInst.visible = true;
      this.writeTransform(this.wheelInst, idx, w);
      return;
    }

    const idx = this.panelCursor;
    this.panelCursor = (this.panelCursor + 1) % MAX_PANEL_PARTS;
    const p = this.panels[idx];
    p.active = true;
    p.settled = false;
    p.x = x;
    p.y = Math.max(0.25, y);
    p.z = z;
    p.vx = vx;
    p.vy = vy;
    p.vz = vz;
    p.rx = (Math.random() - 0.5) * 0.6;
    p.ry = yaw;
    p.rz = (Math.random() - 0.5) * 0.6;
    p.avx = (Math.random() - 0.5) * 10;
    p.avy = (Math.random() - 0.5) * 10;
    p.avz = (Math.random() - 0.5) * 10;

    if (kind === 'hood') {
      p.sx = 1.65; p.sy = 0.12; p.sz = 1.25;
    } else if (kind === 'bumper') {
      p.sx = 1.95; p.sy = 0.24; p.sz = 0.28;
    } else {
      // car door
      p.sx = 0.12; p.sy = 0.62; p.sz = 1.05;
    }
    p.halfY = 0.14;
    p.life = 22.0;

    this.colorScratch.setHex(colorHex);
    this.panelInst.setColorAt(idx, this.colorScratch);
    if (this.panelInst.instanceColor) this.panelInst.instanceColor.needsUpdate = true;

    this.panelInst.visible = true;
    this.writeTransform(this.panelInst, idx, p);
  }

  public spawnTreeSplinters(
    x: number,
    z: number,
    dirX: number,
    dirZ: number,
    count = 8
  ): void {
    for (let i = 0; i < count; i++) {
      const isTwig = i >= Math.floor(count * 0.45);
      const color = isTwig ? (i % 2 === 0 ? 0x1a1612 : 0x2a231c) : 0x382e24;
      const sx = isTwig ? 0.14 + Math.random() * 0.1 : 0.24;
      const sy = isTwig ? 0.48 + Math.random() * 0.35 : 0.65;
      const sz = isTwig ? 0.14 + Math.random() * 0.1 : 0.24;
      this.spawnVoxelChunk(
        x + (Math.random() - 0.5) * 1.4,
        1.2 + Math.random() * 2.4,
        z + (Math.random() - 0.5) * 1.4,
        dirX * (4 + Math.random() * 6) + (Math.random() - 0.5) * 5,
        3.5 + Math.random() * 5.5,
        dirZ * (4 + Math.random() * 6) + (Math.random() - 0.5) * 5,
        sx,
        sy,
        sz,
        color,
        13.0
      );
    }
  }

  public spawnZombieCrushSplatter(
    x: number,
    z: number,
    tankVx: number,
    tankVz: number,
    isBrute = false
  ): void {
    const count = isBrute ? 10 : 6;
    for (let i = 0; i < count; i++) {
      const color = i % 3 === 0 ? 0x5c1010 : i % 3 === 1 ? 0x7c1c1c : 0x3f4739;
      const sz = isBrute ? 0.38 : 0.26;
      this.spawnVoxelChunk(
        x + (Math.random() - 0.5) * 0.8,
        0.4 + Math.random() * 0.6,
        z + (Math.random() - 0.5) * 0.8,
        tankVx * 0.55 + (Math.random() - 0.5) * 6.5,
        2.4 + Math.random() * 4.2,
        tankVz * 0.55 + (Math.random() - 0.5) * 6.5,
        sz,
        sz * 0.75,
        sz,
        color,
        10.0
      );
    }
  }

  public update(
    dt: number,
    tankPos: THREE.Vector3,
    tankRadius: number,
    tankVx: number,
    tankVz: number
  ): void {
    const tankSpeedSq = tankVx * tankVx + tankVz * tankVz;
    const tankMoving = tankSpeedSq > 0.6;
    const pushRad = tankRadius + 0.45;
    const pushRadSq = pushRad * pushRad;

    this.stepPool(dt, this.chunks, this.chunkInst, tankPos, pushRadSq, tankMoving, tankVx, tankVz);
    this.stepPool(dt, this.panels, this.panelInst, tankPos, pushRadSq, tankMoving, tankVx, tankVz);
    this.stepPool(dt, this.wheels, this.wheelInst, tankPos, pushRadSq, tankMoving, tankVx, tankVz);
  }

  private stepPool(
    dt: number,
    pool: VoxelChunk[] | DetachedPart[],
    inst: THREE.InstancedMesh,
    tankPos: THREE.Vector3,
    pushRadSq: number,
    tankMoving: boolean,
    tankVx: number,
    tankVz: number
  ): void {
    let dirty = false;
    let aliveCount = 0;
    const gravity = 21.5;

    for (let i = 0; i < pool.length; i++) {
      const p = pool[i];
      if (!p.active) continue;

      p.life -= dt;
      if (p.life <= 0) {
        p.active = false;
        inst.setMatrixAt(i, this.zeroMatrix);
        dirty = true;
        continue;
      }
      aliveCount++;

      // Moving tank kicks settled or falling debris/car parts aside
      if (tankMoving) {
        const dx = p.x - tankPos.x;
        const dz = p.z - tankPos.z;
        const dSq = dx * dx + dz * dz;
        if (dSq < pushRadSq && p.y < 2.2) {
          const d = Math.max(0.15, Math.sqrt(dSq));
          p.settled = false;
          p.vx = tankVx * 0.8 + (dx / d) * 4.5;
          p.vz = tankVz * 0.8 + (dz / d) * 4.5;
          p.vy = Math.max(p.vy, 2.8 + Math.random() * 2.2);
          p.avx = (Math.random() - 0.5) * 9;
          p.avz = (Math.random() - 0.5) * 9;
        }
      }

      if (p.settled) {
        // Fade out gently in final 1.5s of lifetime
        if (p.life < 1.5) {
          const fadeScale = Math.max(0.02, p.life / 1.5);
          this.posScratch.set(p.x, p.y * fadeScale, p.z);
          this.eulerScratch.set(p.rx, p.ry, p.rz);
          this.quatScratch.setFromEuler(this.eulerScratch);
          this.scaleScratch.set(p.sx * fadeScale, p.sy * fadeScale, p.sz * fadeScale);
          this.matScratch.compose(this.posScratch, this.quatScratch, this.scaleScratch);
          inst.setMatrixAt(i, this.matScratch);
          dirty = true;
        }
        continue;
      }

      dirty = true;
      p.vy -= gravity * dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.z += p.vz * dt;

      p.rx += p.avx * dt;
      p.ry += p.avy * dt;
      p.rz += p.avz * dt;

      const floorY = p.halfY + 0.04;
      if (p.y <= floorY) {
        p.y = floorY;
        if (Math.abs(p.vy) > 2.4) {
          p.vy = Math.abs(p.vy) * 0.28;
          p.vx *= 0.62;
          p.vz *= 0.62;
          p.avx *= 0.55;
          p.avy *= 0.55;
          p.avz *= 0.55;
        } else {
          p.vy = 0;
          p.vx *= 0.72;
          p.vz *= 0.72;
          p.avx *= 0.5;
          p.avy *= 0.5;
          p.avz *= 0.5;
          if (p.vx * p.vx + p.vz * p.vz < 0.09) {
            p.vx = 0;
            p.vz = 0;
            p.avx = 0;
            p.avy = 0;
            p.avz = 0;
            p.settled = true;
          }
        }
      }

      this.writeTransform(inst, i, p);
    }

    if (dirty) {
      inst.instanceMatrix.needsUpdate = true;
      inst.visible = aliveCount > 0;
    }
  }

  private writeTransform(
    inst: THREE.InstancedMesh,
    index: number,
    p: { x: number; y: number; z: number; rx: number; ry: number; rz: number; sx: number; sy: number; sz: number }
  ): void {
    this.posScratch.set(p.x, p.y, p.z);
    this.eulerScratch.set(p.rx, p.ry, p.rz);
    this.quatScratch.setFromEuler(this.eulerScratch);
    this.scaleScratch.set(p.sx, p.sy, p.sz);
    this.matScratch.compose(this.posScratch, this.quatScratch, this.scaleScratch);
    inst.setMatrixAt(index, this.matScratch);
  }

  public reset(): void {
    for (let i = 0; i < MAX_VOXEL_CHUNKS; i++) {
      this.chunks[i].active = false;
      this.chunkInst.setMatrixAt(i, this.zeroMatrix);
    }
    this.chunkInst.visible = false;
    this.chunkInst.instanceMatrix.needsUpdate = true;

    for (let i = 0; i < MAX_PANEL_PARTS; i++) {
      this.panels[i].active = false;
      this.panelInst.setMatrixAt(i, this.zeroMatrix);
    }
    this.panelInst.visible = false;
    this.panelInst.instanceMatrix.needsUpdate = true;

    for (let i = 0; i < MAX_WHEEL_PARTS; i++) {
      this.wheels[i].active = false;
      this.wheelInst.setMatrixAt(i, this.zeroMatrix);
    }
    this.wheelInst.visible = false;
    this.wheelInst.instanceMatrix.needsUpdate = true;
  }

  public dispose(): void {
    for (const g of this.geometries) g.dispose();
    for (const m of this.materials) m.dispose();
  }
}
