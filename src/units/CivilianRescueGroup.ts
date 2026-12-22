import * as THREE from 'three';
import { EffectsPool } from '../combat/EffectsPool';
import { BoxCollider } from '../core/types';
import { buildProceduralUral4320Model, Ural4320MeshParts } from '../vehicles/Ural4320Model';
import { ZombieEntity } from '../zombies/ZombieEntity';
import { isPositionClearOfColliders } from '../zombies/ZombieNavigation';

interface CivilianUnit {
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

/**
 * Manages surviving Village civilians and their animated Ural-4320 6x6 evacuation truck:
 * - Civilians gather/shelter near the Village Plaza avoiding zombies & static colliders
 * - Once the village wave is cleared ('village_rescue'), the military Ural-4320 arrives cleanly
 *   along the highway, opens its rear tailgate, boards every survivor without obstacle clipping,
 *   and evacuates west toward base.
 */
export class CivilianRescueGroup {
  public readonly group = new THREE.Group();
  public readonly uralPos = new THREE.Vector3(-420, 0, -1.6);

  private readonly uralParts: Ural4320MeshParts;
  private readonly civilians: CivilianUnit[] = [];
  private readonly geometries: THREE.BufferGeometry[] = [];
  private readonly materials: THREE.Material[] = [];

  private rescueActive = false;
  private rescueCompleted = false;
  private rescueTimer = 0;
  private wheelPhase = 0;
  private boardedCount = 0;
  private exhaustAccum = 0;
  private readonly exhaustPosScratch = new THREE.Vector3();

  private readonly plazaCenter = new THREE.Vector3(-272, 0, -12.5);
  private readonly uralParkPos = new THREE.Vector3(-270, 0, -1.6);
  private readonly uralTailgateTarget = new THREE.Vector3(-274.2, 0, -1.6);

  constructor() {
    this.uralParts = buildProceduralUral4320Model();
    this.uralParts.root.visible = false;
    this.group.add(this.uralParts.root);

    const trackGeo = <T extends THREE.BufferGeometry>(g: T): T => {
      this.geometries.push(g);
      return g;
    };
    const trackMat = <T extends THREE.Material>(m: T): T => {
      this.materials.push(m);
      return m;
    };

    const jacketPalette = [0x2f5f8f, 0x8f6b47, 0x9e3d36, 0x4f6142, 0x5c5d66, 0x7c5338];
    const pantsMat = trackMat(new THREE.MeshStandardMaterial({ color: 0x262b30, roughness: 0.9 }));
    const skinMat = trackMat(new THREE.MeshStandardMaterial({ color: 0xd9ad8b, roughness: 0.85 }));
    const hairMat = trackMat(new THREE.MeshStandardMaterial({ color: 0x382b22, roughness: 0.9 }));

    const torsoGeo = trackGeo(new THREE.BoxGeometry(0.4, 0.56, 0.24));
    const headGeo = trackGeo(new THREE.BoxGeometry(0.3, 0.3, 0.3));
    const hairGeo = trackGeo(new THREE.BoxGeometry(0.32, 0.12, 0.32));
    const legGeo = trackGeo(new THREE.BoxGeometry(0.15, 0.56, 0.16));
    const armGeo = trackGeo(new THREE.BoxGeometry(0.13, 0.46, 0.13));

    const homeOffsets: [number, number][] = [
      [-2.8, -1.2],
      [-1.0, -2.0],
      [1.2, -1.5],
      [2.8, -0.4],
      [-1.8, 0.6],
      [0.6, 0.8]
    ];

    for (let i = 0; i < homeOffsets.length; i++) {
      const jacketMat = trackMat(
        new THREE.MeshStandardMaterial({ color: jacketPalette[i % jacketPalette.length], roughness: 0.88 })
      );
      const root = new THREE.Group();
      const bodyPivot = new THREE.Group();
      bodyPivot.position.set(0, 0.56, 0);
      root.add(bodyPivot);

      const torso = new THREE.Mesh(torsoGeo, jacketMat);
      torso.position.set(0, 0.28, 0);
      torso.castShadow = true;
      bodyPivot.add(torso);

      const head = new THREE.Mesh(headGeo, skinMat);
      head.position.set(0, 0.72, 0);
      const hair = new THREE.Mesh(hairGeo, hairMat);
      hair.position.set(0, 0.88, 0);
      bodyPivot.add(head, hair);

      const leftArm = new THREE.Group();
      leftArm.position.set(-0.27, 0.48, 0);
      const lArmMesh = new THREE.Mesh(armGeo, jacketMat);
      lArmMesh.position.set(0, -0.21, 0);
      leftArm.add(lArmMesh);
      bodyPivot.add(leftArm);

      const rightArm = new THREE.Group();
      rightArm.position.set(0.27, 0.48, 0);
      const rArmMesh = new THREE.Mesh(armGeo, jacketMat);
      rArmMesh.position.set(0, -0.21, 0);
      rightArm.add(rArmMesh);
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

      const hx = this.plazaCenter.x + homeOffsets[i][0];
      const hz = this.plazaCenter.z + homeOffsets[i][1];
      const homePos = new THREE.Vector3(hx, 0, hz);

      root.position.copy(homePos);
      this.group.add(root);

      this.civilians.push({
        root,
        leftLeg,
        rightLeg,
        leftArm,
        rightArm,
        homePos,
        pos: homePos.clone(),
        yaw: 0,
        boarded: false,
        boardDelay: i * 0.42,
        animPhase: i * 1.3
      });
    }
  }

