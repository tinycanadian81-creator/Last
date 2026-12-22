import * as THREE from 'three';
import { AudioManager } from '../audio/AudioManager';
import { BoxCollider } from '../core/types';
import { WorldPhysicsManager } from '../physics/WorldPhysicsManager';
import { DamageSystem } from './DamageSystem';
import { EffectsPool } from './EffectsPool';

interface PooledShell {
  group: THREE.Group;
  active: boolean;
  position: THREE.Vector3;
  prevPosition: THREE.Vector3;
  velocity: THREE.Vector3;
  life: number;
  damage: number;
  blastRadius: number;
}

interface PooledTracer {
  active: boolean;
  position: THREE.Vector3;
  prevPosition: THREE.Vector3;
  velocity: THREE.Vector3;
  life: number;
  damage: number;
}

const MAX_TRACERS = 44;

export class ProjectileSystem {
  public readonly group = new THREE.Group();

  private readonly pool: PooledShell[] = [];
  private readonly tracerPool: PooledTracer[] = [];
  private readonly tracerInst: THREE.InstancedMesh;
  private cursor = 0;
  private tracerCursor = 0;
  private readonly geometries: THREE.BufferGeometry[] = [];
  private readonly materials: THREE.Material[] = [];

  private readonly shellSpeed = 68;
  private readonly shellMaxLife = 1.65;
  private readonly shellRadius = 0.25;
  private readonly explosionRadius = 5.2;
  private readonly explosionDamage = 95;

  private readonly tracerSpeed = 132;
  private readonly tracerMaxLife = 0.62;
  private readonly tracerRadius = 0.14;
  private readonly tracerDamage = 18;

  private readonly hitPointScratch = new THREE.Vector3();
  private readonly tracerDirScratch = new THREE.Vector3();
  private readonly tracerQuatScratch = new THREE.Quaternion();
  private readonly tracerScaleScratch = new THREE.Vector3(1, 1, 1);
  private readonly tracerMatScratch = new THREE.Matrix4();
  private readonly tracerFwdAxis = new THREE.Vector3(0, 0, 1);
  private readonly zeroMatrix = new THREE.Matrix4().makeScale(0, 0, 0);

  constructor() {
    const bodyGeo = new THREE.CylinderGeometry(0.11, 0.14, 0.85, 8);
    bodyGeo.rotateX(Math.PI * 0.5);
    const tipGeo = new THREE.SphereGeometry(0.16, 8, 6);
    const trailGeo = new THREE.CylinderGeometry(0.05, 0.1, 1.5, 6);
    trailGeo.rotateX(Math.PI * 0.5);
    const tracerGeo = new THREE.BoxGeometry(0.085, 0.085, 1.85);
    this.geometries.push(bodyGeo, tipGeo, trailGeo, tracerGeo);

    const shellMat = new THREE.MeshBasicMaterial({ color: 0xfff59d });
    const tipMat = new THREE.MeshBasicMaterial({ color: 0xffffff });
    const trailMat = new THREE.MeshBasicMaterial({
      color: 0xff8f00,
      transparent: true,
      opacity: 0.72,
      depthWrite: false
    });
    const tracerMat = new THREE.MeshBasicMaterial({
      color: 0xfff59d,
      transparent: true,
      opacity: 0.95,
      blending: THREE.AdditiveBlending,
      depthWrite: false
    });
    this.materials.push(shellMat, tipMat, trailMat, tracerMat);

    const poolSize = 18;
    for (let i = 0; i < poolSize; i++) {
      const shellGroup = new THREE.Group();
      const body = new THREE.Mesh(bodyGeo, shellMat);
      const tip = new THREE.Mesh(tipGeo, tipMat);
      tip.position.z = -0.4;
      const trail = new THREE.Mesh(trailGeo, trailMat);
      trail.position.z = 0.95;

      shellGroup.add(body, tip, trail);
      shellGroup.visible = false;
      this.group.add(shellGroup);

      this.pool.push({
        group: shellGroup,
        active: false,
        position: new THREE.Vector3(),
        prevPosition: new THREE.Vector3(),
        velocity: new THREE.Vector3(),
        life: 0,
        damage: this.explosionDamage,
        blastRadius: this.explosionRadius
      });
    }

    this.tracerInst = new THREE.InstancedMesh(tracerGeo, tracerMat, MAX_TRACERS);
    this.tracerInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.tracerInst.frustumCulled = false;
    this.tracerInst.visible = false;
    for (let i = 0; i < MAX_TRACERS; i++) {
      this.tracerInst.setMatrixAt(i, this.zeroMatrix);
      this.tracerPool.push({
        active: false,
        position: new THREE.Vector3(),
        prevPosition: new THREE.Vector3(),
        velocity: new THREE.Vector3(),
        life: 0,
        damage: this.tracerDamage
      });
    }
    this.tracerInst.instanceMatrix.needsUpdate = true;
    this.group.add(this.tracerInst);
  }

