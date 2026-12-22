import * as THREE from 'three';
import { AudioManager } from '../audio/AudioManager';
import { EffectsPool } from '../combat/EffectsPool';
import { ProjectileSystem } from '../combat/ProjectileSystem';
import { BoxCollider, ControlInputState, DynamicVehicleCollider, VehicleType } from '../core/types';
import { resolveCircleVsOrientedVehicle } from '../physics/VehicleCollisionUtil';
import { WorldPhysicsManager } from '../physics/WorldPhysicsManager';
import { ZombieEntity } from '../zombies/ZombieEntity';
import { hasLineOfSight } from '../zombies/ZombieNavigation';
import { Btr80MeshParts, buildProceduralBtr80Model } from './Btr80Model';
import { buildProceduralTankModel, TankMeshParts } from './TankModel';

interface VehicleSpec {
  maxHp: number;
  maxAmmo: number;
  reloadDuration: number;
  maxForwardSpeed: number;
  maxReverseSpeed: number;
  acceleration: number;
  deceleration: number;
  turnRate: number;
  turretTurnRate: number;
  tankRadius: number;
  baseBarrelZ: number;
  armorMitigation: number;
  isAutocannon: boolean;
  recoilShift: number;
}

const VEHICLE_SPECS: Record<VehicleType, VehicleSpec> = {
  btr80: {
    maxHp: 135,
    maxAmmo: 60,
    reloadDuration: 0.24,
    maxForwardSpeed: 16.2,
    maxReverseSpeed: 7.4,
    acceleration: 9.2,
    deceleration: 5.4,
    turnRate: 2.38,
    turretTurnRate: 7.2,
    tankRadius: 2.15,
    baseBarrelZ: -0.38,
    armorMitigation: 0.38,
    isAutocannon: true,
    recoilShift: 0.22
  },
  abrams: {
    maxHp: 160,
    maxAmmo: 30,
    reloadDuration: 2.6,
    maxForwardSpeed: 17.5,
    maxReverseSpeed: 9.0,
    acceleration: 29.0,
    deceleration: 22.0,
    turnRate: 2.35,
    turretTurnRate: 5.8,
    tankRadius: 2.35,
    baseBarrelZ: -1.5,
    armorMitigation: 0.5,
    isAutocannon: false,
    recoilShift: 0.56
  }
};

export class PlayerTank {
  public readonly root = new THREE.Group();
  private readonly abramsParts: TankMeshParts;
  private readonly btrParts: Btr80MeshParts;
  public parts: TankMeshParts;

  public vehicleType: VehicleType = 'btr80';
  public readonly position = new THREE.Vector3(0, 0, 2);
  private readonly spawnPosition = new THREE.Vector3(0, 0, 2);
  private spawnYaw = 0;

  public hullYaw = 0; // 0 faces -Z, -PI/2 faces +X (East)
  public turretWorldYaw = 0;
  public speed = 0;
  public hp = 135;
  public maxHp = 135;

  // Combat & Ammunition state
  public maxAmmo = 60;
  public ammo = 60;
  public reloadDuration = 0.24;
  public reloadTimer = 0;
  public isReloading = false;
  public autoMgEnabled = true;

  private maxForwardSpeed = 20.5;
  private maxReverseSpeed = 10.5;
  private acceleration = 34.0;
  private deceleration = 26.0;
  private turnRate = 2.95;
  private turretTurnRate = 7.2;
  public tankRadius = 2.15;
  private baseBarrelZ = -0.38;
  private armorMitigation = 0.38;
  private isAutocannon = true;
  private recoilShift = 0.22;

  private leftTrackPhase = 0;
  private rightTrackPhase = 0;
  private lastTracksLeftPhase = Number.NaN;
  private lastTracksRightPhase = Number.NaN;
  private aimDistance = 20;
  private recoilOffset = 0;
  private visualSteerRad = 0;

  // Recoil kickback & torsion-bar / wheel suspension spring-damper state
  private recoilVx = 0;
  private recoilVz = 0;
  private hullPitch = 0;
  private hullPitchVel = 0;
  private hullRoll = 0;
  private hullRollVel = 0;
  private hullHeave = 0;
  private hullHeaveVel = 0;
  private prevSpeed = 0;

