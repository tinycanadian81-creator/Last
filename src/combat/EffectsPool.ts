import * as THREE from 'three';

interface SmokeParticle {
  active: boolean;
  life: number;
  maxLife: number;
  pos: THREE.Vector3;
  vel: THREE.Vector3;
  startScale: number;
  endScale: number;
  rot: THREE.Euler;
}

interface DustDebrisParticle {
  active: boolean;
  life: number;
  maxLife: number;
  pos: THREE.Vector3;
  vel: THREE.Vector3;
  rot: THREE.Euler;
  rotSpeed: THREE.Vector3;
  baseScale: number;
}

interface EmberParticle {
  active: boolean;
  life: number;
  maxLife: number;
  pos: THREE.Vector3;
  vel: THREE.Vector3;
  baseScale: number;
}

interface ExplosionEffect {
  coreMesh: THREE.Mesh;
  coreMat: THREE.MeshBasicMaterial;
  ringMesh: THREE.Mesh;
  ringMat: THREE.MeshBasicMaterial;
  active: boolean;
  life: number;
  maxLife: number;
  maxRadius: number;
}

const MAX_SMOKE = 180;
const MAX_DEBRIS = 40;
const MAX_EMBERS = 72;
const MAX_EXPLOSIONS = 4;
const MAX_AMBIENT_FIRES = 120;

interface AmbientFireTongue {
  active: boolean;
  x: number;
  y: number;
  z: number;
  scale: number;
  phase: number;
}

export class EffectsPool {
  public readonly group = new THREE.Group();

  private readonly geometries: THREE.BufferGeometry[] = [];
  private readonly materials: THREE.Material[] = [];

  private effectsScale = 1.0;

  // Upgraded Muzzle Blast (Reference 4 & 5: core fireball + forward flame lance + radial spikes)
  private readonly muzzleGroup = new THREE.Group();
  private readonly muzzleWhiteCore: THREE.Mesh;
  private readonly muzzleWhiteCoreMat: THREE.MeshBasicMaterial;
  private readonly muzzleFlameLance: THREE.Mesh;
  private readonly muzzleFlameLanceMat: THREE.MeshBasicMaterial;
  private readonly muzzleOuterBurst: THREE.Mesh;
  private readonly muzzleOuterBurstMat: THREE.MeshBasicMaterial;
  private readonly muzzleSpikes: THREE.Mesh[] = [];
  private readonly muzzleSpikeMat: THREE.MeshBasicMaterial;
  private muzzleLife = 0;
  private readonly muzzleDuration = 0.175;

  // Additive ground flash disc (replaces expensive dynamic PointLight)
  private readonly flashDiscMesh: THREE.Mesh;
  private readonly flashDiscMat: THREE.MeshBasicMaterial;
  private flashDiscLife = 0;
  private flashDiscMaxLife = 0.16;
  private flashDiscMaxScale = 6.2;

  // Instanced pools (smoke, debris, embers, and burning-city fire tongues)
  private readonly smokeInst: THREE.InstancedMesh;
  private readonly debrisInst: THREE.InstancedMesh;
  private readonly emberInst: THREE.InstancedMesh;
  private readonly fireInst: THREE.InstancedMesh;
  private readonly smokePool: SmokeParticle[] = [];
  private readonly debrisPool: DustDebrisParticle[] = [];
  private readonly emberPool: EmberParticle[] = [];
  private readonly explosionPool: ExplosionEffect[] = [];
  private readonly ambientFirePool: AmbientFireTongue[] = [];
  private ambientFireElapsed = 0;

  private smokeCursor = 0;
  private debrisCursor = 0;
  private emberCursor = 0;
  private explosionCursor = 0;

  // Reusable palette colors
  private readonly smokeMuzzleDark = new THREE.Color(0x3a332e);
  private readonly smokeMuzzleWarm = new THREE.Color(0x5b4a3e);
  private readonly smokeImpactAsh = new THREE.Color(0x8e9396);
  private readonly smokeTrackDust = new THREE.Color(0xb2b5aa);
  private readonly smokeGunpowderLight = new THREE.Color(0xc5c9cc);
  private readonly smokeDieselExhaust = new THREE.Color(0x464a4e);
  private readonly emberBright = new THREE.Color(0xfff176);
  private readonly emberOrange = new THREE.Color(0xff7010);
  private readonly fireCoreGold = new THREE.Color(0xffd54f);
  private readonly fireBodyOrange = new THREE.Color(0xff5722);

  // Scratch objects to ensure zero per-frame allocations
  private readonly matrixScratch = new THREE.Matrix4();
  private readonly quatScratch = new THREE.Quaternion();
  private readonly eulerScratch = new THREE.Euler();
  private readonly scaleScratch = new THREE.Vector3();
  private readonly dirScratch = new THREE.Vector3();
  private readonly upVec = new THREE.Vector3(0, 0, -1);
  private readonly zeroMatrix = new THREE.Matrix4().makeScale(0, 0, 0);

