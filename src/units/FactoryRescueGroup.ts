import * as THREE from 'three';
import { EffectsPool } from '../combat/EffectsPool';
import { BoxCollider, DynamicVehicleCollider } from '../core/types';
import {
  resolveCircleVsOrientedVehicle,
  resolveHullEndSpheresVsBoxColliders
} from '../physics/VehicleCollisionUtil';
import { WorldPhysicsManager } from '../physics/WorldPhysicsManager';
import { buildProceduralTigrModel, ProceduralTigrModel } from '../vehicles/TigrModel';
import { ZombieManager } from '../zombies/ZombieManager';
import { ZombieEntity } from '../zombies/ZombieEntity';
import { isPositionClearOfColliders } from '../zombies/ZombieNavigation';
import { ZombieClassId } from '../zombies/ZombieTypes';

interface DirectorUnit {
  root: THREE.Group;
  leftLeg: THREE.Group;
  rightLeg: THREE.Group;
  leftArm: THREE.Group;
  rightArm: THREE.Group;
  homePos: THREE.Vector3;
  pos: THREE.Vector3;
  yaw: number;
  boarded: boolean;
  boardDelay: number;
  animPhase: number;
}

const EVAC_WAYPOINTS: ReadonlyArray<[number, number]> = [
  [-61, -100],
  [-61, -73],
  [-61, -56],
  [-128, -56]
];

/**
 * Factory Leadership Rescue objective in Northern Miass ("УРАЛ" plant courtyard, x=-24, z=-101):
 * - Activates after ALPHA-MUTANT defeat and before outpost construction.
 * - Spawns mutant defenders across the river bridges and factory courtyard.
 * - Once the player reaches the factory courtyard and thins nearby threats, 4 Ural factory directors
 *   board an armored GAZ-2330 "Тигр" vehicle with full wall/wreck/player collision & 4x4 suspension physics.
 */
export class FactoryRescueGroup {
  public readonly group = new THREE.Group();

  private readonly evacTigr: ProceduralTigrModel;
  private readonly directors: DirectorUnit[] = [];
  private readonly geometries: THREE.BufferGeometry[] = [];
  private readonly materials: THREE.Material[] = [];

  private active = false;
  private boardingStarted = false;
  private evacDriving = false;
  private completed = false;
  private rescueTimer = 0;
  private boardedCount = 0;
  private waypointIndex = 0;
  private wheelPhase = 0;
  private steerAngle = 0;
  private evacSpeed = 0;
  private exhaustAccum = 0;
  private dustAccum = 0;

  private hullPitch = 0;
  private hullRoll = 0;
  private hullHeave = 0;
  private hullHeaveVel = 0;

  private readonly evacPos = new THREE.Vector3(-32, 0, -100.5);
  private evacYaw = Math.PI * 0.5; // facing West (-X)
  private readonly courtyardCenter = new THREE.Vector3(-24, 0, -101);
  private readonly exhaustWorldScratch = new THREE.Vector3();
  private readonly candScratch = new THREE.Vector3();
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
  private readonly evacObsScratch: DynamicVehicleCollider = {
    id: 'evac_tigr',
    x: -32,
    z: -100.5,
    yaw: Math.PI * 0.5,
    halfW: 1.16,
    halfL: 2.48,
    radius: 2.25,
    vx: 0,
    vz: 0,
    speed: 0,
    mass: 6.2,
    isMoving: false
  };

