import * as THREE from 'three';
import { AudioManager } from '../audio/AudioManager';
import { EffectsPool } from '../combat/EffectsPool';
import { ProjectileSystem } from '../combat/ProjectileSystem';
import { BoxCollider, DynamicVehicleCollider } from '../core/types';
import {
  resolveCircleVsOrientedVehicle,
  resolveHullEndSpheresVsBoxColliders
} from '../physics/VehicleCollisionUtil';
import { WorldPhysicsManager } from '../physics/WorldPhysicsManager';
import { buildProceduralTigrModel, ProceduralTigrModel } from '../vehicles/TigrModel';
import { PlayerTank } from '../vehicles/PlayerTank';
import { ZombieEntity } from '../zombies/ZombieEntity';
import { hasLineOfSight, isPositionClearOfColliders } from '../zombies/ZombieNavigation';

const TIGR_MAX_HP = 280;
const TIGR_HALF_W = 1.16;
const TIGR_HALF_L = 2.48;
const TIGR_WHEELBASE = 2.84;
const TIGR_SPHERE_OFFSET = 1.25;
const TIGR_SPHERE_RADIUS = 1.22;
const TIGR_BOUND_RADIUS = 2.25;

/**
 * Call-in tactical GAZ-2330 "Тигр" 4x4 wingman with roof-mounted 12.7mm "Корд" heavy MG.
 * Features genuine 4x4 inertia, Ackermann steering, spring-damper suspension,
 * OBB + multi-sphere hull collisions against buildings/cars/trees/props/player BTR,
 * and zombie crush/knockback physics.
 */
export class TigrSupportUnit {
  public readonly group = new THREE.Group();
  public readonly position = new THREE.Vector3(-512, 0, -4);

  private readonly model: ProceduralTigrModel;
  private active = false;
  private hp = TIGR_MAX_HP;
  private maxHp = TIGR_MAX_HP;
  private hullYaw = -Math.PI * 0.5;
  private turretLocalYaw = 0;
  private wheelPhase = 0;
  private steerAngle = 0;
  private speed = 0;
  private prevSpeed = 0;
  private reverseEscapeTimer = 0;
  private reverseEscapeDir = 1;

  // 4x4 spring-damper suspension state
  private hullPitch = 0;
  private hullPitchVel = 0;
  private hullRoll = 0;
  private hullRollVel = 0;
  private hullHeave = 0;
  private hullHeaveVel = 0;

  private fireCooldown = 0;
  private hitCooldown = 0;
  private exhaustAccum = 0;
  private dustAccum = 0;

  private readonly muzzleWorldScratch = new THREE.Vector3();
  private readonly targetAimScratch = new THREE.Vector3();
  private readonly exhaustWorldScratch = new THREE.Vector3();
  private readonly candidateScratch = new THREE.Vector3();
  private readonly vehProbeScratch = new THREE.Vector3();
  private readonly playerObsScratch: DynamicVehicleCollider = {
    id: 'player',
    x: 0,
    z: 0,
    yaw: 0,
    halfW: 1.55,
    halfL: 3.55,
    radius: 2.2,
    vx: 0,
    vz: 0,
    speed: 0,
    mass: 14,
    isMoving: false
  };
  private readonly selfObsScratch: DynamicVehicleCollider = {
    id: 'tigr_support',
    x: 0,
    z: 0,
    yaw: 0,
    halfW: TIGR_HALF_W,
    halfL: TIGR_HALF_L,
    radius: TIGR_BOUND_RADIUS,
    vx: 0,
    vz: 0,
    speed: 0,
    mass: 5.8,
    isMoving: false
  };

  constructor() {
    this.model = buildProceduralTigrModel('gun_support');
    this.model.root.visible = false;
    this.group.add(this.model.root);
  }

  public isActive(): boolean {
    return this.active;
  }

  public getHp(): number {
    return this.hp;
  }

  public getMaxHp(): number {
    return this.maxHp;
  }

  public getSpeed(): number {
    return this.speed;
  }

  public getHullYaw(): number {
    return this.hullYaw;
  }