  private damageFlashTimer = 0;
  private damageDisplayTimer = 0;
  public lastDamageTaken = 0;
  private mgCooldown = 0;
  private manualAimOverrideTimer = 0;

  // Scratch objects to avoid GC pressure in animation loop
  private readonly aimTargetWorld = new THREE.Vector3(0, 0.35, -20);
  private readonly autoTargetScratch = new THREE.Vector3();
  private readonly nextPos = new THREE.Vector3();
  private readonly muzzleWorldScratch = new THREE.Vector3();
  private readonly mgWorldScratch = new THREE.Vector3();
  private readonly pointerNdcScratch = new THREE.Vector2();
  private readonly vehicleProbeScratch = new THREE.Vector3();

  constructor() {
    this.abramsParts = buildProceduralTankModel();
    this.btrParts = buildProceduralBtr80Model();
    this.root.add(this.btrParts.root, this.abramsParts.root);
    this.parts = this.btrParts;
    this.applyVehicleSpec('btr80');
  }

  private currentWetness = 0;

  private applyVehicleSpec(type: VehicleType): void {
    this.vehicleType = type;
    const spec = VEHICLE_SPECS[type];
    this.maxHp = spec.maxHp;
    this.hp = spec.maxHp;
    this.maxAmmo = spec.maxAmmo;
    this.ammo = spec.maxAmmo;
    this.reloadDuration = spec.reloadDuration;
    this.maxForwardSpeed = spec.maxForwardSpeed;
    this.maxReverseSpeed = spec.maxReverseSpeed;
    this.acceleration = spec.acceleration;
    this.deceleration = spec.deceleration;
    this.turnRate = spec.turnRate;
    this.turretTurnRate = spec.turretTurnRate;
    this.tankRadius = spec.tankRadius;
    this.baseBarrelZ = spec.baseBarrelZ;
    this.armorMitigation = spec.armorMitigation;
    this.isAutocannon = spec.isAutocannon;
    this.recoilShift = spec.recoilShift;

    this.btrParts.root.visible = type === 'btr80';
    this.abramsParts.root.visible = type === 'abrams';
    this.parts = type === 'btr80' ? this.btrParts : this.abramsParts;
    this.parts.root.position.copy(this.position);
    this.parts.setWetSurface?.(this.currentWetness);
  }

  public setWetSurface(wetness: number): void {
    this.currentWetness = wetness;
    this.parts.setWetSurface?.(wetness);
  }

  public setVehicleType(type: VehicleType): void {
    if (this.vehicleType === type) return;
    this.applyVehicleSpec(type);
  }

  public setSpawnPosition(x: number, z: number, yaw = 0): void {
    this.spawnPosition.set(x, 0, z);
    this.spawnYaw = yaw;
  }

  public getRiderSeatWorldPositions(out: THREE.Vector3[]): number {
    if (this.vehicleType !== 'btr80') return 0;
    this.parts.root.updateMatrixWorld(true);
    const seats = this.btrParts.riderSeats;
    const count = Math.min(out.length, seats.length);
    for (let i = 0; i < count; i++) {
      out[i].copy(seats[i]);
      this.btrParts.hullGroup.localToWorld(out[i]);
    }
    return count;
  }