  constructor() {
    this.evacTigr = buildProceduralTigrModel('commander_comms');
    this.evacTigr.root.visible = false;
    this.group.add(this.evacTigr.root);

    const trackGeo = <T extends THREE.BufferGeometry>(g: T): T => {
      this.geometries.push(g);
      return g;
    };
    const trackMat = <T extends THREE.Material>(m: T): T => {
      this.materials.push(m);
      return m;
    };

    const suitPalette = [0x263238, 0x37474f, 0x2c384a, 0x3b3532];
    const pantsMat = trackMat(new THREE.MeshStandardMaterial({ color: 0x1b2226, roughness: 0.88 }));
    const skinMat = trackMat(new THREE.MeshStandardMaterial({ color: 0xdab08e, roughness: 0.85 }));
    const helmetMat = trackMat(new THREE.MeshStandardMaterial({ color: 0xf4f6f8, roughness: 0.5 }));
    const briefcaseMat = trackMat(new THREE.MeshStandardMaterial({ color: 0x4e342e, roughness: 0.72 }));

    const torsoGeo = trackGeo(new THREE.BoxGeometry(0.42, 0.58, 0.25));
    const headGeo = trackGeo(new THREE.BoxGeometry(0.3, 0.3, 0.3));
    const hardhatGeo = trackGeo(new THREE.BoxGeometry(0.35, 0.14, 0.36));
    const legGeo = trackGeo(new THREE.BoxGeometry(0.16, 0.56, 0.17));
    const armGeo = trackGeo(new THREE.BoxGeometry(0.13, 0.46, 0.13));
    const caseGeo = trackGeo(new THREE.BoxGeometry(0.08, 0.28, 0.36));

    const offsets: ReadonlyArray<[number, number]> = [
      [-1.8, -1.6],
      [-0.4, -2.0],
      [1.2, -1.7],
      [2.5, -1.2]
    ];

    for (let i = 0; i < offsets.length; i++) {
      const coatMat = trackMat(
        new THREE.MeshStandardMaterial({ color: suitPalette[i % suitPalette.length], roughness: 0.84 })
      );
      const root = new THREE.Group();
      root.visible = false;

      const bodyPivot = new THREE.Group();
      bodyPivot.position.set(0, 0.56, 0);
      root.add(bodyPivot);

      const torso = new THREE.Mesh(torsoGeo, coatMat);
      torso.position.set(0, 0.28, 0);
      torso.castShadow = true;
      bodyPivot.add(torso);

      const head = new THREE.Mesh(headGeo, skinMat);
      head.position.set(0, 0.72, 0);
      const hardhat = new THREE.Mesh(hardhatGeo, helmetMat);
      hardhat.position.set(0, 0.9, 0);
      bodyPivot.add(head, hardhat);

      const leftArm = new THREE.Group();
      leftArm.position.set(-0.28, 0.48, 0);
      const lArmMesh = new THREE.Mesh(armGeo, coatMat);
      lArmMesh.position.set(0, -0.21, 0);
      leftArm.add(lArmMesh);
      bodyPivot.add(leftArm);

      const rightArm = new THREE.Group();
      rightArm.position.set(0.28, 0.48, 0);
      const rArmMesh = new THREE.Mesh(armGeo, coatMat);
      rArmMesh.position.set(0, -0.21, 0);
      rightArm.add(rArmMesh);
      if (i % 2 === 0) {
        const briefcase = new THREE.Mesh(caseGeo, briefcaseMat);
        briefcase.position.set(0.05, -0.42, 0);
        rightArm.add(briefcase);
      }
      bodyPivot.add(rightArm);

      const leftLeg = new THREE.Group();
      leftLeg.position.set(-0.1, 0, 0);
      const lLegMesh = new THREE.Mesh(legGeo, pantsMat);
      lLegMesh.position.set(0, -0.28, 0);
      leftLeg.add(lLegMesh);
      bodyPivot.add(leftLeg);

      const rightLeg = new THREE.Group();
      rightLeg.position.set(0.1, 0, 0);
      const rLegMesh = new THREE.Mesh(legGeo, pantsMat);
      rLegMesh.position.set(0, -0.28, 0);
      rightLeg.add(rLegMesh);
      bodyPivot.add(rightLeg);

      const homePos = new THREE.Vector3(
        this.courtyardCenter.x + offsets[i][0],
        0,
        this.courtyardCenter.z + offsets[i][1]
      );
      root.position.copy(homePos);
      this.group.add(root);

      this.directors.push({
        root,
        leftLeg,
        rightLeg,
        leftArm,
        rightArm,
        homePos,
        pos: homePos.clone(),
        yaw: 0,
        boarded: false,
        boardDelay: i * 0.45,
        animPhase: i * 1.25
      });
    }
  }