  public getColliderDescriptor(): DynamicVehicleCollider | null {
    if (!this.active) return null;
    this.selfObsScratch.x = this.position.x;
    this.selfObsScratch.z = this.position.z;
    this.selfObsScratch.yaw = this.hullYaw;
    this.selfObsScratch.vx = -Math.sin(this.hullYaw) * this.speed;
    this.selfObsScratch.vz = -Math.cos(this.hullYaw) * this.speed;
    this.selfObsScratch.speed = this.speed;
    this.selfObsScratch.isMoving = Math.abs(this.speed) >= 1.6;
    return this.selfObsScratch;
  }

  public applySuspensionBump(intensity: number): void {
    const s = THREE.MathUtils.clamp(intensity, 0.1, 1.2);
    this.hullHeaveVel -= 0.65 * s;
    this.hullPitchVel += Math.cos(this.hullYaw) * 0.62 * s;
    this.hullRollVel += (Math.sin(this.hullYaw) * 0.55 + (Math.random() - 0.5) * 0.7) * s;
  }

  public deployAround(
    playerTank: PlayerTank,
    colliders: readonly BoxCollider[],
    voxelChecker: ((x: number, z: number, radius: number) => boolean) | undefined,
    worldMinX: number,
    worldHalfBound: number,
    effectsPool?: EffectsPool,
    worldPhysics?: WorldPhysicsManager
  ): boolean {
    if (this.active) return false;

    const candidates: ReadonlyArray<[number, number]> = [
      [-22, 0],
      [-24, 6],
      [-24, -6],
      [-18, 12],
      [-18, -12],
      [20, 12],
      [20, -12],
      [0, 18],
      [0, -18]
    ];

    let spawnX = THREE.MathUtils.clamp(playerTank.position.x - 16, worldMinX + 4, worldHalfBound - 4);
    let spawnZ = THREE.MathUtils.clamp(playerTank.position.z + 5.5, -worldHalfBound + 4, worldHalfBound - 4);

    for (const [ox, oz] of candidates) {
      const cx = THREE.MathUtils.clamp(playerTank.position.x + ox, worldMinX + 4, worldHalfBound - 4);
      const cz = THREE.MathUtils.clamp(playerTank.position.z + oz, -worldHalfBound + 4, worldHalfBound - 4);
      const blockedWorld = worldPhysics ? worldPhysics.isPointBlockedForVehicle(cx, cz, 2.2) : false;
      if (!blockedWorld && isPositionClearOfColliders(cx, cz, 2.2, colliders, voxelChecker)) {
        const pdx = cx - playerTank.position.x;
        const pdz = cz - playerTank.position.z;
        if (pdx * pdx + pdz * pdz > 8.5 * 8.5) {
          spawnX = cx;
          spawnZ = cz;
          break;
        }
      }
    }

    this.active = true;
    this.hp = TIGR_MAX_HP;
    this.maxHp = TIGR_MAX_HP;
    this.position.set(spawnX, 0, spawnZ);
    this.hullYaw = Math.atan2(
      -(playerTank.position.x - spawnX),
      -(playerTank.position.z - spawnZ)
    );
    this.turretLocalYaw = 0;
    this.wheelPhase = 0;
    this.steerAngle = 0;
    this.speed = 6.5;
    this.prevSpeed = 6.5;
    this.reverseEscapeTimer = 0;
    this.hullPitch = 0;
    this.hullPitchVel = 0;
    this.hullRoll = 0;
    this.hullRollVel = 0;
    this.hullHeave = 0;
    this.hullHeaveVel = 0;
    this.fireCooldown = 0.25;
    this.hitCooldown = 0;
    this.exhaustAccum = 0;
    this.dustAccum = 0;

    this.model.root.position.copy(this.position);
    this.model.root.rotation.set(0, this.hullYaw, 0);
    this.model.setSuspensionTilt(0, 0, 0);
    if (this.model.turretPivot) {
      this.model.turretPivot.rotation.y = 0;
    }
    this.model.setWheelPhase(0, 0);
    this.model.root.visible = true;

    if (effectsPool) {
      effectsPool.spawnTrackDust(this.position, this.hullYaw, 8.0);
    }
    return true;
  }