  public startRescue(): void {
    if (this.rescueActive) return;
    this.rescueActive = true;
    this.rescueCompleted = false;
    this.rescueTimer = 0;
    this.boardedCount = 0;
    this.uralPos.set(-405, 0, -1.6);
    this.uralParts.root.position.copy(this.uralPos);
    this.uralParts.root.rotation.y = -Math.PI * 0.5;
    this.uralParts.root.visible = true;
    this.uralParts.setTailgateOpen(false);
  }

  public isRescueActive(): boolean {
    return this.rescueActive;
  }

  public isRescueFinished(): boolean {
    return this.rescueCompleted;
  }

  public getBoardedCount(): number {
    return this.boardedCount;
  }

  public getTotalCivilians(): number {
    return this.civilians.length;
  }

  public getUralFocusPoint(): { x: number; z: number } {
    if (this.uralParts.root.visible) {
      return { x: (this.uralPos.x + this.plazaCenter.x) * 0.5, z: -6.5 };
    }
    return { x: this.plazaCenter.x, z: this.plazaCenter.z };
  }

  /**
   * Obstacle-aware movement step preventing clipping through buildings, wrecks, Fountain, or PlayerTank.
   */
  private movePointCollisionSafe(
    pos: THREE.Vector3,
    goalX: number,
    goalZ: number,
    speed: number,
    dt: number,
    radius: number,
    colliders: readonly BoxCollider[],
    playerPos: THREE.Vector3,
    playerRadius: number,
    avoidVehicle: boolean
  ): { movedDist: number; yaw: number } {
    const dx = goalX - pos.x;
    const dz = goalZ - pos.z;
    const dist = Math.hypot(dx, dz);
    if (dist < 0.08) {
      return { movedDist: 0, yaw: Math.atan2(-dx, -dz) };
    }

    const dirX = dx / dist;
    const dirZ = dz / dist;
    const step = Math.min(dist, speed * dt);

    const isFree = (nx: number, nz: number): boolean => {
      if (!isPositionClearOfColliders(nx, nz, radius, colliders)) return false;
      if (avoidVehicle) {
        const pdx = nx - playerPos.x;
        const pdz = nz - playerPos.z;
        const minD = radius + playerRadius + 0.45;
        if (pdx * pdx + pdz * pdz < minD * minD) return false;
      }
      return true;
    };

    const candX = pos.x + dirX * step;
    const candZ = pos.z + dirZ * step;
    if (isFree(candX, candZ)) {
      pos.set(candX, 0, candZ);
      return { movedDist: step, yaw: Math.atan2(-dirX, -dirZ) };
    }

    // Try angled bypasses (+/- 35 deg, +/- 70 deg) so characters & trucks steer cleanly around obstacles
    const baseAngle = Math.atan2(dirZ, dirX);
    for (const off of [0.6, -0.6, 1.15, -1.15, 1.55, -1.55]) {
      const a = baseAngle + off;
      const sx = pos.x + Math.cos(a) * step;
      const sz = pos.z + Math.sin(a) * step;
      if (isFree(sx, sz)) {
        pos.set(sx, 0, sz);
        return { movedDist: step, yaw: Math.atan2(-Math.cos(a), -Math.sin(a)) };
      }
    }

    // Slide along single axis if cornered
    if (isFree(pos.x + dirX * step, pos.z)) {
      pos.x += dirX * step;
      return { movedDist: Math.abs(dirX * step), yaw: Math.atan2(-dirX, 0) };
    }
    if (isFree(pos.x, pos.z + dirZ * step)) {
      pos.z += dirZ * step;
      return { movedDist: Math.abs(dirZ * step), yaw: Math.atan2(0, -dirZ) };
    }

    return { movedDist: 0, yaw: Math.atan2(-dirX, -dirZ) };
  }