  constructor() {
    // 1. Multi-layer Muzzle Flame Lance & Core Fireball
    const coreGeo = new THREE.SphereGeometry(0.62, 10, 8);
    const outerBurstGeo = new THREE.DodecahedronGeometry(0.95, 1);
    const lanceGeo = new THREE.ConeGeometry(0.66, 3.85, 9);
    lanceGeo.rotateX(-Math.PI * 0.5);
    const spikeGeo = new THREE.ConeGeometry(0.24, 1.85, 6);
    spikeGeo.rotateX(-Math.PI * 0.5);
    this.geometries.push(coreGeo, outerBurstGeo, lanceGeo, spikeGeo);

    this.muzzleWhiteCoreMat = new THREE.MeshBasicMaterial({
      color: 0xfffff2,
      transparent: true,
      opacity: 0.98,
      blending: THREE.AdditiveBlending,
      depthWrite: false
    });
    this.muzzleFlameLanceMat = new THREE.MeshBasicMaterial({
      color: 0xffa018,
      transparent: true,
      opacity: 0.9,
      blending: THREE.AdditiveBlending,
      depthWrite: false
    });
    this.muzzleOuterBurstMat = new THREE.MeshBasicMaterial({
      color: 0xff6200,
      transparent: true,
      opacity: 0.78,
      blending: THREE.AdditiveBlending,
      depthWrite: false
    });
    this.muzzleSpikeMat = new THREE.MeshBasicMaterial({
      color: 0xffb32c,
      transparent: true,
      opacity: 0.85,
      blending: THREE.AdditiveBlending,
      depthWrite: false
    });
    this.materials.push(
      this.muzzleWhiteCoreMat,
      this.muzzleFlameLanceMat,
      this.muzzleOuterBurstMat,
      this.muzzleSpikeMat
    );

    this.muzzleWhiteCore = new THREE.Mesh(coreGeo, this.muzzleWhiteCoreMat);
    this.muzzleWhiteCore.position.set(0, 0, -0.35);

    this.muzzleOuterBurst = new THREE.Mesh(outerBurstGeo, this.muzzleOuterBurstMat);
    this.muzzleOuterBurst.position.set(0, 0, -0.42);

    this.muzzleFlameLance = new THREE.Mesh(lanceGeo, this.muzzleFlameLanceMat);
    this.muzzleFlameLance.position.set(0, 0, -1.92);

    this.muzzleGroup.add(this.muzzleOuterBurst, this.muzzleFlameLance, this.muzzleWhiteCore);

    // 5 radial flame tongues flaring out around the muzzle brake
    const spikeAngles = [
      { rx: 0.75, ry: 0.48 },
      { rx: -0.75, ry: -0.45 },
      { rx: 0.25, ry: 1.05 },
      { rx: -0.25, ry: -1.05 },
      { rx: 0.88, ry: -0.22 }
    ];
    for (const sa of spikeAngles) {
      const spike = new THREE.Mesh(spikeGeo, this.muzzleSpikeMat);
      spike.rotation.set(sa.rx, sa.ry, 0);
      spike.position.set(Math.sin(sa.ry) * -0.55, Math.sin(sa.rx) * 0.45, -0.6);
      this.muzzleGroup.add(spike);
      this.muzzleSpikes.push(spike);
    }

    this.muzzleGroup.visible = false;
    this.group.add(this.muzzleGroup);

    // 2. Additive ground light-splash disc
    const flashDiscGeo = new THREE.CircleGeometry(1.0, 16);
    flashDiscGeo.rotateX(-Math.PI * 0.5);
    this.geometries.push(flashDiscGeo);
    this.flashDiscMat = new THREE.MeshBasicMaterial({
      color: 0xff9e2c,
      transparent: true,
      opacity: 0,
      blending: THREE.AdditiveBlending,
      depthWrite: false
    });
    this.materials.push(this.flashDiscMat);
    this.flashDiscMesh = new THREE.Mesh(flashDiscGeo, this.flashDiscMat);
    this.flashDiscMesh.visible = false;
    this.group.add(this.flashDiscMesh);

    // 3. Instanced billowing smoke pool (low-poly 20-tri puffs, hidden when empty)
    const smokeGeo = new THREE.DodecahedronGeometry(0.48, 0);
    const smokeMat = new THREE.MeshLambertMaterial({
      color: 0xffffff,
      transparent: true,
      opacity: 0.64,
      depthWrite: false
    });
    this.geometries.push(smokeGeo);
    this.materials.push(smokeMat);

    this.smokeInst = new THREE.InstancedMesh(smokeGeo, smokeMat, MAX_SMOKE);
    this.smokeInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.smokeInst.frustumCulled = false;
    this.smokeInst.visible = false;
    for (let i = 0; i < MAX_SMOKE; i++) {
      this.smokeInst.setMatrixAt(i, this.zeroMatrix);
      this.smokeInst.setColorAt(i, this.smokeMuzzleDark);
      this.smokePool.push({
        active: false,
        life: 0,
        maxLife: 0.75,
        pos: new THREE.Vector3(),
        vel: new THREE.Vector3(),
        startScale: 0.7,
        endScale: 2.3,
        rot: new THREE.Euler(i * 0.5, i * 0.9, 0)
      });
    }
    this.smokeInst.instanceMatrix.needsUpdate = true;
    if (this.smokeInst.instanceColor) this.smokeInst.instanceColor.needsUpdate = true;
    this.group.add(this.smokeInst);

    // 4. Instanced glowing sparks & embers pool (1 draw call, AdditiveBlending!)
    const emberGeo = new THREE.BoxGeometry(0.065, 0.065, 0.36);
    const emberMat = new THREE.MeshBasicMaterial({
      color: 0xffffff,
      transparent: true,
      opacity: 0.95,
      blending: THREE.AdditiveBlending,
      depthWrite: false
    });
    this.geometries.push(emberGeo);
    this.materials.push(emberMat);

    this.emberInst = new THREE.InstancedMesh(emberGeo, emberMat, MAX_EMBERS);
    this.emberInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.emberInst.frustumCulled = false;
    this.emberInst.visible = false;
    for (let i = 0; i < MAX_EMBERS; i++) {
      this.emberInst.setMatrixAt(i, this.zeroMatrix);
      this.emberInst.setColorAt(i, i % 2 === 0 ? this.emberBright : this.emberOrange);
      this.emberPool.push({
        active: false,
        life: 0,
        maxLife: 0.45,
        pos: new THREE.Vector3(),
        vel: new THREE.Vector3(),
        baseScale: 1
      });
    }
    this.emberInst.instanceMatrix.needsUpdate = true;
    if (this.emberInst.instanceColor) this.emberInst.instanceColor.needsUpdate = true;
    this.group.add(this.emberInst);

    // 5. Instanced dust & debris pool (1 draw call)
    const debrisGeo = new THREE.DodecahedronGeometry(0.22, 0);
    const debrisMat = new THREE.MeshLambertMaterial({ color: 0xffffff });
    this.geometries.push(debrisGeo);
    this.materials.push(debrisMat);

    this.debrisInst = new THREE.InstancedMesh(debrisGeo, debrisMat, MAX_DEBRIS);
    this.debrisInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.debrisInst.frustumCulled = false;
    this.debrisInst.visible = false;
    const colorA = new THREE.Color(0x8d6e63);
    const colorB = new THREE.Color(0x6b7075);
    for (let i = 0; i < MAX_DEBRIS; i++) {
      this.debrisInst.setMatrixAt(i, this.zeroMatrix);
      this.debrisInst.setColorAt(i, i % 3 === 0 ? colorA : colorB);
      this.debrisPool.push({
        active: false,
        life: 0,
        maxLife: 0.7,
        pos: new THREE.Vector3(),
        vel: new THREE.Vector3(),
        rot: new THREE.Euler(),
        rotSpeed: new THREE.Vector3(),
        baseScale: 1
      });
    }
    this.debrisInst.instanceMatrix.needsUpdate = true;
    if (this.debrisInst.instanceColor) this.debrisInst.instanceColor.needsUpdate = true;
    this.group.add(this.debrisInst);

    // 6. Explosion pool (4 concurrent explosions using lightweight MeshBasicMaterial)
    const expCoreGeo = new THREE.SphereGeometry(1, 10, 8);
    const expRingGeo = new THREE.RingGeometry(0.7, 1.0, 20);
    expRingGeo.rotateX(-Math.PI * 0.5);
    this.geometries.push(expCoreGeo, expRingGeo);

    for (let i = 0; i < MAX_EXPLOSIONS; i++) {
      const coreMat = new THREE.MeshBasicMaterial({
        color: 0xff9800,
        transparent: true,
        opacity: 0,
        depthWrite: false
      });
      const ringMat = new THREE.MeshBasicMaterial({
        color: 0xffe082,
        transparent: true,
        opacity: 0,
        depthWrite: false
      });
      this.materials.push(coreMat, ringMat);

      const coreMesh = new THREE.Mesh(expCoreGeo, coreMat);
      const ringMesh = new THREE.Mesh(expRingGeo, ringMat);
      coreMesh.visible = false;
      ringMesh.visible = false;
      this.group.add(coreMesh, ringMesh);

      this.explosionPool.push({
        coreMesh,
        coreMat,
        ringMesh,
        ringMat,
        active: false,
        life: 0,
        maxLife: 0.42,
        maxRadius: 4.5
      });
    }

    // 7. Ambient burning-city flame tongues (1 InstancedMesh draw call)
    const fireGeo = new THREE.ConeGeometry(0.65, 2.2, 5);
    fireGeo.translate(0, 1.0, 0);
    const fireMat = new THREE.MeshBasicMaterial({
      color: 0xffffff,
      transparent: true,
      opacity: 0.9,
      blending: THREE.AdditiveBlending,
      depthWrite: false
    });
    this.geometries.push(fireGeo);
    this.materials.push(fireMat);

    this.fireInst = new THREE.InstancedMesh(fireGeo, fireMat, MAX_AMBIENT_FIRES);
    this.fireInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.fireInst.frustumCulled = false;
    this.fireInst.visible = false;
    for (let i = 0; i < MAX_AMBIENT_FIRES; i++) {
      this.fireInst.setMatrixAt(i, this.zeroMatrix);
      this.fireInst.setColorAt(i, i % 3 === 0 ? this.fireCoreGold : this.fireBodyOrange);
      this.ambientFirePool.push({
        active: false,
        x: 0,
        y: 0,
        z: 0,
        scale: 1,
        phase: i * 1.13
      });
    }
    this.fireInst.instanceMatrix.needsUpdate = true;
    if (this.fireInst.instanceColor) this.fireInst.instanceColor.needsUpdate = true;
    this.group.add(this.fireInst);
  }