  public spawnShell(
    muzzleWorldPos: THREE.Vector3,
    targetPoint: THREE.Vector3,
    yawFallback: number,
    isAutocannon = false
  ): void {
    const shell = this.pool[this.cursor];
    this.cursor = (this.cursor + 1) % this.pool.length;

    const speed = isAutocannon ? 88 : this.shellSpeed;
    shell.active = true;
    shell.life = isAutocannon ? 1.1 : this.shellMaxLife;
    shell.damage = isAutocannon ? 64 : this.explosionDamage;
    shell.blastRadius = isAutocannon ? 2.8 : this.explosionRadius;
    shell.position.copy(muzzleWorldPos);
    shell.prevPosition.copy(muzzleWorldPos);
    shell.group.scale.setScalar(isAutocannon ? 0.62 : 1.0);

    const dx = targetPoint.x - muzzleWorldPos.x;
    const dy = targetPoint.y - muzzleWorldPos.y;
    const dz = targetPoint.z - muzzleWorldPos.z;
    const len = Math.hypot(dx, dy, dz);

    if (len > 0.25) {
      shell.velocity.set((dx / len) * speed, (dy / len) * speed, (dz / len) * speed);
    } else {
      shell.velocity.set(-Math.sin(yawFallback) * speed, -0.5, -Math.cos(yawFallback) * speed);
    }

    shell.group.position.copy(shell.position);
    shell.group.lookAt(
      shell.position.x + shell.velocity.x,
      shell.position.y + shell.velocity.y,
      shell.position.z + shell.velocity.z
    );
    shell.group.visible = true;
  }

  public spawnTracer(
    muzzleWorldPos: THREE.Vector3,
    targetPoint: THREE.Vector3,
    yawFallback: number,
    damage = this.tracerDamage,
    spread = 0.055
  ): void {
    const idx = this.tracerCursor;
    this.tracerCursor = (this.tracerCursor + 1) % MAX_TRACERS;
    const tr = this.tracerPool[idx];

    tr.active = true;
    tr.life = this.tracerMaxLife;
    tr.damage = damage;
    tr.position.copy(muzzleWorldPos);
    tr.prevPosition.copy(muzzleWorldPos);

    const spreadYaw = (Math.random() - 0.5) * spread;
    const spreadPitch = (Math.random() - 0.5) * 0.025;
    let dx = targetPoint.x - muzzleWorldPos.x;
    let dy = targetPoint.y + 0.45 - muzzleWorldPos.y;
    let dz = targetPoint.z - muzzleWorldPos.z;
    const len = Math.hypot(dx, dy, dz);
    if (len <= 0.4) {
      dx = -Math.sin(yawFallback);
      dy = -0.04;
      dz = -Math.cos(yawFallback);
    } else {
      dx /= len;
      dy /= len;
      dz /= len;
    }

    const cosS = Math.cos(spreadYaw);
    const sinS = Math.sin(spreadYaw);
    const rx = dx * cosS - dz * sinS;
    const rz = dx * sinS + dz * cosS;
    tr.velocity.set(
      rx * this.tracerSpeed,
      (dy + spreadPitch) * this.tracerSpeed,
      rz * this.tracerSpeed
    );

    this.tracerInst.visible = true;
    this.writeTracerMatrix(idx, tr);
    this.tracerInst.instanceMatrix.needsUpdate = true;
  }