  public update(
    dt: number,
    input: ControlInputState,
    colliders: readonly BoxCollider[],
    worldHalfBound: number,
    raycaster: THREE.Raycaster,
    camera: THREE.Camera,
    cameraOrbitAngle: number,
    worldPhysics?: WorldPhysicsManager,
    effectsPool?: EffectsPool,
    worldMinX = -worldHalfBound,
    dynamicVehicles?: readonly DynamicVehicleCollider[]
  ): void {
    // 1. Intuitive & Simplified Hull Movement & Rotation (Keyboard or Left Virtual Joystick)
    let targetThrottle = input.throttle;
    let targetSteer = input.steer;

    if (input.hasJoystick) {
      const mag = Math.hypot(input.joyX, input.joyY);
      if (mag > 0.1) {
        const desiredScreenAngle = Math.atan2(input.joyX, -input.joyY);
        const worldDesiredYaw = cameraOrbitAngle - desiredScreenAngle;
        const yawDiff = this.wrapAngle(worldDesiredYaw - this.hullYaw);

        // Smooth responsive steering toward joystick direction; only reverse if almost full 180 back
        targetSteer = THREE.MathUtils.clamp(yawDiff * 2.35, -1, 1);
        const turnSlow = this.vehicleType === 'btr80' ? Math.max(0.45, Math.cos(yawDiff * 0.45)) : 1.0;
        targetThrottle = Math.abs(yawDiff) > 2.35 ? -0.58 * mag : mag * turnSlow;
      } else {
        targetThrottle = 0;
        targetSteer = 0;
      }
    }

    // Apply realistic armored momentum: progressive torque, engine braking & rolling inertia
    this.prevSpeed = this.speed;
    if (Math.abs(targetThrottle) > 0.04) {
      const opposingDrive = targetThrottle * this.speed < -0.15;
      const accelRate =
        this.vehicleType === 'btr80' && opposingDrive
          ? 16.5
          : this.acceleration;
      this.speed += targetThrottle * accelRate * dt;
    } else {
      const drop = this.deceleration * dt;
      if (Math.abs(this.speed) <= drop) {
        this.speed = 0;
      } else {
        this.speed -= Math.sign(this.speed) * drop;
      }
    }
    this.speed = THREE.MathUtils.clamp(this.speed, -this.maxReverseSpeed, this.maxForwardSpeed);

    // Apply hull yaw rotation (wheeled BTR-80A steers progressively with speed vs Abrams pivot turn)
    const prevHullYaw = this.hullYaw;
    if (Math.abs(targetSteer) > 0.03) {
      const reverseInvert = this.speed < -0.5 ? -1 : 1;
      const steerAuth =
        this.vehicleType === 'btr80'
          ? 0.28 + 0.72 * Math.min(1, Math.abs(this.speed) / 7.5)
          : 0.78 + 0.22 * (Math.abs(this.speed) / this.maxForwardSpeed);
      this.hullYaw = this.wrapAngle(
        this.hullYaw + targetSteer * this.turnRate * steerAuth * reverseInvert * dt
      );
    }
    const yawDelta = this.wrapAngle(this.hullYaw - prevHullYaw);

    if (this.vehicleType === 'btr80') {
      const desiredWheelSteer = THREE.MathUtils.clamp(targetSteer * 0.34, -0.34, 0.34);
      this.visualSteerRad = THREE.MathUtils.lerp(this.visualSteerRad, desiredWheelSteer, 1 - Math.exp(-14 * dt));
      this.btrParts.setSteerAngle(this.visualSteerRad);
    }

    // Move along hull forward (-Z rotated by hullYaw around Y) + recoil kickback
    const fwdX = -Math.sin(this.hullYaw);
    const fwdZ = -Math.cos(this.hullYaw);

    this.nextPos.set(
      this.position.x + (fwdX * this.speed + this.recoilVx) * dt,
      0,
      this.position.z + (fwdZ * this.speed + this.recoilVz) * dt
    );

    const recoilDecay = Math.exp(-8.5 * dt);
    this.recoilVx *= recoilDecay;
    this.recoilVz *= recoilDecay;
    if (Math.abs(this.recoilVx) < 0.002) this.recoilVx = 0;
    if (Math.abs(this.recoilVz) < 0.002) this.recoilVz = 0;

    // Arena clamp, static obstacles & Teardown world physics
    this.nextPos.x = THREE.MathUtils.clamp(this.nextPos.x, worldMinX, worldHalfBound);
    this.nextPos.z = THREE.MathUtils.clamp(this.nextPos.z, -worldHalfBound, worldHalfBound);
    this.resolveCollisions(this.nextPos, colliders);

    if (worldPhysics && effectsPool) {
      const physRes = worldPhysics.interactWithTank(
        this.nextPos,
        this.tankRadius,
        fwdX * this.speed + this.recoilVx,
        fwdZ * this.speed + this.recoilVz,
        this.speed,
        effectsPool,
        (intensity) => this.applySuspensionBump(intensity),
        dt
      );
      if (physRes.blockedByBuilding) {
        this.speed *= 0.85;
      } else if (physRes.speedMultiplier < 1) {
        this.speed *= physRes.speedMultiplier;
      }
      this.nextPos.x = THREE.MathUtils.clamp(this.nextPos.x, worldMinX, worldHalfBound);
      this.nextPos.z = THREE.MathUtils.clamp(this.nextPos.z, -worldHalfBound, worldHalfBound);
    }

    if (dynamicVehicles && dynamicVehicles.length > 0) {
      let bumpedOther = false;
      const hullHalfOff = this.vehicleType === 'btr80' ? 1.85 : 1.7;
      const hullSphereR = this.vehicleType === 'btr80' ? 1.48 : 1.75;
      for (let v = 0; v < dynamicVehicles.length; v++) {
        const veh = dynamicVehicles[v];
        if (veh.id === 'player') continue;
        for (const endSign of [-1, 0, 1]) {
          const off = endSign * hullHalfOff;
          this.vehicleProbeScratch.set(
            this.nextPos.x + fwdX * off,
            0,
            this.nextPos.z + fwdZ * off
          );
          const ox = this.vehicleProbeScratch.x;
          const oz = this.vehicleProbeScratch.z;
          if (resolveCircleVsOrientedVehicle(this.vehicleProbeScratch, hullSphereR, veh, 0.08)) {
            this.nextPos.x += this.vehicleProbeScratch.x - ox;
            this.nextPos.z += this.vehicleProbeScratch.z - oz;
            bumpedOther = true;
          }
        }
      }
      if (bumpedOther) {
        this.speed *= 0.72;
        this.applySuspensionBump(0.28);
        this.nextPos.x = THREE.MathUtils.clamp(this.nextPos.x, worldMinX, worldHalfBound);
        this.nextPos.z = THREE.MathUtils.clamp(this.nextPos.z, -worldHalfBound, worldHalfBound);
      }
    }

    this.position.copy(this.nextPos);
    this.parts.root.position.copy(this.position);
    this.parts.hullGroup.rotation.y = this.hullYaw;

    // Spin left/right tracks or 8x8 wheels
    const forwardDelta = this.speed * dt;
    const turnTrackDelta = yawDelta * 1.45;
    this.leftTrackPhase += forwardDelta - turnTrackDelta;
    this.rightTrackPhase += forwardDelta + turnTrackDelta;
    if (
      this.leftTrackPhase !== this.lastTracksLeftPhase ||
      this.rightTrackPhase !== this.lastTracksRightPhase
    ) {
      this.parts.updateTracks(this.leftTrackPhase, this.rightTrackPhase);
      this.lastTracksLeftPhase = this.leftTrackPhase;
      this.lastTracksRightPhase = this.rightTrackPhase;
    }

    // 2. Suspension Physics
    const accel = (this.speed - this.prevSpeed) / dt;
    const hullLocalPitchTarget = THREE.MathUtils.clamp(accel * 0.0018, -0.042, 0.042);
    const turnCentrifugal = this.speed * (yawDelta / dt);
    const hullLocalRollTarget = THREE.MathUtils.clamp(-turnCentrifugal * 0.0022, -0.055, 0.055);

    const cosYaw = Math.cos(this.hullYaw);
    const sinYaw = Math.sin(this.hullYaw);
    const targetPitch = hullLocalPitchTarget * cosYaw + hullLocalRollTarget * sinYaw;
    const targetRoll = -hullLocalPitchTarget * sinYaw + hullLocalRollTarget * cosYaw;

    const springK = 44.0;
    const damperC = 7.4;
    this.hullPitchVel += ((targetPitch - this.hullPitch) * springK - this.hullPitchVel * damperC) * dt;
    this.hullRollVel += ((targetRoll - this.hullRoll) * springK - this.hullRollVel * damperC) * dt;
    this.hullHeaveVel += ((-this.hullHeave) * 56.0 - this.hullHeaveVel * 9.2) * dt;

    this.hullPitch = THREE.MathUtils.clamp(this.hullPitch + this.hullPitchVel * dt, -0.15, 0.15);
    this.hullRoll = THREE.MathUtils.clamp(this.hullRoll + this.hullRollVel * dt, -0.15, 0.15);
    this.hullHeave = THREE.MathUtils.clamp(this.hullHeave + this.hullHeaveVel * dt, -0.16, 0.12);

    this.parts.suspensionGroup.rotation.x = this.hullPitch;
    this.parts.suspensionGroup.rotation.z = this.hullRoll;
    this.parts.suspensionGroup.position.y = this.hullHeave;

    // 3. Turret & Barrel Aiming
    if (this.manualAimOverrideTimer > 0) {
      this.manualAimOverrideTimer = Math.max(0, this.manualAimOverrideTimer - dt);
    }

    if (input.hasMouseAim) {
      this.manualAimOverrideTimer = 1.6;
      this.pointerNdcScratch.set(input.pointerNdcX, input.pointerNdcY);
      raycaster.setFromCamera(this.pointerNdcScratch, camera);
      const ray = raycaster.ray;
      if (Math.abs(ray.direction.y) > 0.001) {
        const t = (0.35 - ray.origin.y) / ray.direction.y;
        if (t > 0) {
          this.aimTargetWorld.copy(ray.origin).addScaledVector(ray.direction, t);
          const dx = this.aimTargetWorld.x - this.position.x;
          const dz = this.aimTargetWorld.z - this.position.z;
          const dist = Math.hypot(dx, dz);
          this.aimDistance = THREE.MathUtils.clamp(dist, 5.5, 58);

          if (dist > 1.2) {
            const desiredWorldYaw = Math.atan2(-dx, -dz);
            const diff = this.wrapAngle(desiredWorldYaw - this.turretWorldYaw);
            const maxStep = this.turretTurnRate * dt;
            this.turretWorldYaw = this.wrapAngle(
              this.turretWorldYaw + THREE.MathUtils.clamp(diff, -maxStep, maxStep)
            );
          }
        }
      }
    } else {
      if (Math.abs(input.turretButtonDir) > 0.001) {
        this.manualAimOverrideTimer = 1.6;
        this.turretWorldYaw = this.wrapAngle(
          this.turretWorldYaw + input.turretButtonDir * 2.55 * dt
        );
      }
      if (Math.abs(input.turretDeltaYaw) > 0.0001) {
        this.manualAimOverrideTimer = 1.6;
        this.turretWorldYaw = this.wrapAngle(this.turretWorldYaw + input.turretDeltaYaw);
      }
      if (Math.abs(input.turretDeltaRange) > 0.0001) {
        this.manualAimOverrideTimer = 1.6;
        this.aimDistance = THREE.MathUtils.clamp(this.aimDistance + input.turretDeltaRange, 6.5, 44);
      }
      const aimFwdX = -Math.sin(this.turretWorldYaw);
      const aimFwdZ = -Math.cos(this.turretWorldYaw);
      this.aimTargetWorld.set(
        this.position.x + aimFwdX * this.aimDistance,
        0.35,
        this.position.z + aimFwdZ * this.aimDistance
      );
    }

    this.parts.turretPivot.rotation.y = this.turretWorldYaw;

    const barrelHeight = this.vehicleType === 'btr80' ? 2.2 : 1.78;
    const targetDeltaY = this.aimTargetWorld.y - barrelHeight;
    const effectiveRange = Math.max(5.5, this.aimDistance);
    const desiredPitch = THREE.MathUtils.clamp(Math.atan2(targetDeltaY, effectiveRange), -0.18, 0.1);
    this.parts.barrelPivot.rotation.x = THREE.MathUtils.lerp(
      this.parts.barrelPivot.rotation.x,
      desiredPitch,
      1 - Math.exp(-12 * dt)
    );

    if (this.recoilOffset > 0) {
      this.recoilOffset = Math.max(0, this.recoilOffset - dt * 1.95);
    }
    this.parts.barrelPivot.position.z = this.baseBarrelZ + this.recoilOffset;

    if (this.damageFlashTimer > 0) {
      this.damageFlashTimer = Math.max(0, this.damageFlashTimer - dt);
      this.parts.setDamageFlash(this.damageFlashTimer > 0);
    }
    if (this.damageDisplayTimer > 0) {
      this.damageDisplayTimer = Math.max(0, this.damageDisplayTimer - dt);
      if (this.damageDisplayTimer <= 0) {
        this.lastDamageTaken = 0;
      }
    }
  }