  public setEffectsScale(scale: number): void {
    this.effectsScale = Math.max(0.35, Math.min(1.0, scale));
  }

  public spawnMuzzleBlast(worldPos: THREE.Vector3, yawRad: number): void {
    this.muzzleGroup.position.copy(worldPos);
    this.muzzleGroup.rotation.set(0, yawRad, 0);
    this.muzzleGroup.scale.setScalar(1.05);
    this.muzzleGroup.visible = true;
    this.muzzleLife = this.muzzleDuration;

    this.muzzleWhiteCoreMat.opacity = 0.98;
    this.muzzleFlameLanceMat.opacity = 0.92;
    this.muzzleOuterBurstMat.opacity = 0.8;
    this.muzzleSpikeMat.opacity = 0.86;

    if (this.effectsScale > 0.5) {
      this.triggerFlashDisc(worldPos, 6.4, 0.16);
    }

    const fwdX = -Math.sin(yawRad);
    const fwdZ = -Math.cos(yawRad);
    const rightX = Math.cos(yawRad);
    const rightZ = -Math.sin(yawRad);

    // Dense billowing charcoal-brown smoke ring/cloud around & behind muzzle (Reference 4 & 5)
    const smokeCount = Math.max(5, Math.round(13 * this.effectsScale));
    for (let i = 0; i < smokeCount; i++) {
      const idx = this.smokeCursor;
      const p = this.smokePool[idx];
      this.smokeCursor = (this.smokeCursor + 1) % MAX_SMOKE;

      const ringAngle = (i / smokeCount) * Math.PI * 2 + (Math.random() - 0.5) * 0.35;
      const radialSpread = 0.45 + (i % 3) * 0.42;
      const sideOffset = Math.cos(ringAngle) * radialSpread;
      const vertOffset = Math.sin(ringAngle) * radialSpread * 0.72;
      const fwdOffset = (i % 4) * 0.48 - 0.25;

      p.active = true;
      p.maxLife = 0.65 + (i % 4) * 0.15;
      p.life = p.maxLife;
      p.startScale = 0.85 + (i % 2) * 0.25;
      p.endScale = 2.4 + (i % 3) * 0.55;
      p.pos.set(
        worldPos.x + fwdX * fwdOffset + rightX * sideOffset,
        Math.max(0.4, worldPos.y + vertOffset),
        worldPos.z + fwdZ * fwdOffset + rightZ * sideOffset
      );
      p.vel.set(
        fwdX * (2.2 + (i % 3) * 1.4) + rightX * Math.cos(ringAngle) * 3.4,
        0.95 + Math.sin(ringAngle) * 1.6 + Math.random() * 0.8,
        fwdZ * (2.2 + (i % 3) * 1.4) + rightZ * Math.cos(ringAngle) * 3.4
      );
      p.rot.set(Math.random() * 3, Math.random() * 3, Math.random() * 3);

      // Inner puffs catch warm muzzle glow, outer puffs dark soot-brown
      this.smokeInst.setColorAt(
        idx,
        i % 3 === 0 ? this.smokeMuzzleWarm : this.smokeMuzzleDark
      );
    }
    this.smokeInst.visible = true;
    if (this.smokeInst.instanceColor) this.smokeInst.instanceColor.needsUpdate = true;

    // Spraying bright orange-gold sparks/embers forward & radially (Reference 5)
    const emberCount = Math.max(7, Math.round(20 * this.effectsScale));
    for (let i = 0; i < emberCount; i++) {
      const idx = this.emberCursor;
      const e = this.emberPool[idx];
      this.emberCursor = (this.emberCursor + 1) % MAX_EMBERS;

      const spreadYaw = (Math.random() - 0.5) * 1.5;
      const shotYaw = yawRad + spreadYaw;
      const spd = i < emberCount * 0.55 ? 14 + Math.random() * 14 : 6 + Math.random() * 7;
      e.active = true;
      e.maxLife = 0.24 + Math.random() * 0.28;
      e.life = e.maxLife;
      e.baseScale = 0.75 + Math.random() * 0.75;
      e.pos.set(
        worldPos.x + fwdX * (0.2 + Math.random() * 0.8) + (Math.random() - 0.5) * 0.45,
        worldPos.y + (Math.random() - 0.45) * 0.5,
        worldPos.z + fwdZ * (0.2 + Math.random() * 0.8) + (Math.random() - 0.5) * 0.45
      );
      e.vel.set(
        -Math.sin(shotYaw) * spd,
        (Math.random() - 0.35) * 6.5,
        -Math.cos(shotYaw) * spd
      );
      this.emberInst.setColorAt(idx, i % 3 === 0 ? this.emberBright : this.emberOrange);
    }
    this.emberInst.visible = true;
    if (this.emberInst.instanceColor) this.emberInst.instanceColor.needsUpdate = true;
  }