  private writeTracerMatrix(idx: number, tr: PooledTracer): void {
    this.tracerDirScratch.copy(tr.velocity).normalize();
    this.tracerQuatScratch.setFromUnitVectors(this.tracerFwdAxis, this.tracerDirScratch);
    this.tracerMatScratch.compose(tr.position, this.tracerQuatScratch, this.tracerScaleScratch);
    this.tracerInst.setMatrixAt(idx, this.tracerMatScratch);
  }

  public resetAll(): void {
    for (let i = 0; i < this.pool.length; i++) {
      this.pool[i].active = false;
      this.pool[i].group.visible = false;
    }
    for (let i = 0; i < MAX_TRACERS; i++) {
      this.tracerPool[i].active = false;
      this.tracerInst.setMatrixAt(i, this.zeroMatrix);
    }
    this.tracerInst.visible = false;
    this.tracerInst.instanceMatrix.needsUpdate = true;
  }

  public update(
    dt: number,
    colliders: readonly BoxCollider[],
    worldHalfBound: number,
    damageSystem: DamageSystem,
    effectsPool: EffectsPool,
    audioManager: AudioManager,
    onImpactShake: (intensity: number) => void,
    onExplosionSound?: (pos: THREE.Vector3) => void,
    worldPhysics?: WorldPhysicsManager,
    worldMinX = -worldHalfBound
  ): void {
    for (let i = 0; i < this.pool.length; i++) {
      const s = this.pool[i];
      if (!s.active) continue;

      s.life -= dt;
      if (s.life <= 0) {
        s.active = false;
        s.group.visible = false;
        continue;
      }

      s.prevPosition.copy(s.position);
      // Slight realistic gravity arc
      s.velocity.y -= 2.2 * dt;
      s.position.addScaledVector(s.velocity, dt);

      // 1. Check destructible targets & zombies (DamageSystem)
      const targetHit = damageSystem.findSegmentHit(
        s.prevPosition,
        s.position,
        this.shellRadius,
        this.hitPointScratch
      );
      if (targetHit) {
        if (targetHit.target.kind === 'zombie') {
          damageSystem.applyPointDamage(targetHit.target, 70, targetHit.hitPoint);
        }
        this.detonateShell(
          s,
          targetHit.hitPoint,
          damageSystem,
          effectsPool,
          audioManager,
          onImpactShake,
          onExplosionSound,
          worldPhysics
        );
        continue;
      }

      // 2. Check Teardown voxel buildings, abandoned cars & trees
      if (
        worldPhysics &&
        worldPhysics.findSegmentHit(s.prevPosition, s.position, this.shellRadius, this.hitPointScratch)
      ) {
        this.detonateShell(
          s,
          this.hitPointScratch,
          damageSystem,
          effectsPool,
          audioManager,
          onImpactShake,
          onExplosionSound,
          worldPhysics
        );
        continue;
      }

      // 3. Check remaining static landmarks & concrete barriers (BoxColliders)
      if (this.checkStaticColliderHit(s.position, colliders, this.shellRadius)) {
        this.detonateShell(
          s,
          s.position,
          damageSystem,
          effectsPool,
          audioManager,
          onImpactShake,
          onExplosionSound,
          worldPhysics
        );
        continue;
      }

      // 4. Check ground surface impact or arena bounds
      if (
        s.position.y <= 0.16 ||
        s.position.x < worldMinX - 6 ||
        s.position.x > worldHalfBound + 6 ||
        Math.abs(s.position.z) > worldHalfBound + 6
      ) {
        s.position.y = Math.max(0.16, s.position.y);
        this.detonateShell(
          s,
          s.position,
          damageSystem,
          effectsPool,
          audioManager,
          onImpactShake,
          onExplosionSound,
          worldPhysics
        );
        continue;
      }

      s.group.position.copy(s.position);
      s.group.lookAt(
        s.position.x + s.velocity.x,
        s.position.y + s.velocity.y,
        s.position.z + s.velocity.z
      );
    }

    // Update rapid-fire .50 cal HMG tracer rounds
    let tracersDirty = false;
    let tracersAlive = 0;
    for (let i = 0; i < MAX_TRACERS; i++) {
      const tr = this.tracerPool[i];
      if (!tr.active) continue;
      tracersDirty = true;

      tr.life -= dt;
      if (tr.life <= 0) {
        tr.active = false;
        this.tracerInst.setMatrixAt(i, this.zeroMatrix);
        continue;
      }

      tr.prevPosition.copy(tr.position);
      tr.position.addScaledVector(tr.velocity, dt);

      const targetHit = damageSystem.findSegmentHit(
        tr.prevPosition,
        tr.position,
        this.tracerRadius,
        this.hitPointScratch
      );
      if (targetHit) {
        damageSystem.applyPointDamage(targetHit.target, tr.damage, targetHit.hitPoint);
        effectsPool.spawnTracerSpark(targetHit.hitPoint);
        tr.active = false;
        this.tracerInst.setMatrixAt(i, this.zeroMatrix);
        continue;
      }

      if (
        worldPhysics &&
        worldPhysics.findSegmentHit(
          tr.prevPosition,
          tr.position,
          this.tracerRadius,
          this.hitPointScratch,
          true,
          tr.damage,
          effectsPool
        )
      ) {
        effectsPool.spawnTracerSpark(this.hitPointScratch);
        tr.active = false;
        this.tracerInst.setMatrixAt(i, this.zeroMatrix);
        continue;
      }

      if (
        this.checkStaticColliderHit(tr.position, colliders, this.tracerRadius) ||
        tr.position.y <= 0.14 ||
        tr.position.x < worldMinX - 6 ||
        tr.position.x > worldHalfBound + 6 ||
        Math.abs(tr.position.z) > worldHalfBound + 6
      ) {
        effectsPool.spawnTracerSpark(tr.position);
        tr.active = false;
        this.tracerInst.setMatrixAt(i, this.zeroMatrix);
        continue;
      }

      tracersAlive++;
      this.writeTracerMatrix(i, tr);
    }
    if (tracersDirty) {
      this.tracerInst.instanceMatrix.needsUpdate = true;
      this.tracerInst.visible = tracersAlive > 0;
    }
  }