  public update(
    dt: number,
    elapsedSec: number,
    colliders: readonly BoxCollider[],
    zombies: readonly ZombieEntity[],
    playerPos: THREE.Vector3,
    playerRadius: number,
    effectsPool?: EffectsPool
  ): void {
    // Update Ural-4320 Evacuation Sequence
    if (this.rescueActive && !this.rescueCompleted) {
      this.rescueTimer += dt;
      this.exhaustAccum += dt;
      if (effectsPool && this.uralParts.root.visible && this.exhaustAccum >= 0.14) {
        this.exhaustAccum = 0;
        this.uralParts.root.updateMatrixWorld(true);
        this.exhaustPosScratch.set(0.95, 0.72, 0.4);
        this.uralParts.root.localToWorld(this.exhaustPosScratch);
        const yaw = this.uralParts.root.rotation.y;
        effectsPool.spawnExhaustSmoke(this.exhaustPosScratch, Math.sin(yaw), Math.cos(yaw), 0.72);
      }

      if (this.rescueTimer < 5.0) {
        // Phase 1: Ural drives East along highway (-405 -> -270, z = -1.6), steering around wrecks or player
        const prevX = this.uralPos.x;
        const prevZ = this.uralPos.z;
        const { movedDist, yaw } = this.movePointCollisionSafe(
          this.uralPos,
          this.uralParkPos.x,
          this.uralParkPos.z,
          29.5,
          dt,
          1.95,
          colliders,
          playerPos,
          playerRadius,
          true
        );
        this.uralParts.root.position.copy(this.uralPos);
        if (movedDist > 0.02) {
          this.wheelPhase += Math.hypot(this.uralPos.x - prevX, this.uralPos.z - prevZ);
          this.uralParts.setWheelPhase(this.wheelPhase);
          const yawDiff = Math.atan2(
            Math.sin(yaw - this.uralParts.root.rotation.y),
            Math.cos(yaw - this.uralParts.root.rotation.y)
          );
          this.uralParts.root.rotation.y += yawDiff * Math.min(1, dt * 6.0);
        } else {
          this.uralParts.root.rotation.y = -Math.PI * 0.5;
        }
        // Open tailgate once close to Village Plaza stop point
        if (this.uralPos.distanceTo(this.uralParkPos) < 2.2) {
          this.uralParts.setTailgateOpen(true);
        }
      } else if (this.rescueTimer < 9.2) {
        // Phase 2: Tailgate open; civilians run collision-free to rear ramp and board
        this.uralParts.setTailgateOpen(true);
        this.uralTailgateTarget.set(this.uralPos.x - 4.1, 0, this.uralPos.z);

        const boardPhaseElapsed = this.rescueTimer - 5.0;
        let allBoarded = true;
        for (const c of this.civilians) {
          if (c.boarded) continue;
          allBoarded = false;
          if (boardPhaseElapsed < c.boardDelay) continue;
          const res = this.movePointCollisionSafe(
            c.pos,
            this.uralTailgateTarget.x,
            this.uralTailgateTarget.z,
            5.8,
            dt,
            0.42,
            colliders,
            playerPos,
            playerRadius,
            true
          );
          c.root.position.copy(c.pos);
          c.yaw = res.yaw;
          c.root.rotation.y = c.yaw;
          c.animPhase += dt * 12;
          const swing = Math.sin(c.animPhase) * 0.65;
          c.leftLeg.rotation.x = swing;
          c.rightLeg.rotation.x = -swing;
          c.leftArm.rotation.x = -swing * 0.7;
          c.rightArm.rotation.x = swing * 0.7;

          if (c.pos.distanceTo(this.uralTailgateTarget) < 1.15) {
            c.boarded = true;
            c.root.visible = false;
            this.boardedCount++;
          }
        }
        if (allBoarded && this.rescueTimer < 8.4) {
          this.rescueTimer = 8.4;
        }
      } else {
        // Phase 3: Ensure any stragglers finish boarding, close tailgate, and drive West toward base
        for (const c of this.civilians) {
          if (!c.boarded) {
            c.boarded = true;
            c.root.visible = false;
            this.boardedCount++;
          }
        }
        this.uralParts.setTailgateOpen(false);
        const departT = this.rescueTimer - 9.2;
        if (departT < 4.2) {
          // Turn cleanly around on highway & drive back toward Western Base
          const goalX = -435;
          const goalZ = 2.0;
          const prevX = this.uralPos.x;
          const prevZ = this.uralPos.z;
          const { movedDist, yaw } = this.movePointCollisionSafe(
            this.uralPos,
            goalX,
            goalZ,
            26.0,
            dt,
            1.95,
            colliders,
            playerPos,
            playerRadius,
            true
          );
          this.uralParts.root.position.copy(this.uralPos);
          if (movedDist > 0.01) {
            this.wheelPhase += Math.hypot(this.uralPos.x - prevX, this.uralPos.z - prevZ);
            this.uralParts.setWheelPhase(this.wheelPhase);
            const yawDiff = Math.atan2(
              Math.sin(yaw - this.uralParts.root.rotation.y),
              Math.cos(yaw - this.uralParts.root.rotation.y)
            );
            this.uralParts.root.rotation.y += yawDiff * Math.min(1, dt * 5.0);
          }
        } else {
          this.rescueCompleted = true;
          this.uralParts.root.visible = false;
        }
      }
      return;
    }

    // Idle / Defensive State before rescue begins: civilians wave toward player or evade zombies safely
    for (const c of this.civilians) {
      if (c.boarded) continue;

      let threatX = 0;
      let threatZ = 0;
      let nearestThreatSq = 9.0 * 9.0;
      let hasThreat = false;

      for (let i = 0; i < zombies.length; i++) {
        const z = zombies[i];
        if (!z.activeInWorld || !z.alive) continue;
        const dx = z.position.x - c.pos.x;
        const dz = z.position.z - c.pos.z;
        const dSq = dx * dx + dz * dz;
        if (dSq < nearestThreatSq) {
          nearestThreatSq = dSq;
          threatX = dx;
          threatZ = dz;
          hasThreat = true;
        }
      }

      if (hasThreat) {
        const dist = Math.max(0.5, Math.sqrt(nearestThreatSq));
        const evadeX = c.pos.x - (threatX / dist) * 4.5;
        const evadeZ = THREE.MathUtils.clamp(c.pos.z - (threatZ / dist) * 4.5, -23, -10.5);
        const res = this.movePointCollisionSafe(
          c.pos,
          evadeX,
          evadeZ,
          4.2,
          dt,
          0.42,
          colliders,
          playerPos,
          playerRadius,
          true
        );
        c.root.position.copy(c.pos);
        c.root.rotation.y = res.yaw;
        c.animPhase += dt * 11;
        const swing = Math.sin(c.animPhase) * 0.55;
        c.leftLeg.rotation.x = swing;
        c.rightLeg.rotation.x = -swing;
      } else {
        // Drift back gently toward home rally point and wave for help when player nears village
        const homeDist = c.pos.distanceTo(c.homePos);
        if (homeDist > 0.6) {
          const res = this.movePointCollisionSafe(
            c.pos,
            c.homePos.x,
            c.homePos.z,
            3.0,
            dt,
            0.42,
            colliders,
            playerPos,
            playerRadius,
            true
          );
          c.root.position.copy(c.pos);
          c.root.rotation.y = res.yaw;
          c.animPhase += dt * 8;
          const swing = Math.sin(c.animPhase) * 0.35;
          c.leftLeg.rotation.x = swing;
          c.rightLeg.rotation.x = -swing;
        } else {
          c.leftLeg.rotation.x = 0;
          c.rightLeg.rotation.x = 0;
          // Face player BTR and wave arm!
          const pdx = playerPos.x - c.pos.x;
          const pdz = playerPos.z - c.pos.z;
          if (pdx * pdx + pdz * pdz < 70 * 70) {
            c.root.rotation.y = Math.atan2(-pdx, -pdz);
            c.rightArm.rotation.x = -2.4 + Math.sin(elapsedSec * 5.2 + c.animPhase) * 0.35;
            c.leftArm.rotation.x = -0.2;
          } else {
            c.rightArm.rotation.x = 0;
            c.leftArm.rotation.x = 0;
          }
        }
      }
    }
  }

  public reset(): void {
    this.rescueActive = false;
    this.rescueCompleted = false;
    this.rescueTimer = 0;
    this.wheelPhase = 0;
    this.boardedCount = 0;
    this.uralPos.set(-405, 0, -1.6);
    this.uralParts.root.position.copy(this.uralPos);
    this.uralParts.root.visible = false;
    this.uralParts.setTailgateOpen(false);
    this.uralParts.setWheelPhase(0);

    for (const c of this.civilians) {
      c.boarded = false;
      c.pos.copy(c.homePos);
      c.root.position.copy(c.homePos);
      c.root.rotation.set(0, 0, 0);
      c.root.visible = true;
      c.leftLeg.rotation.x = 0;
      c.rightLeg.rotation.x = 0;
      c.leftArm.rotation.x = 0;
      c.rightArm.rotation.x = 0;
    }
  }

  public dispose(): void {
    this.uralParts.dispose();
    for (const g of this.geometries) g.dispose();
    for (const m of this.materials) m.dispose();
  }
}