  public applyDamage(rawDamage: number): number {
    if (rawDamage <= 0 || this.hp <= 0) return 0;
    const mitigated = Math.max(1, Math.round(rawDamage * (1 - this.armorMitigation)));
    this.hp = Math.max(0, this.hp - mitigated);
    this.lastDamageTaken = mitigated;
    this.damageFlashTimer = 0.22;
    this.damageDisplayTimer = 2.2;
    this.parts.setDamageFlash(true);
    return mitigated;
  }

  public isDamageFlashing(): boolean {
    return this.damageFlashTimer > 0;
  }

  public applySuspensionBump(intensity: number): void {
    const s = THREE.MathUtils.clamp(intensity, 0.1, 1.2);
    this.hullHeaveVel -= 0.55 * s;
    this.hullPitchVel += Math.cos(this.hullYaw) * 0.58 * s;
    this.hullRollVel += (Math.sin(this.hullYaw) * 0.5 + (Math.random() - 0.5) * 0.65) * s;
  }

  public getVelocityX(): number {
    return -Math.sin(this.hullYaw) * this.speed + this.recoilVx;
  }

  public getVelocityZ(): number {
    return -Math.cos(this.hullYaw) * this.speed + this.recoilVz;
  }

  public repairArmor(): void {
    this.hp = this.maxHp;
    this.lastDamageTaken = 0;
    this.damageFlashTimer = 0;
    this.damageDisplayTimer = 0;
    this.parts.setDamageFlash(false);
  }