  public spawnExplosion(worldPos: THREE.Vector3, radius = 4.6, debrisCount = 12): void {
    const exp = this.explosionPool[this.explosionCursor];
    this.explosionCursor = (this.explosionCursor + 1) % MAX_EXPLOSIONS;

    exp.active = true;
    exp.maxLife = 0.42;
    exp.life = exp.maxLife;
    exp.maxRadius = radius;
    exp.coreMesh.position.set(worldPos.x, Math.max(0.45, worldPos.y), worldPos.z);
    exp.ringMesh.position.set(worldPos.x, 0.14, worldPos.z);
    exp.coreMesh.visible = true;
    exp.ringMesh.visible = true;

    if (this.effectsScale > 0.6) {
      this.triggerFlashDisc(worldPos, radius * 1.6, 0.18);
    }

    const smokeCount = Math.max(2, Math.round(6 * this.effectsScale));
    for (let i = 0; i < smokeCount; i++) {
      const idx = this.smokeCursor;
      const s = this.smokePool[idx];
      this.smokeCursor = (this.smokeCursor + 1) % MAX_SMOKE;
      s.active = true;
      s.maxLife = 0.72 + Math.random() * 0.24;
      s.life = s.maxLife;
      s.startScale = 0.9;
      s.endScale = 3.1;
      s.pos.set(
        worldPos.x + (Math.random() - 0.5) * 1.4,
        Math.max(0.4, worldPos.y),
        worldPos.z + (Math.random() - 0.5) * 1.4
      );
      s.vel.set(
        (Math.random() - 0.5) * 3.5,
        3.0 + Math.random() * 2.4,
        (Math.random() - 0.5) * 3.5
      );
      this.smokeInst.setColorAt(
        idx,
        i % 2 === 0 ? this.smokeMuzzleDark : this.smokeImpactAsh
      );
    }
    this.smokeInst.visible = true;
    if (this.smokeInst.instanceColor) this.smokeInst.instanceColor.needsUpdate = true;

    // Sparks from impact explosion
    const sparkCount = Math.max(3, Math.round(9 * this.effectsScale));
    for (let i = 0; i < sparkCount; i++) {
      const idx = this.emberCursor;
      const e = this.emberPool[idx];
      this.emberCursor = (this.emberCursor + 1) % MAX_EMBERS;
      const angle = Math.random() * Math.PI * 2;
      const spd = 7 + Math.random() * 10;
      e.active = true;
      e.maxLife = 0.28 + Math.random() * 0.25;
      e.life = e.maxLife;
      e.baseScale = 0.7 + Math.random() * 0.65;
      e.pos.set(worldPos.x, Math.max(0.35, worldPos.y), worldPos.z);
      e.vel.set(Math.cos(angle) * spd, 4 + Math.random() * 6, Math.sin(angle) * spd);
      this.emberInst.setColorAt(idx, i % 2 === 0 ? this.emberBright : this.emberOrange);
    }
    this.emberInst.visible = true;
    if (this.emberInst.instanceColor) this.emberInst.instanceColor.needsUpdate = true;

    const count = Math.max(3, Math.round(Math.min(debrisCount, 16) * this.effectsScale));
    for (let i = 0; i < count; i++) {
      const d = this.debrisPool[this.debrisCursor];
      this.debrisCursor = (this.debrisCursor + 1) % MAX_DEBRIS;
      const angle = Math.random() * Math.PI * 2;
      const spd = 4.5 + Math.random() * 9.0;
      d.active = true;
      d.maxLife = 0.55 + Math.random() * 0.3;
      d.life = d.maxLife;
      d.pos.set(worldPos.x, Math.max(0.35, worldPos.y), worldPos.z);
      d.baseScale = 0.75 + Math.random() * 0.85;
      d.vel.set(Math.cos(angle) * spd, 4.8 + Math.random() * 6.2, Math.sin(angle) * spd);
      d.rot.set(Math.random(), Math.random(), 0);
      d.rotSpeed.set(Math.random() * 8, Math.random() * 8, Math.random() * 8);
    }
    this.debrisInst.visible = true;
  }