  private checkStaticColliderHit(
    pos: THREE.Vector3,
    colliders: readonly BoxCollider[],
    radius: number
  ): boolean {
    if (pos.y > 16) return false;
    for (let i = 0; i < colliders.length; i++) {
      const c = colliders[i];
      if (c.active === false) continue;
      if (
        pos.x >= c.minX - radius &&
        pos.x <= c.maxX + radius &&
        pos.z >= c.minZ - radius &&
        pos.z <= c.maxZ + radius
      ) {
        return true;
      }
    }
    return false;
  }

  private detonateShell(
    shell: PooledShell,
    hitPos: THREE.Vector3,
    damageSystem: DamageSystem,
    effectsPool: EffectsPool,
    audioManager: AudioManager,
    onImpactShake: (intensity: number) => void,
    onExplosionSound?: (pos: THREE.Vector3) => void,
    worldPhysics?: WorldPhysicsManager
  ): void {
    shell.active = false;
    shell.group.visible = false;

    effectsPool.spawnExplosion(hitPos, shell.blastRadius, shell.blastRadius > 4 ? 14 : 7);
    damageSystem.applyRadialDamage(hitPos, shell.blastRadius, shell.damage);
    worldPhysics?.handleExplosion(
      hitPos,
      shell.blastRadius,
      shell.damage,
      effectsPool,
      onImpactShake
    );
    const heavy = shell.blastRadius > 4;
    audioManager.playExplosion(heavy ? 0.95 : 0.48);
    onImpactShake(heavy ? 0.62 : 0.24);
    onExplosionSound?.(hitPos);
  }

  public dispose(): void {
    for (const g of this.geometries) g.dispose();
    for (const m of this.materials) m.dispose();
  }
}