  public syncVisualTransform(): void {
    this.parts.root.position.copy(this.position);
    this.parts.hullGroup.rotation.y = this.hullYaw;
  }

  public resetForNewRun(): void {
    this.position.copy(this.spawnPosition);
    this.hullYaw = this.spawnYaw;
    this.turretWorldYaw = this.spawnYaw;
    this.speed = 0;
    this.hp = this.maxHp;
    this.ammo = this.maxAmmo;
    this.isReloading = false;
    this.reloadTimer = 0;
    this.aimDistance = 20;
    this.recoilOffset = 0;
    this.visualSteerRad = 0;
    this.damageFlashTimer = 0;
    this.damageDisplayTimer = 0;
    this.lastDamageTaken = 0;
    this.mgCooldown = 0;
    this.manualAimOverrideTimer = 0;
    this.leftTrackPhase = 0;
    this.rightTrackPhase = 0;
    this.lastTracksLeftPhase = 0;
    this.lastTracksRightPhase = 0;
    this.recoilVx = 0;
    this.recoilVz = 0;
    this.hullPitch = 0;
    this.hullPitchVel = 0;
    this.hullRoll = 0;
    this.hullRollVel = 0;
    this.hullHeave = 0;
    this.hullHeaveVel = 0;
    this.prevSpeed = 0;

    for (const p of [this.btrParts, this.abramsParts]) {
      p.root.position.copy(this.position);
      p.suspensionGroup.rotation.set(0, 0, 0);
      p.suspensionGroup.position.set(0, 0, 0);
      p.hullGroup.rotation.y = this.hullYaw;
      p.turretPivot.rotation.y = this.turretWorldYaw;
      p.barrelPivot.rotation.x = 0;
      p.updateTracks(0, 0);
      p.setDamageFlash(false);
    }
    this.btrParts.setSteerAngle(0);
    this.parts.barrelPivot.position.z = this.baseBarrelZ;
  }