  public spawnTrackDust(tankPos: THREE.Vector3, hullYaw: number, speed: number): void {
    if (this.effectsScale < 0.45 && Math.random() > 0.5) return;

    const dirSign = speed >= 0 ? 1 : -1;
    const fwdX = -Math.sin(hullYaw);
    const fwdZ = -Math.cos(hullYaw);
    const rightX = Math.cos(hullYaw);
    const rightZ = -Math.sin(hullYaw);
    const speedRatio = Math.min(1, Math.abs(speed) / 14);

    for (const sideSign of [-1, 1]) {
      const idx = this.smokeCursor;
      const s = this.smokePool[idx];
      this.smokeCursor = (this.smokeCursor + 1) % MAX_SMOKE;

      s.active = true;
      s.maxLife = 0.58 + Math.random() * 0.28;
      s.life = s.maxLife;
      s.startScale = 0.55 + speedRatio * 0.45;
      s.endScale = 2.05 + speedRatio * 1.05;
      s.pos.set(
        tankPos.x - fwdX * (2.35 * dirSign) + rightX * (1.28 * sideSign) + (Math.random() - 0.5) * 0.45,
        0.38 + Math.random() * 0.25,
        tankPos.z - fwdZ * (2.35 * dirSign) + rightZ * (1.28 * sideSign) + (Math.random() - 0.5) * 0.45
      );
      s.vel.set(
        -fwdX * (1.4 * dirSign) + (Math.random() - 0.5) * 1.4,
        0.85 + Math.random() * 0.9,
        -fwdZ * (1.4 * dirSign) + (Math.random() - 0.5) * 1.4
      );
      s.rot.set(Math.random() * 3, Math.random() * 3, Math.random() * 3);
      this.smokeInst.setColorAt(idx, this.smokeTrackDust);
    }
    this.smokeInst.visible = true;
    if (this.smokeInst.instanceColor) this.smokeInst.instanceColor.needsUpdate = true;
  }

  public spawnTracerSpark(worldPos: THREE.Vector3): void {
    const sparkCount = Math.max(2, Math.round(4 * this.effectsScale));
    for (let i = 0; i < sparkCount; i++) {
      const idx = this.emberCursor;
      const e = this.emberPool[idx];
      this.emberCursor = (this.emberCursor + 1) % MAX_EMBERS;
      const angle = Math.random() * Math.PI * 2;
      const spd = 4.5 + Math.random() * 6.5;
      e.active = true;
      e.maxLife = 0.16 + Math.random() * 0.14;
      e.life = e.maxLife;
      e.baseScale = 0.55 + Math.random() * 0.45;
      e.pos.set(worldPos.x, Math.max(0.25, worldPos.y), worldPos.z);
      e.vel.set(Math.cos(angle) * spd, 2.5 + Math.random() * 4.0, Math.sin(angle) * spd);
      this.emberInst.setColorAt(idx, i % 2 === 0 ? this.emberBright : this.emberOrange);
    }
    this.emberInst.visible = true;
    if (this.emberInst.instanceColor) this.emberInst.instanceColor.needsUpdate = true;
  }