  public update(
    dt: number,
    elapsedSec: number,
    windStrength: number,
    playerTank: PlayerTank,
    zombies: readonly ZombieEntity[],
    colliders: readonly BoxCollider[],
    worldHalfBound: number,
    worldMinX: number,
    projectileSystem: ProjectileSystem,
    effectsPool: EffectsPool,
    voxelChecker?: (x: number, z: number, radius: number) => boolean,
    audioManager?: AudioManager,
    worldPhysics?: WorldPhysicsManager,
    otherVehicles?: readonly DynamicVehicleCollider[]
  ): void {
    if (!this.active) return;

    this.fireCooldown = Math.max(0, this.fireCooldown - dt);
    this.hitCooldown = Math.max(0, this.hitCooldown - dt);

    // Sync player obstacle OBB for exact vehicle-vs-vehicle separation
    this.playerObsScratch.x = playerTank.position.x;
    this.playerObsScratch.z = playerTank.position.z;
    this.playerObsScratch.yaw = playerTank.hullYaw;
    this.playerObsScratch.halfW = playerTank.vehicleType === 'btr80' ? 1.52 : 1.85;
    this.playerObsScratch.halfL = playerTank.vehicleType === 'btr80' ? 3.55 : 3.7;
    this.playerObsScratch.radius = playerTank.tankRadius;
    this.playerObsScratch.vx = playerTank.getVelocityX();
    this.playerObsScratch.vz = playerTank.getVelocityZ();
    this.playerObsScratch.speed = playerTank.speed;

    // 1. Zombie melee pressure (only zombies outside armor shell within reach hit the Tigr)
    for (let i = 0; i < zombies.length; i++) {
      const z = zombies[i];
      if (!z.activeInWorld || !z.alive) continue;
      const dx = z.position.x - this.position.x;
      const dz = z.position.z - this.position.z;
      const reach = z.isBoss ? 3.6 : 2.85;
      if (dx * dx + dz * dz <= reach * reach && this.hitCooldown <= 0 && Math.abs(this.speed) < 2.2) {
        this.hitCooldown = 0.9;
        const dmg = Math.max(5, Math.round(z.stats.damage * (z.isBoss ? 2.1 : 1.0)));
        this.hp = Math.max(0, this.hp - dmg);
        effectsPool.spawnTracerSpark(this.position);
        this.applySuspensionBump(0.28);
        if (this.hp <= 0) {
          effectsPool.spawnExplosion(this.position, 4.8, 12);
          audioManager?.playExplosion();
          this.active = false;
          this.model.root.visible = false;
          return;
        }
      }
    }

    // 2. Determine escort wingman goal beside/behind Player BTR-80A
    const pFwdX = -Math.sin(playerTank.hullYaw);
    const pFwdZ = -Math.cos(playerTank.hullYaw);
    const pRightX = Math.cos(playerTank.hullYaw);
    const pRightZ = -Math.sin(playerTank.hullYaw);

    let goalX = THREE.MathUtils.clamp(
      playerTank.position.x - pFwdX * 9.2 + pRightX * 7.2,
      worldMinX + 3.0,
      worldHalfBound - 3.0
    );
    let goalZ = THREE.MathUtils.clamp(
      playerTank.position.z - pFwdZ * 9.2 + pRightZ * 7.2,
      -worldHalfBound + 3.0,
      worldHalfBound - 3.0
    );

    const isSlotBlocked = (gx: number, gz: number): boolean => {
      if (!isPositionClearOfColliders(gx, gz, 2.2, colliders, voxelChecker)) return true;
      if (worldPhysics && worldPhysics.isPointBlockedForVehicle(gx, gz, 2.0)) return true;
      return false;
    };

    if (isSlotBlocked(goalX, goalZ)) {
      goalX = THREE.MathUtils.clamp(
        playerTank.position.x - pFwdX * 9.5 - pRightX * 7.2,
        worldMinX + 3.0,
        worldHalfBound - 3.0
      );
      goalZ = THREE.MathUtils.clamp(
        playerTank.position.z - pFwdZ * 9.5 - pRightZ * 7.2,
        -worldHalfBound + 3.0,
        worldHalfBound - 3.0
      );
    }

    // 3. Whisker-probe collision-free heading + genuine 4x4 Ackermann physics
    const dxGoal = goalX - this.position.x;
    const dzGoal = goalZ - this.position.z;
    const distGoal = Math.hypot(dxGoal, dzGoal);

    let targetSpeed = 0;
    let targetYaw = this.hullYaw;
    if (distGoal > 3.2) {
      targetSpeed = distGoal > 22 ? 15.5 : distGoal > 9 ? 11.2 : 6.4;
      targetYaw = this.chooseSteerYaw(
        goalX,
        goalZ,
        colliders,
        worldHalfBound,
        worldMinX,
        voxelChecker,
        worldPhysics,
        otherVehicles
      );
    }

    // If jammed against a wall/wreck while trying to go forward, execute a brief reverse-and-turn maneuver
    if (this.reverseEscapeTimer > 0) {
      this.reverseEscapeTimer = Math.max(0, this.reverseEscapeTimer - dt);
      targetSpeed = -5.6;
    }

    this.prevSpeed = this.speed;
    if (Math.abs(targetSpeed) > 0.1) {
      const opposing = targetSpeed * this.speed < -0.2;
      const accelRate = opposing ? 18.5 : targetSpeed < 0 ? 10.0 : 11.2;
      const diff = targetSpeed - this.speed;
      const maxDelta = accelRate * dt;
      this.speed += THREE.MathUtils.clamp(diff, -maxDelta, maxDelta);
    } else {
      const drag = 5.4 * dt;
      this.speed = Math.abs(this.speed) <= drag ? 0 : this.speed - Math.sign(this.speed) * drag;
    }
    this.speed = THREE.MathUtils.clamp(this.speed, -6.8, 16.0);

    // Ackermann wheel steer & bicycle kinematics heading rate
    const rawYawDiff = Math.atan2(
      Math.sin(targetYaw - this.hullYaw),
      Math.cos(targetYaw - this.hullYaw)
    );
    const desiredSteer =
      this.reverseEscapeTimer > 0
        ? this.reverseEscapeDir * 0.42
        : THREE.MathUtils.clamp(rawYawDiff * 1.15, -0.44, 0.44);
    this.steerAngle = THREE.MathUtils.lerp(this.steerAngle, desiredSteer, 1 - Math.exp(-9.0 * dt));

    const prevYaw = this.hullYaw;
    if (Math.abs(this.speed) > 0.15) {
      const yawRate = (this.speed / TIGR_WHEELBASE) * Math.tan(this.steerAngle);
      const clampedRate = THREE.MathUtils.clamp(yawRate, -2.55, 2.55);
      this.hullYaw = this.wrapAngle(this.hullYaw + clampedRate * dt);
    }
    const yawDelta = this.wrapAngle(this.hullYaw - prevYaw);

    // Integrate forward motion along hull vector
    const fwdX = -Math.sin(this.hullYaw);
    const fwdZ = -Math.cos(this.hullYaw);
    const desiredPosX = this.position.x + fwdX * this.speed * dt;
    const desiredPosZ = this.position.z + fwdZ * this.speed * dt;

    this.candidateScratch.set(desiredPosX, 0, desiredPosZ);
    this.candidateScratch.x = THREE.MathUtils.clamp(
      this.candidateScratch.x,
      worldMinX + 2.4,
      worldHalfBound - 2.4
    );
    this.candidateScratch.z = THREE.MathUtils.clamp(
      this.candidateScratch.z,
      -worldHalfBound + 2.4,
      worldHalfBound - 2.4
    );

    // Multi-sphere hull collision against ALL static box colliders (buildings, fences, bridge walls, props)
    let hitWall = resolveHullEndSpheresVsBoxColliders(
      this.candidateScratch,
      this.hullYaw,
      TIGR_SPHERE_OFFSET,
      TIGR_SPHERE_RADIUS,
      colliders
    );

    // Teardown WorldPhysics interaction (buildings w/o wall breach, cars, trees, street props)
    if (worldPhysics) {
      const res = worldPhysics.interactWithLightVehicle(
        this.candidateScratch,
        1.78,
        fwdX * this.speed,
        fwdZ * this.speed,
        this.speed,
        effectsPool,
        (intensity) => this.applySuspensionBump(intensity),
        dt
      );
      if (res.blockedByBuilding) {
        hitWall = true;
      }
      if (res.speedMultiplier < 1) {
        this.speed *= res.speedMultiplier;
      }
    }

    // Oriented vehicle-vs-vehicle collision vs Player BTR/Abrams + any active vehicles (Ural/Evac/Convoy)
    let hitOtherVehicle = false;
    for (const endSign of [-1, 0, 1]) {
      const off = endSign * TIGR_SPHERE_OFFSET;
      this.vehProbeScratch.set(
        this.candidateScratch.x + fwdX * off,
        0,
        this.candidateScratch.z + fwdZ * off
      );
      const prevX = this.vehProbeScratch.x;
      const prevZ = this.vehProbeScratch.z;
      if (resolveCircleVsOrientedVehicle(this.vehProbeScratch, TIGR_SPHERE_RADIUS, this.playerObsScratch, 0.15)) {
        this.candidateScratch.x += this.vehProbeScratch.x - prevX;
        this.candidateScratch.z += this.vehProbeScratch.z - prevZ;
        hitOtherVehicle = true;
      }
      if (otherVehicles) {
        for (let ov = 0; ov < otherVehicles.length; ov++) {
          const other = otherVehicles[ov];
          if (other.id === 'tigr_support' || other.id === 'player') continue;
          const ox0 = this.vehProbeScratch.x;
          const oz0 = this.vehProbeScratch.z;
          if (resolveCircleVsOrientedVehicle(this.vehProbeScratch, TIGR_SPHERE_RADIUS, other, 0.15)) {
            this.candidateScratch.x += this.vehProbeScratch.x - ox0;
            this.candidateScratch.z += this.vehProbeScratch.z - oz0;
            hitOtherVehicle = true;
          }
        }
      }
    }

    // Post-collision clamp inside world
    this.candidateScratch.x = THREE.MathUtils.clamp(
      this.candidateScratch.x,
      worldMinX + 2.4,
      worldHalfBound - 2.4
    );
    this.candidateScratch.z = THREE.MathUtils.clamp(
      this.candidateScratch.z,
      -worldHalfBound + 2.4,
      worldHalfBound - 2.4
    );

    const actualDx = this.candidateScratch.x - this.position.x;
    const actualDz = this.candidateScratch.z - this.position.z;
    const actualDist = Math.hypot(actualDx, actualDz);
    this.position.copy(this.candidateScratch);

    if (hitWall || hitOtherVehicle) {
      this.speed *= 0.65;
      if (Math.abs(targetSpeed) > 4.0 && actualDist < 0.8 * dt && this.reverseEscapeTimer <= 0) {
        this.reverseEscapeTimer = 0.85;
        this.reverseEscapeDir = rawYawDiff >= 0 ? -1 : 1;
        this.applySuspensionBump(0.32);
      }
    }

    this.wheelPhase -= (actualDx * fwdX + actualDz * fwdZ) * 1.78;

    // 4. Spring-Damper 4x4 Suspension Physics (squat, brake dive, corner roll, bumps)
    const accel = (this.speed - this.prevSpeed) / Math.max(0.001, dt);
    const targetPitch = THREE.MathUtils.clamp(accel * 0.0032, -0.055, 0.055);
    const turnCentrifugal = this.speed * (yawDelta / Math.max(0.001, dt));
    const targetRoll = THREE.MathUtils.clamp(-turnCentrifugal * 0.0035, -0.068, 0.068);

    const springK = 48.0;
    const damperC = 7.8;
    this.hullPitchVel += ((targetPitch - this.hullPitch) * springK - this.hullPitchVel * damperC) * dt;
    this.hullRollVel += ((targetRoll - this.hullRoll) * springK - this.hullRollVel * damperC) * dt;
    this.hullHeaveVel += (-this.hullHeave * 58.0 - this.hullHeaveVel * 9.0) * dt;

    this.hullPitch = THREE.MathUtils.clamp(this.hullPitch + this.hullPitchVel * dt, -0.14, 0.14);
    this.hullRoll = THREE.MathUtils.clamp(this.hullRoll + this.hullRollVel * dt, -0.14, 0.14);
    this.hullHeave = THREE.MathUtils.clamp(this.hullHeave + this.hullHeaveVel * dt, -0.14, 0.1);

    this.model.root.position.copy(this.position);
    this.model.root.rotation.set(0, this.hullYaw, 0);
    this.model.setSuspensionTilt(this.hullPitch, this.hullRoll, this.hullHeave);
    this.model.setWheelPhase(this.wheelPhase, this.steerAngle);
    this.model.setAntennaSway(elapsedSec, this.speed, windStrength);

    // 5. Tire trails & dust kicked up by moving Tigr
    if (worldPhysics && actualDist > 0.005) {
      worldPhysics.groundTrails.updateSecondaryVehicleTrail(
        'tigr_support',
        dt,
        this.position.x,
        this.position.z,
        this.hullYaw,
        1.04,
        0.48
      );
    }
    if (Math.abs(this.speed) > 2.6) {
      this.dustAccum += dt;
      if (this.dustAccum >= 0.15) {
        this.dustAccum = 0;
        effectsPool.spawnTrackDust(this.position, this.hullYaw, this.speed * 0.75);
      }
    }

    // 6. Diesel exhaust smoke from tailpipe
    this.exhaustAccum += dt;
    const exhaustInterval = Math.abs(this.speed) > 2.5 ? 0.13 : 0.28;
    if (this.exhaustAccum >= exhaustInterval) {
      this.exhaustAccum = 0;
      this.model.root.updateMatrixWorld(true);
      this.model.exhaustTip.getWorldPosition(this.exhaustWorldScratch);
      effectsPool.spawnExhaustSmoke(
        this.exhaustWorldScratch,
        Math.sin(this.hullYaw),
        Math.cos(this.hullYaw),
        THREE.MathUtils.clamp(Math.abs(this.speed) / 13.5 + 0.24, 0.25, 0.95)
      );
    }

    // 7. Target acquisition & roof 12.7mm "Корд" heavy MG fire
    let bestTarget: ZombieEntity | null = null;
    let bestScore = -Infinity;
    for (let i = 0; i < zombies.length; i++) {
      const z = zombies[i];
      if (!z.activeInWorld || !z.alive) continue;
      const dx = z.position.x - this.position.x;
      const dz = z.position.z - this.position.z;
      const dSq = dx * dx + dz * dz;
      if (dSq > 46 * 46) continue;
      if (
        hasLineOfSight(
          this.position.x,
          this.position.z,
          z.position.x,
          z.position.z,
          colliders,
          voxelChecker
        )
      ) {
        const dist = Math.sqrt(dSq);
        let bonus = 0;
        if (z.classId === 'RUNNER' || z.aggroBehavior === 'aggressive') bonus += 6;
        if (z.isBoss) bonus += 8;
        if (dist < 14) bonus += 8;
        const score = bonus - dist;
        if (score > bestScore) {
          bestScore = score;
          bestTarget = z;
        }
      }
    }

    if (bestTarget && this.model.turretPivot) {
      const desiredWorldYaw = Math.atan2(
        -(bestTarget.position.x - this.position.x),
        -(bestTarget.position.z - this.position.z)
      );
      const desiredLocalYaw = desiredWorldYaw - this.hullYaw;
      const diff = Math.atan2(
        Math.sin(desiredLocalYaw - this.turretLocalYaw),
        Math.cos(desiredLocalYaw - this.turretLocalYaw)
      );
      this.turretLocalYaw += THREE.MathUtils.clamp(diff, -3.4 * dt, 3.4 * dt);
      this.model.turretPivot.rotation.y = this.turretLocalYaw;

      if (Math.abs(diff) < 0.35 && this.fireCooldown <= 0 && this.model.mgMuzzleTip) {
        this.fireCooldown = 0.095;
        this.model.root.updateMatrixWorld(true);
        this.model.mgMuzzleTip.getWorldPosition(this.muzzleWorldScratch);
        this.targetAimScratch.set(bestTarget.position.x, 0.72, bestTarget.position.z);
        const worldShotYaw = this.hullYaw + this.turretLocalYaw;
        projectileSystem.spawnTracer(
          this.muzzleWorldScratch,
          this.targetAimScratch,
          worldShotYaw,
          18,
          0.04
        );
        effectsPool.spawnMgMuzzleEffect(this.muzzleWorldScratch, worldShotYaw, true);
        audioManager?.playMgShot(true, 0.65);
      }
    } else if (this.model.turretPivot) {
      const diff = Math.atan2(Math.sin(-this.turretLocalYaw), Math.cos(-this.turretLocalYaw));
      this.turretLocalYaw += diff * Math.min(1, dt * 2.5);
      this.model.turretPivot.rotation.y = this.turretLocalYaw;
    }
  }