  public updateWeapon(
    dt: number,
    fireRequested: boolean,
    projectileSystem: ProjectileSystem,
    effectsPool: EffectsPool,
    audioManager: AudioManager,
    onShotShake: (intensity: number) => void,
    onWeaponFired?: (pos: THREE.Vector3) => void,
    mgFireHeld = false,
    zombies?: readonly ZombieEntity[],
    colliders?: readonly BoxCollider[],
    voxelChecker?: (x: number, z: number, radius: number) => boolean
  ): void {
    // Reload timer progression
    if (this.isReloading) {
      this.reloadTimer -= dt;
      if (this.reloadTimer <= 0) {
        this.reloadTimer = 0;
        this.isReloading = false;
        if (!this.isAutocannon) {
          audioManager.playReloadComplete();
        }
      }
    }

    if (this.mgCooldown > 0) {
      this.mgCooldown = Math.max(0, this.mgCooldown - dt);
    }

    let matrixSynced = false;

    // Automatic Hostile Acquisition for Coaxial / Roof Machine Gun (BTR-80 PKT & Abrams .50 cal)
    let autoTarget: ZombieEntity | null = null;
    if (this.autoMgEnabled && zombies && zombies.length > 0) {
      let bestScore = Infinity;
      const maxRangeSq = 36 * 36;
      for (let i = 0; i < zombies.length; i++) {
        const z = zombies[i];
        if (!z.activeInWorld || !z.alive) continue;
        const dx = z.position.x - this.position.x;
        const dz = z.position.z - this.position.z;
        const dSq = dx * dx + dz * dz;
        if (dSq > maxRangeSq) continue;
        if (
          colliders &&
          !hasLineOfSight(this.position.x, this.position.z, z.position.x, z.position.z, colliders, voxelChecker)
        ) {
          continue;
        }
        const priorityBias = z.isBoss ? 0.55 : 1.0;
        const score = dSq * priorityBias;
        if (score < bestScore) {
          bestScore = score;
          autoTarget = z;
        }
      }
    }

    // Slew turret smoothly toward closest threat when player isn't actively manual-aiming
    if (autoTarget && this.manualAimOverrideTimer <= 0) {
      const dx = autoTarget.position.x - this.position.x;
      const dz = autoTarget.position.z - this.position.z;
      const dist = Math.hypot(dx, dz);
      if (dist > 0.8) {
        const desiredYaw = Math.atan2(-dx, -dz);
        const diff = this.wrapAngle(desiredYaw - this.turretWorldYaw);
        const maxStep = this.turretTurnRate * 0.9 * dt;
        this.turretWorldYaw = this.wrapAngle(
          this.turretWorldYaw + THREE.MathUtils.clamp(diff, -maxStep, maxStep)
        );
        this.parts.turretPivot.rotation.y = this.turretWorldYaw;
        this.aimDistance = THREE.MathUtils.clamp(dist, 5.5, 42);
        this.aimTargetWorld.set(autoTarget.position.x, 0.35, autoTarget.position.z);
      }
    }

    const wantAutoMgFire = autoTarget !== null;
    if ((mgFireHeld || wantAutoMgFire) && this.mgCooldown <= 0) {
      this.mgCooldown = mgFireHeld ? 0.085 : 0.115;
      this.parts.root.updateMatrixWorld(true);
      matrixSynced = true;
      this.parts.mgMuzzleTip.getWorldPosition(this.mgWorldScratch);
      let mgYaw = this.turretWorldYaw;
      if (autoTarget && !mgFireHeld) {
        this.autoTargetScratch.set(autoTarget.position.x, 0.65, autoTarget.position.z);
        mgYaw = Math.atan2(
          -(autoTarget.position.x - this.mgWorldScratch.x),
          -(autoTarget.position.z - this.mgWorldScratch.z)
        );
        projectileSystem.spawnTracer(this.mgWorldScratch, this.autoTargetScratch, mgYaw, 17, 0.04);
      } else {
        projectileSystem.spawnTracer(this.mgWorldScratch, this.aimTargetWorld, this.turretWorldYaw, 18, 0.055);
      }
      effectsPool.spawnMgMuzzleEffect(this.mgWorldScratch, mgYaw, !this.isAutocannon);
      audioManager.playMgShot(false, 0.85);
      onWeaponFired?.(this.position);
    }

    if (!fireRequested) return;

    if (this.ammo <= 0) {
      audioManager.playEmptyClick();
      return;
    }

    if (this.isReloading) {
      return;
    }

    if (!matrixSynced) {
      this.parts.root.updateMatrixWorld(true);
    }
    this.parts.muzzleTip.getWorldPosition(this.muzzleWorldScratch);

    projectileSystem.spawnShell(
      this.muzzleWorldScratch,
      this.aimTargetWorld,
      this.turretWorldYaw,
      this.isAutocannon
    );

    effectsPool.spawnMuzzleBlast(this.muzzleWorldScratch, this.turretWorldYaw);
    this.recoilOffset = this.recoilShift;
    this.parts.barrelPivot.position.z = this.baseBarrelZ + this.recoilOffset;

    const recoilFactor = this.isAutocannon ? 0.42 : 1.0;
    this.recoilVx += Math.sin(this.turretWorldYaw) * 4.2 * recoilFactor;
    this.recoilVz += Math.cos(this.turretWorldYaw) * 4.2 * recoilFactor;
    this.hullPitchVel += Math.cos(this.turretWorldYaw) * 1.35 * recoilFactor;
    this.hullRollVel += -Math.sin(this.turretWorldYaw) * 1.35 * recoilFactor;
    this.hullHeaveVel -= 0.78 * recoilFactor;

    audioManager.playCannonFire(this.isAutocannon);
    audioManager.playProjectileFly();
    onShotShake(this.isAutocannon ? 0.16 : 0.36);
    onWeaponFired?.(this.position);

    this.ammo--;
    if (this.ammo > 0) {
      this.isReloading = true;
      this.reloadTimer = this.reloadDuration;
      if (!this.isAutocannon) {
        audioManager.playReloadStart();
      }
    }
  }