  public activate(
    zombieManager: ZombieManager,
    playerPos: THREE.Vector3,
    worldPhysics: WorldPhysicsManager,
    colliders: readonly BoxCollider[]
  ): void {
    this.active = true;
    this.boardingStarted = false;
    this.evacDriving = false;
    this.completed = false;
    this.rescueTimer = 0;
    this.boardedCount = 0;
    this.waypointIndex = 0;
    this.wheelPhase = 0;
    this.steerAngle = 0;
    this.evacSpeed = 0;
    this.exhaustAccum = 0;
    this.dustAccum = 0;
    this.hullPitch = 0;
    this.hullRoll = 0;
    this.hullHeave = 0;
    this.hullHeaveVel = 0;

    this.evacPos.set(-32, 0, -100.5);
    this.evacYaw = Math.PI * 0.5;
    this.evacTigr.root.position.copy(this.evacPos);
    this.evacTigr.root.rotation.set(0, this.evacYaw, 0);
    this.evacTigr.setSuspensionTilt(0, 0, 0);
    this.evacTigr.setWheelPhase(0, 0);
    this.evacTigr.root.visible = true;

    for (const d of this.directors) {
      d.boarded = false;
      d.pos.copy(d.homePos);
      d.root.position.copy(d.homePos);
      d.root.rotation.set(0, 0, 0);
      d.leftLeg.rotation.x = 0;
      d.rightLeg.rotation.x = 0;
      d.leftArm.rotation.x = 0;
      d.rightArm.rotation.x = 0;
      d.root.visible = true;
    }

    const checker = (x: number, z: number, r: number): boolean =>
      worldPhysics.isPointBlockedForZombie(x, z, r);
    const waveSpots: ReadonlyArray<[number, number, ZombieClassId, 'aggressive' | 'slow']> = [
      [-61, -66, 'SOLDIER', 'aggressive'],
      [-61, -74, 'ARMORED', 'slow'],
      [-61, -82, 'RUNNER', 'aggressive'],
      [-61, -93, 'BRUTE', 'aggressive'],
      [-55, -96, 'POLICE', 'aggressive'],
      [-48, -99, 'RUNNER', 'aggressive'],
      [-38, -97, 'SOLDIER', 'aggressive'],
      [-30, -96, 'CIVILIAN', 'slow'],
      [-22, -96, 'RUNNER', 'aggressive'],
      [-15, -97, 'ARMORED', 'slow'],
      [-10, -102, 'SOLDIER', 'aggressive'],
      [6, -98, 'RUNNER', 'aggressive'],
      [18, -99, 'CIVILIAN', 'slow'],
      [34, -98, 'POLICE', 'slow'],
      [54, -95, 'SOLDIER', 'aggressive'],
      [61, -76, 'RUNNER', 'aggressive'],
      [-44, -62, 'CIVILIAN', 'slow'],
      [-28, -62, 'RUNNER', 'aggressive'],
      [-34, -103, 'POLICE', 'aggressive'],
      [-18, -102, 'SOLDIER', 'aggressive'],
      [-24, -98, 'RUNNER', 'aggressive'],
      [-50, -102, 'CIVILIAN', 'slow'],
      [-62, -99, 'RUNNER', 'aggressive'],
      [-2, -96, 'CIVILIAN', 'slow'],
      [26, -102, 'SOLDIER', 'slow'],
      [-12, -95, 'BRUTE', 'aggressive']
    ];

    for (let i = 0; i < waveSpots.length; i++) {
      const [wx, wz, cls, beh] = waveSpots[i];
      let sx = wx;
      let sz = wz;
      if (!isPositionClearOfColliders(sx, sz, 0.75, colliders, checker)) {
        sx = -24 + Math.cos(i * 1.4) * 6;
        sz = -97.5;
      }
      zombieManager.spawnCustomZombie(sx, sz, playerPos, cls, true, worldPhysics, beh);
    }
  }