  private chooseSteerYaw(
    goalX: number,
    goalZ: number,
    colliders: readonly BoxCollider[],
    worldHalfBound: number,
    worldMinX: number,
    voxelChecker?: (x: number, z: number, radius: number) => boolean,
    worldPhysics?: WorldPhysicsManager,
    otherVehicles?: readonly DynamicVehicleCollider[]
  ): number {
    const dx = goalX - this.position.x;
    const dz = goalZ - this.position.z;
    const baseYaw = Math.atan2(-dx, -dz);
    const probeDist = Math.min(6.2, Math.max(3.2, Math.hypot(dx, dz) * 0.6));

    const isProbeClear = (yaw: number): boolean => {
      const px = this.position.x - Math.sin(yaw) * probeDist;
      const pz = this.position.z - Math.cos(yaw) * probeDist;
      if (px < worldMinX + 2.5 || px > worldHalfBound - 2.5 || Math.abs(pz) > worldHalfBound - 2.5) {
        return false;
      }
      if (!isPositionClearOfColliders(px, pz, 1.85, colliders, voxelChecker)) return false;
      if (worldPhysics && worldPhysics.isPointBlockedForVehicle(px, pz, 1.75)) return false;
      const pDx = px - this.playerObsScratch.x;
      const pDz = pz - this.playerObsScratch.z;
      if (pDx * pDx + pDz * pDz < 4.2 * 4.2) return false;
      if (otherVehicles) {
        for (let i = 0; i < otherVehicles.length; i++) {
          const ov = otherVehicles[i];
          if (ov.id === 'tigr_support' || ov.id === 'player') continue;
          const odx = px - ov.x;
          const odz = pz - ov.z;
          if (odx * odx + odz * odz < (ov.radius + 1.9) * (ov.radius + 1.9)) return false;
        }
      }
      return true;
    };

    if (isProbeClear(baseYaw)) return baseYaw;

    for (const off of [0.45, -0.45, 0.9, -0.9, 1.35, -1.35, 1.85, -1.85]) {
      const candidate = this.wrapAngle(baseYaw + off);
      if (isProbeClear(candidate)) {
        return candidate;
      }
    }
    return baseYaw;
  }

  private wrapAngle(a: number): number {
    if (!Number.isFinite(a)) return 0;
    const twoPi = Math.PI * 2;
    let angle = ((a + Math.PI) % twoPi + twoPi) % twoPi - Math.PI;
    if (angle <= -Math.PI) angle += twoPi;
    return angle;
  }

  public reset(): void {
    this.active = false;
    this.hp = TIGR_MAX_HP;
    this.speed = 0;
    this.prevSpeed = 0;
    this.reverseEscapeTimer = 0;
    this.wheelPhase = 0;
    this.steerAngle = 0;
    this.hullPitch = 0;
    this.hullPitchVel = 0;
    this.hullRoll = 0;
    this.hullRollVel = 0;
    this.hullHeave = 0;
    this.hullHeaveVel = 0;
    this.model.setSuspensionTilt(0, 0, 0);
    this.model.root.visible = false;
  }

  public dispose(): void {
    this.model.dispose();
  }
}