  public getReloadProgress(): number {
    if (!this.isReloading) return 1;
    return THREE.MathUtils.clamp(1 - this.reloadTimer / this.reloadDuration, 0, 1);
  }

  public getAimGroundPoint(out: THREE.Vector3): THREE.Vector3 {
    const aimFwdX = -Math.sin(this.turretWorldYaw);
    const aimFwdZ = -Math.cos(this.turretWorldYaw);
    return out.set(
      this.position.x + aimFwdX * this.aimDistance,
      0.35,
      this.position.z + aimFwdZ * this.aimDistance
    );
  }

  public getExhaustWorldPosition(out: THREE.Vector3): boolean {
    if (this.vehicleType === 'btr80') {
      out.set(1.18, 1.52, 2.7);
    } else {
      out.set(0, 1.08, 2.88);
    }
    this.parts.hullGroup.localToWorld(out);
    return true;
  }

  private resolveCollisions(pos: THREE.Vector3, colliders: readonly BoxCollider[]): void {
    const r = this.tankRadius;
    const rSq = r * r;
    for (let i = 0; i < colliders.length; i++) {
      const c = colliders[i];
      if (c.active === false) continue;
      const closestX = Math.max(c.minX, Math.min(pos.x, c.maxX));
      const closestZ = Math.max(c.minZ, Math.min(pos.z, c.maxZ));
      const dx = pos.x - closestX;
      const dz = pos.z - closestZ;
      const distSq = dx * dx + dz * dz;
      if (distSq < rSq && distSq > 0.00001) {
        const dist = Math.sqrt(distSq);
        const overlap = r - dist;
        pos.x += (dx / dist) * overlap;
        pos.z += (dz / dist) * overlap;
        this.speed *= 0.85;
      }
    }
  }

  private wrapAngle(a: number): number {
    if (!Number.isFinite(a)) return 0;
    const twoPi = Math.PI * 2;
    let angle = ((a + Math.PI) % twoPi + twoPi) % twoPi - Math.PI;
    if (angle <= -Math.PI) angle += twoPi;
    return angle;
  }

  public dispose(): void {
    for (const p of [this.abramsParts, this.btrParts]) {
      for (const g of p.disposables.geometries) g.dispose();
      for (const m of p.disposables.materials) m.dispose();
      for (const t of p.disposables.textures) t.dispose();
    }
  }
}