  /**
   * Realistic machine-gun muzzle flash + forward directional hot sparks + light gunsmoke wisp.
   */
  public spawnMgMuzzleEffect(worldPos: THREE.Vector3, yawRad: number, heavy = false): void {
    const fwdX = -Math.sin(yawRad);
    const fwdZ = -Math.cos(yawRad);

    // Bright forward sparks cone
    const sparkCount = Math.max(2, Math.round((heavy ? 5 : 3) * this.effectsScale));
    for (let i = 0; i < sparkCount; i++) {
      const idx = this.emberCursor;
      const e = this.emberPool[idx];
      this.emberCursor = (this.emberCursor + 1) % MAX_EMBERS;
      const spreadYaw = yawRad + (Math.random() - 0.5) * 0.55;
      const spd = (heavy ? 13 : 9.5) + Math.random() * 7;
      e.active = true;
      e.maxLife = 0.09 + Math.random() * 0.07;
      e.life = e.maxLife;
      e.baseScale = (heavy ? 1.05 : 0.72) + Math.random() * 0.35;
      e.pos.set(
        worldPos.x + fwdX * 0.14,
        Math.max(0.25, worldPos.y),
        worldPos.z + fwdZ * 0.14
      );
      e.vel.set(
        -Math.sin(spreadYaw) * spd,
        (Math.random() - 0.3) * 2.2,
        -Math.cos(spreadYaw) * spd
      );
      this.emberInst.setColorAt(idx, i === 0 ? this.emberBright : this.emberOrange);
    }
    this.emberInst.visible = true;
    if (this.emberInst.instanceColor) this.emberInst.instanceColor.needsUpdate = true;

    // Gunpowder barrel smoke puff
    const puffCount = heavy ? 2 : 1;
    for (let i = 0; i < puffCount; i++) {
      const idx = this.smokeCursor;
      const s = this.smokePool[idx];
      this.smokeCursor = (this.smokeCursor + 1) % MAX_SMOKE;
      s.active = true;
      s.maxLife = 0.38 + Math.random() * 0.18;
      s.life = s.maxLife;
      s.startScale = heavy ? 0.24 : 0.16;
      s.endScale = heavy ? 0.95 : 0.62;
      s.pos.set(
        worldPos.x + fwdX * (0.22 + i * 0.18),
        Math.max(0.25, worldPos.y),
        worldPos.z + fwdZ * (0.22 + i * 0.18)
      );
      s.vel.set(
        fwdX * (2.6 + Math.random() * 1.4) + (Math.random() - 0.5) * 0.5,
        0.75 + Math.random() * 0.65,
        fwdZ * (2.6 + Math.random() * 1.4) + (Math.random() - 0.5) * 0.5
      );
      s.rot.set(Math.random() * 3, Math.random() * 3, Math.random() * 3);
      this.smokeInst.setColorAt(idx, this.smokeGunpowderLight);
    }
    this.smokeInst.visible = true;
    if (this.smokeInst.instanceColor) this.smokeInst.instanceColor.needsUpdate = true;
  }

  /**
   * Continuous diesel engine exhaust smoke from vehicle tailpipes.
   */
  public spawnExhaustSmoke(
    worldPos: THREE.Vector3,
    backDirX: number,
    backDirZ: number,
    throttleNorm = 0.4
  ): void {
    if (this.effectsScale < 0.4 && Math.random() > 0.45) return;
    const t = Math.max(0.15, Math.min(1, throttleNorm));
    const idx = this.smokeCursor;
    const s = this.smokePool[idx];
    this.smokeCursor = (this.smokeCursor + 1) % MAX_SMOKE;

    s.active = true;
    s.maxLife = 0.65 + t * 0.35;
    s.life = s.maxLife;
    s.startScale = 0.22 + t * 0.16;
    s.endScale = 0.95 + t * 0.65;
    s.pos.set(
      worldPos.x + (Math.random() - 0.5) * 0.12,
      Math.max(0.32, worldPos.y),
      worldPos.z + (Math.random() - 0.5) * 0.12
    );
    s.vel.set(
      backDirX * (1.2 + t * 2.1) + (Math.random() - 0.5) * 0.4,
      0.8 + t * 0.9 + Math.random() * 0.4,
      backDirZ * (1.2 + t * 2.1) + (Math.random() - 0.5) * 0.4
    );
    s.rot.set(Math.random() * 3, Math.random() * 3, Math.random() * 3);
    this.smokeInst.setColorAt(
      idx,
      t > 0.6 ? this.smokeMuzzleDark : this.smokeDieselExhaust
    );
    this.smokeInst.visible = true;
    if (this.smokeInst.instanceColor) this.smokeInst.instanceColor.needsUpdate = true;
  }

  public resetAllEffects(): void {
    this.muzzleLife = 0;
    this.muzzleGroup.visible = false;
    this.flashDiscLife = 0;
    this.flashDiscMesh.visible = false;

    for (let i = 0; i < MAX_SMOKE; i++) {
      this.smokePool[i].active = false;
      this.smokeInst.setMatrixAt(i, this.zeroMatrix);
    }
    this.smokeInst.visible = false;
    this.smokeInst.instanceMatrix.needsUpdate = true;

    for (let i = 0; i < MAX_EMBERS; i++) {
      this.emberPool[i].active = false;
      this.emberInst.setMatrixAt(i, this.zeroMatrix);
    }
    this.emberInst.visible = false;
    this.emberInst.instanceMatrix.needsUpdate = true;

    for (let i = 0; i < MAX_DEBRIS; i++) {
      this.debrisPool[i].active = false;
      this.debrisInst.setMatrixAt(i, this.zeroMatrix);
    }
    this.debrisInst.visible = false;
    this.debrisInst.instanceMatrix.needsUpdate = true;

    for (let i = 0; i < MAX_EXPLOSIONS; i++) {
      this.explosionPool[i].active = false;
      this.explosionPool[i].coreMesh.visible = false;
      this.explosionPool[i].ringMesh.visible = false;
    }

    for (let i = 0; i < MAX_AMBIENT_FIRES; i++) {
      this.ambientFirePool[i].active = false;
      this.fireInst.setMatrixAt(i, this.zeroMatrix);
    }
    this.fireInst.visible = false;
    this.fireInst.instanceMatrix.needsUpdate = true;
  }