  public isActive(): boolean {
    return this.active;
  }

  public isRescueFinished(): boolean {
    return this.completed;
  }

  public getBoardedCount(): number {
    return this.boardedCount;
  }

  public getTotalDirectors(): number {
    return this.directors.length;
  }

  public getColliderDescriptor(): DynamicVehicleCollider | null {
    if (!this.active || !this.evacTigr.root.visible) return null;
    this.evacObsScratch.x = this.evacPos.x;
    this.evacObsScratch.z = this.evacPos.z;
    this.evacObsScratch.yaw = this.evacYaw;
    this.evacObsScratch.vx = -Math.sin(this.evacYaw) * this.evacSpeed;
    this.evacObsScratch.vz = -Math.cos(this.evacYaw) * this.evacSpeed;
    this.evacObsScratch.speed = this.evacSpeed;
    this.evacObsScratch.isMoving = this.evacDriving && this.evacSpeed >= 1.5;
    return this.evacObsScratch;
  }

  public update(
    dt: number,
    elapsedSec: number,
    windStrength: number,
    colliders: readonly BoxCollider[],
    zombies: readonly ZombieEntity[],
    playerPos: THREE.Vector3,
    playerRadius: number,
    effectsPool?: EffectsPool,
    worldPhysics?: WorldPhysicsManager,
    playerYaw = 0
  ): void {
    if (!this.active || this.completed) return;

    this.evacTigr.setAntennaSway(elapsedSec, this.evacDriving ? this.evacSpeed : 0, windStrength);

    // Exhaust plume while evac Tigr idles or drives out
    this.exhaustAccum += dt;
    const exhaustStep = this.evacDriving ? 0.14 : 0.34;
    if (effectsPool && this.evacTigr.root.visible && this.exhaustAccum >= exhaustStep) {
      this.exhaustAccum = 0;
      this.evacTigr.root.updateMatrixWorld(true);
      this.evacTigr.exhaustTip.getWorldPosition(this.exhaustWorldScratch);
      effectsPool.spawnExhaustSmoke(
        this.exhaustWorldScratch,
        Math.sin(this.evacYaw),
        Math.cos(this.evacYaw),
        this.evacDriving ? 0.85 : 0.25
      );
    }

    let courtyardThreats = 0;
    for (let i = 0; i < zombies.length; i++) {
      const z = zombies[i];
      if (!z.activeInWorld || !z.alive) continue;
      const dx = z.position.x - this.courtyardCenter.x;
      const dz = z.position.z - this.courtyardCenter.z;
      if (dx * dx + dz * dz < 28 * 28) {
        courtyardThreats++;
      }
    }

    const playerDistToCourtyard = Math.hypot(
      playerPos.x - this.courtyardCenter.x,
      playerPos.z - this.courtyardCenter.z
    );

    if (!this.boardingStarted) {
      for (const d of this.directors) {
        const pdx = playerPos.x - d.pos.x;
        const pdz = playerPos.z - d.pos.z;
        d.root.rotation.y = Math.atan2(-pdx, -pdz);
        d.rightArm.rotation.x = -2.35 + Math.sin(elapsedSec * 5.0 + d.animPhase) * 0.35;
      }

      if (playerDistToCourtyard < 26 && courtyardThreats <= 3) {
        this.boardingStarted = true;
        this.rescueTimer = 0;
      }
      return;
    }

    this.rescueTimer += dt;

    if (!this.evacDriving) {
      const boardTargetX = this.evacPos.x + 1.4;
      const boardTargetZ = this.evacPos.z + 1.3;
      let allBoarded = true;

      for (const d of this.directors) {
        if (d.boarded) continue;
        allBoarded = false;
        if (this.rescueTimer < d.boardDelay) continue;

        const dx = boardTargetX - d.pos.x;
        const dz = boardTargetZ - d.pos.z;
        const dist = Math.hypot(dx, dz);
        if (dist > 1.0) {
          const step = Math.min(dist, 5.6 * dt);
          const nx = d.pos.x + (dx / dist) * step;
          const nz = d.pos.z + (dz / dist) * step;
          if (isPositionClearOfColliders(nx, nz, 0.4, colliders)) {
            d.pos.set(nx, 0, nz);
          } else {
            d.pos.x += (dx / dist) * step;
            d.pos.z += (dz / dist) * step;
          }
          d.yaw = Math.atan2(-dx, -dz);
          d.root.position.copy(d.pos);
          d.root.rotation.y = d.yaw;
          d.animPhase += dt * 12;
          const swing = Math.sin(d.animPhase) * 0.65;
          d.leftLeg.rotation.x = swing;
          d.rightLeg.rotation.x = -swing;
          d.leftArm.rotation.x = -swing * 0.65;
          d.rightArm.rotation.x = swing * 0.65;
        } else {
          d.boarded = true;
          d.root.visible = false;
          this.boardedCount++;
        }
      }

      if (allBoarded || this.rescueTimer >= 5.2) {
        for (const d of this.directors) {
          if (!d.boarded) {
            d.boarded = true;
            d.root.visible = false;
            this.boardedCount++;
          }
        }
        this.evacDriving = true;
        this.rescueTimer = 0;
      }
      return;
    }

    // Phase 2: Armored Tigr drives with real 4x4 speed, Ackermann turn & full physics collisions
    if (this.waypointIndex < EVAC_WAYPOINTS.length) {
      const [gx, gz] = EVAC_WAYPOINTS[this.waypointIndex];
      const dx = gx - this.evacPos.x;
      const dz = gz - this.evacPos.z;
      const dist = Math.hypot(dx, dz);
      if (dist < 2.6) {
        this.waypointIndex++;
      } else {
        const desiredYaw = Math.atan2(-dx, -dz);
        const yawDiff = Math.atan2(
          Math.sin(desiredYaw - this.evacYaw),
          Math.cos(desiredYaw - this.evacYaw)
        );
        const targetSteer = THREE.MathUtils.clamp(yawDiff * 1.1, -0.42, 0.42);
        this.steerAngle = THREE.MathUtils.lerp(this.steerAngle, targetSteer, 1 - Math.exp(-9 * dt));

        const prevSpeed = this.evacSpeed;
        const targetSpeed = Math.abs(yawDiff) > 0.7 ? 9.5 : 15.0;
        const maxD = 10.5 * dt;
        this.evacSpeed += THREE.MathUtils.clamp(targetSpeed - this.evacSpeed, -maxD, maxD);

        const yawRate = THREE.MathUtils.clamp((this.evacSpeed / 2.84) * Math.tan(this.steerAngle), -2.4, 2.4);
        this.evacYaw += yawRate * dt;

        const fwdX = -Math.sin(this.evacYaw);
        const fwdZ = -Math.cos(this.evacYaw);
        this.candScratch.set(
          this.evacPos.x + fwdX * this.evacSpeed * dt,
          0,
          this.evacPos.z + fwdZ * this.evacSpeed * dt
        );

        // Full collision resolution against buildings, bridge barriers, wrecks, props, and player vehicle
        const hitBox = resolveHullEndSpheresVsBoxColliders(
          this.candScratch,
          this.evacYaw,
          1.2,
          1.18,
          colliders
        );
        if (worldPhysics && effectsPool) {
          const physRes = worldPhysics.interactWithLightVehicle(
            this.candScratch,
            1.75,
            fwdX * this.evacSpeed,
            fwdZ * this.evacSpeed,
            this.evacSpeed,
            effectsPool,
            (intensity) => {
              this.hullHeaveVel -= 0.55 * intensity;
            },
            dt
          );
          if (physRes.blockedByBuilding || physRes.speedMultiplier < 0.9) {
            this.evacSpeed *= 0.8;
          }
        }
        if (hitBox) {
          this.evacSpeed *= 0.78;
        }

        // Oriented collision vs Player BTR
        this.playerObsScratch.x = playerPos.x;
        this.playerObsScratch.z = playerPos.z;
        this.playerObsScratch.yaw = playerYaw;
        this.playerObsScratch.radius = playerRadius;
        for (const endSign of [-1, 0, 1]) {
          const off = endSign * 1.2;
          this.vehProbeScratch.set(
            this.candScratch.x + fwdX * off,
            0,
            this.candScratch.z + fwdZ * off
          );
          const p0x = this.vehProbeScratch.x;
          const p0z = this.vehProbeScratch.z;
          if (resolveCircleVsOrientedVehicle(this.vehProbeScratch, 1.2, this.playerObsScratch, 0.15)) {
            this.candScratch.x += this.vehProbeScratch.x - p0x;
            this.candScratch.z += this.vehProbeScratch.z - p0z;
            this.evacSpeed *= 0.72;
          }
        }

        const movedStep = Math.hypot(
          this.candScratch.x - this.evacPos.x,
          this.candScratch.z - this.evacPos.z
        );
        this.evacPos.copy(this.candScratch);
        this.wheelPhase -= movedStep * 1.8;

        const accel = (this.evacSpeed - prevSpeed) / Math.max(0.001, dt);
        this.hullPitch = THREE.MathUtils.lerp(
          this.hullPitch,
          THREE.MathUtils.clamp(accel * 0.003, -0.05, 0.05),
          1 - Math.exp(-10 * dt)
        );
        this.hullRoll = THREE.MathUtils.lerp(
          this.hullRoll,
          THREE.MathUtils.clamp(-yawRate * this.evacSpeed * 0.003, -0.06, 0.06),
          1 - Math.exp(-10 * dt)
        );
        this.hullHeaveVel += (-this.hullHeave * 56 - this.hullHeaveVel * 8.5) * dt;
        this.hullHeave = THREE.MathUtils.clamp(this.hullHeave + this.hullHeaveVel * dt, -0.12, 0.1);

        this.evacTigr.root.position.copy(this.evacPos);
        this.evacTigr.root.rotation.set(0, this.evacYaw, 0);
        this.evacTigr.setSuspensionTilt(this.hullPitch, this.hullRoll, this.hullHeave);
        this.evacTigr.setWheelPhase(this.wheelPhase, this.steerAngle);

        if (worldPhysics && movedStep > 0.005) {
          worldPhysics.groundTrails.updateSecondaryVehicleTrail(
            'evac_tigr',
            dt,
            this.evacPos.x,
            this.evacPos.z,
            this.evacYaw,
            1.04,
            0.48
          );
        }
        if (effectsPool && this.evacSpeed > 3.0) {
          this.dustAccum += dt;
          if (this.dustAccum >= 0.16) {
            this.dustAccum = 0;
            effectsPool.spawnTrackDust(this.evacPos, this.evacYaw, this.evacSpeed * 0.7);
          }
        }
      }
    } else {
      this.completed = true;
      this.evacTigr.root.visible = false;
    }
  }

  public reset(): void {
    this.active = false;
    this.boardingStarted = false;
    this.evacDriving = false;
    this.completed = false;
    this.rescueTimer = 0;
    this.boardedCount = 0;
    this.waypointIndex = 0;
    this.wheelPhase = 0;
    this.steerAngle = 0;
    this.evacSpeed = 0;
    this.hullPitch = 0;
    this.hullRoll = 0;
    this.hullHeave = 0;
    this.hullHeaveVel = 0;
    this.evacPos.set(-32, 0, -100.5);
    this.evacTigr.setSuspensionTilt(0, 0, 0);
    this.evacTigr.root.visible = false;
    for (const d of this.directors) {
      d.boarded = false;
      d.pos.copy(d.homePos);
      d.root.visible = false;
    }
  }

  public dispose(): void {
    this.evacTigr.dispose();
    for (const g of this.geometries) g.dispose();
    for (const m of this.materials) m.dispose();
  }
}