  public setAmbientFires(spots: ReadonlyArray<{ x: number; y: number; z: number; scale: number }>): void {
    let cursor = 0;
    const tongues = spots.length > 14 ? 2 : 3;
    for (let s = 0; s < spots.length && cursor < MAX_AMBIENT_FIRES; s++) {
      const spot = spots[s];
      for (let t = 0; t < tongues && cursor < MAX_AMBIENT_FIRES; t++) {
        const f = this.ambientFirePool[cursor];
        const angle = (t / tongues) * Math.PI * 2;
        const spread = 0.28 * spot.scale;
        f.active = true;
        f.x = spot.x + Math.cos(angle) * spread;
        f.y = spot.y;
        f.z = spot.z + Math.sin(angle) * spread;
        f.scale = spot.scale * (t === 0 ? 1.15 : 0.85);
        f.phase = s * 1.9 + t * 2.1;
        cursor++;
      }
    }
    for (let i = cursor; i < MAX_AMBIENT_FIRES; i++) {
      this.ambientFirePool[i].active = false;
      this.fireInst.setMatrixAt(i, this.zeroMatrix);
    }
    this.fireInst.visible = cursor > 0;
    this.fireInst.instanceMatrix.needsUpdate = true;
  }

  public spawnAmbientSmokePlume(x: number, y: number, z: number, scale = 1.0): void {
    const idx = this.smokeCursor;
    const s = this.smokePool[idx];
    this.smokeCursor = (this.smokeCursor + 1) % MAX_SMOKE;
    s.active = true;
    s.maxLife = 1.25 + Math.random() * 0.45;
    s.life = s.maxLife;
    s.startScale = 0.75 * scale;
    s.endScale = 3.2 * scale;
    s.pos.set(
      x + (Math.random() - 0.5) * 0.7 * scale,
      y + 0.85 * scale,
      z + (Math.random() - 0.5) * 0.7 * scale
    );
    s.vel.set(
      (Math.random() - 0.35) * 0.9,
      2.4 + Math.random() * 1.4,
      (Math.random() - 0.5) * 0.7
    );
    s.rot.set(Math.random() * 3, Math.random() * 3, Math.random() * 3);
    this.smokeInst.setColorAt(idx, Math.random() > 0.35 ? this.smokeMuzzleDark : this.smokeMuzzleWarm);
    this.smokeInst.visible = true;
    if (this.smokeInst.instanceColor) this.smokeInst.instanceColor.needsUpdate = true;

    if (Math.random() < 0.7 * this.effectsScale) {
      const eIdx = this.emberCursor;
      const e = this.emberPool[eIdx];
      this.emberCursor = (this.emberCursor + 1) % MAX_EMBERS;
      e.active = true;
      e.maxLife = 0.5 + Math.random() * 0.35;
      e.life = e.maxLife;
      e.baseScale = 0.65 * scale;
      e.pos.set(x + (Math.random() - 0.5) * 0.6, y + 0.5, z + (Math.random() - 0.5) * 0.6);
      e.vel.set((Math.random() - 0.5) * 2.2, 4.8 + Math.random() * 3.5, (Math.random() - 0.5) * 2.2);
      this.emberInst.setColorAt(eIdx, Math.random() > 0.4 ? this.emberBright : this.emberOrange);
      this.emberInst.visible = true;
      if (this.emberInst.instanceColor) this.emberInst.instanceColor.needsUpdate = true;
    }
  }

  private triggerFlashDisc(pos: THREE.Vector3, maxScale: number, duration: number): void {
    this.flashDiscMesh.position.set(pos.x, 0.18, pos.z);
    this.flashDiscMaxScale = maxScale;
    this.flashDiscMaxLife = duration;
    this.flashDiscLife = duration;
    this.flashDiscMesh.visible = true;
  }

  public update(dt: number, windVelX = 0, windVelZ = 0): void {
    // Multi-stage muzzle blast animation: sharp burst -> fading lance
    if (this.muzzleLife > 0) {
      this.muzzleLife -= dt;
      if (this.muzzleLife <= 0) {
        this.muzzleGroup.visible = false;
      } else {
        const progress = 1 - this.muzzleLife / this.muzzleDuration;
        const punch = progress < 0.25 ? 0.85 + progress * 1.4 : 1.2 - (progress - 0.25) * 0.55;
        this.muzzleGroup.scale.set(punch, punch, 0.85 + (1 - progress) * 0.65);

        const fade = Math.max(0, 1 - progress);
        this.muzzleWhiteCoreMat.opacity = fade * fade;
        this.muzzleFlameLanceMat.opacity = fade * 0.92;
        this.muzzleOuterBurstMat.opacity = fade * 0.78;
        this.muzzleSpikeMat.opacity = fade * 0.85;
      }
    }

    // Additive ground flash disc fade
    if (this.flashDiscLife > 0) {
      this.flashDiscLife -= dt;
      if (this.flashDiscLife <= 0) {
        this.flashDiscMesh.visible = false;
      } else {
        const t = this.flashDiscLife / this.flashDiscMaxLife;
        this.flashDiscMesh.scale.setScalar(this.flashDiscMaxScale * (1.25 - t * 0.5));
        this.flashDiscMat.opacity = t * 0.48;
      }
    }

    // Update InstancedMesh smoke
    let smokeDirty = false;
    let smokeAlive = 0;
    for (let i = 0; i < MAX_SMOKE; i++) {
      const p = this.smokePool[i];
      if (!p.active) continue;
      smokeDirty = true;
      p.life -= dt;
      if (p.life <= 0) {
        p.active = false;
        this.smokeInst.setMatrixAt(i, this.zeroMatrix);
        continue;
      }
      smokeAlive++;
      const progress = 1 - p.life / p.maxLife;
      p.pos.addScaledVector(p.vel, dt);
      p.pos.x += windVelX * progress * dt;
      p.pos.z += windVelZ * progress * dt;
      p.vel.multiplyScalar(0.92);
      p.vel.y += 0.65 * dt; // warm smoke rises gently
      const lifeFade = progress < 0.65 ? 1 : (1 - progress) / 0.35;
      const sc = THREE.MathUtils.lerp(p.startScale, p.endScale, Math.sqrt(progress)) * lifeFade;
      p.rot.y += dt * 0.8;
      this.quatScratch.setFromEuler(p.rot);
      this.scaleScratch.setScalar(Math.max(0.01, sc));
      this.matrixScratch.compose(p.pos, this.quatScratch, this.scaleScratch);
      this.smokeInst.setMatrixAt(i, this.matrixScratch);
    }
    if (smokeDirty) {
      this.smokeInst.instanceMatrix.needsUpdate = true;
      this.smokeInst.visible = smokeAlive > 0;
    }

    // Update InstancedMesh glowing embers/sparks
    let emberDirty = false;
    let emberAlive = 0;
    for (let i = 0; i < MAX_EMBERS; i++) {
      const e = this.emberPool[i];
      if (!e.active) continue;
      emberDirty = true;
      e.life -= dt;
      if (e.life <= 0) {
        e.active = false;
        this.emberInst.setMatrixAt(i, this.zeroMatrix);
        continue;
      }
      emberAlive++;
      e.vel.y -= 9.8 * dt;
      e.vel.multiplyScalar(0.96);
      e.pos.addScaledVector(e.vel, dt);
      e.pos.x += windVelX * 0.65 * dt;
      e.pos.z += windVelZ * 0.65 * dt;
      if (e.pos.y < 0.08) {
        e.pos.y = 0.08;
        e.vel.y = Math.abs(e.vel.y) * 0.25;
      }
      const fade = Math.max(0.05, e.life / e.maxLife);
      this.dirScratch.copy(e.vel);
      if (this.dirScratch.lengthSq() > 0.001) {
        this.dirScratch.normalize();
        this.quatScratch.setFromUnitVectors(this.upVec, this.dirScratch);
      } else {
        this.quatScratch.identity();
      }
      this.scaleScratch.set(fade * e.baseScale, fade * e.baseScale, (0.6 + fade * 1.1) * e.baseScale);
      this.matrixScratch.compose(e.pos, this.quatScratch, this.scaleScratch);
      this.emberInst.setMatrixAt(i, this.matrixScratch);
    }
    if (emberDirty) {
      this.emberInst.instanceMatrix.needsUpdate = true;
      this.emberInst.visible = emberAlive > 0;
    }

    // Update InstancedMesh debris
    let debrisDirty = false;
    let debrisAlive = 0;
    for (let i = 0; i < MAX_DEBRIS; i++) {
      const d = this.debrisPool[i];
      if (!d.active) continue;
      debrisDirty = true;
      d.life -= dt;
      if (d.life <= 0) {
        d.active = false;
        this.debrisInst.setMatrixAt(i, this.zeroMatrix);
        continue;
      }
      debrisAlive++;
      d.vel.y -= 18 * dt;
      d.pos.addScaledVector(d.vel, dt);
      if (d.pos.y < 0.15) {
        d.pos.y = 0.15;
        d.vel.y = Math.abs(d.vel.y) * 0.35;
        d.vel.x *= 0.7;
        d.vel.z *= 0.7;
      }
      d.rot.x += d.rotSpeed.x * dt;
      d.rot.y += d.rotSpeed.y * dt;
      const shrink = Math.min(1, (d.life / d.maxLife) * 2.2) * d.baseScale;
      this.quatScratch.setFromEuler(d.rot);
      this.scaleScratch.setScalar(Math.max(0.01, shrink));
      this.matrixScratch.compose(d.pos, this.quatScratch, this.scaleScratch);
      this.debrisInst.setMatrixAt(i, this.matrixScratch);
    }
    if (debrisDirty) {
      this.debrisInst.instanceMatrix.needsUpdate = true;
      this.debrisInst.visible = debrisAlive > 0;
    }

    // Explosion pool
    for (let i = 0; i < MAX_EXPLOSIONS; i++) {
      const e = this.explosionPool[i];
      if (!e.active) continue;
      e.life -= dt;
      if (e.life <= 0) {
        e.active = false;
        e.coreMesh.visible = false;
        e.ringMesh.visible = false;
        continue;
      }
      const progress = 1 - e.life / e.maxLife;
      const coreScale = THREE.MathUtils.lerp(0.6, e.maxRadius * 0.58, Math.sin(progress * Math.PI * 0.5));
      e.coreMesh.scale.setScalar(coreScale);
      e.coreMat.opacity = (1 - progress) * 0.88;

      const ringScale = THREE.MathUtils.lerp(0.8, e.maxRadius, progress);
      e.ringMesh.scale.setScalar(ringScale);
      e.ringMat.opacity = (1 - progress) * 0.72;
    }

    // Flicker ambient burning-city flame tongues
    if (this.fireInst.visible) {
      this.ambientFireElapsed += dt;
      for (let i = 0; i < MAX_AMBIENT_FIRES; i++) {
        const f = this.ambientFirePool[i];
        if (!f.active) continue;
        const w1 = Math.sin(this.ambientFireElapsed * 9.5 + f.phase);
        const w2 = Math.cos(this.ambientFireElapsed * 14.2 + f.phase * 1.7);
        const hScale = f.scale * (0.88 + w1 * 0.22 + w2 * 0.12);
        const wScale = f.scale * (0.85 + w2 * 0.16);
        this.eulerScratch.set(w1 * 0.12, f.phase + this.ambientFireElapsed * 1.4, w2 * 0.12);
        this.quatScratch.setFromEuler(this.eulerScratch);
        this.scaleScratch.set(wScale, Math.max(0.25, hScale), wScale);
        this.dirScratch.set(f.x, f.y, f.z);
        this.matrixScratch.compose(this.dirScratch, this.quatScratch, this.scaleScratch);
        this.fireInst.setMatrixAt(i, this.matrixScratch);
      }
      this.fireInst.instanceMatrix.needsUpdate = true;
    }
  }

  public dispose(): void {
    for (const g of this.geometries) g.dispose();
    for (const m of this.materials) m.dispose();
  }
}
