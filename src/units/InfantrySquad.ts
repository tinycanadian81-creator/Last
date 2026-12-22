import * as THREE from 'three';
import { AudioManager } from '../audio/AudioManager';
import { EffectsPool } from '../combat/EffectsPool';
import { ProjectileSystem } from '../combat/ProjectileSystem';
import { BoxCollider } from '../core/types';
import { PlayerTank } from '../vehicles/PlayerTank';
import { ZombieEntity } from '../zombies/ZombieEntity';
import { hasLineOfSight, isPositionClearOfColliders } from '../zombies/ZombieNavigation';

type WeaponKind = 'ak' | 'pkm';
type SoldierMode = 'riding' | 'escort' | 'combat' | 'constructing' | 'dropping' | 'dead';

interface SoldierRig {
  root: THREE.Group;
  bodyPivot: THREE.Group;
  headGroup: THREE.Group;
  leftArmPivot: THREE.Group;
  rightArmPivot: THREE.Group;
  leftLegPivot: THREE.Group;
  rightLegPivot: THREE.Group;
  muzzlePoint: THREE.Object3D;
  torsoMesh: THREE.Mesh;
}

interface SoldierUnit {
  index: number;
  weaponKind: WeaponKind;
  rig: SoldierRig;
  active: boolean;
  alive: boolean;
  hp: number;
  maxHp: number;
  mode: SoldierMode;
  seatIndex: number;
  flankAngle: number;
  flankDist: number;
  position: THREE.Vector3;
  yaw: number;
  speed: number;
  animPhase: number;
  fireCooldown: number;
  hitCooldown: number;
  damageFlashTimer: number;
  deathTimer: number;
}

const SQUAD_SIZE = 6;
const SOLDIER_MAX_HP = 80;

export class InfantrySquad {
  public readonly group = new THREE.Group();

  private readonly soldiers: SoldierUnit[] = [];
  private readonly geometries: THREE.BufferGeometry[] = [];
  private readonly materials: THREE.Material[] = [];

  private readonly baseCamoMat: THREE.MeshLambertMaterial;
  private readonly flashMat: THREE.MeshLambertMaterial;

  private readonly seatPositions: THREE.Vector3[] = [
    new THREE.Vector3(),
    new THREE.Vector3(),
    new THREE.Vector3(),
    new THREE.Vector3()
  ];
  private readonly muzzleWorldScratch = new THREE.Vector3();
  private readonly targetAimScratch = new THREE.Vector3();

  private constructingOutpost = false;
  private readonly outpostCenter = new THREE.Vector3(0, 0, -26.2);

  constructor() {
    const trackGeo = <T extends THREE.BufferGeometry>(g: T): T => {
      this.geometries.push(g);
      return g;
    };
    const trackMat = <T extends THREE.Material>(m: T): T => {
      this.materials.push(m);
      return m;
    };

    const camoMat = trackMat(new THREE.MeshLambertMaterial({ color: 0x4b5c34 }));
    const camoDarkMat = trackMat(new THREE.MeshLambertMaterial({ color: 0x333f24 }));
    const vestMat = trackMat(new THREE.MeshLambertMaterial({ color: 0x2f3628 }));
    const helmetMat = trackMat(new THREE.MeshLambertMaterial({ color: 0x3d482d }));
    const skinMat = trackMat(new THREE.MeshLambertMaterial({ color: 0xd2a483 }));
    const bootMat = trackMat(new THREE.MeshLambertMaterial({ color: 0x191b1e }));
    const gunMetalMat = trackMat(new THREE.MeshLambertMaterial({ color: 0x202428 }));
    const gunWoodMat = trackMat(new THREE.MeshLambertMaterial({ color: 0x8f4e22 }));
    const ammoBoxMat = trackMat(new THREE.MeshLambertMaterial({ color: 0x45502f }));

    this.baseCamoMat = camoMat;
    this.flashMat = trackMat(
      new THREE.MeshLambertMaterial({
        color: 0xff6b6b,
        emissive: 0xb71c1c,
        emissiveIntensity: 0.75
      })
    );

    const torsoGeo = trackGeo(new THREE.BoxGeometry(0.42, 0.56, 0.26));
    const vestGeo = trackGeo(new THREE.BoxGeometry(0.45, 0.42, 0.29));
    const headGeo = trackGeo(new THREE.BoxGeometry(0.32, 0.32, 0.32));
    const helmetGeo = trackGeo(new THREE.BoxGeometry(0.36, 0.18, 0.37));
    const armGeo = trackGeo(new THREE.BoxGeometry(0.14, 0.48, 0.14));
    const legGeo = trackGeo(new THREE.BoxGeometry(0.17, 0.56, 0.18));
    const bootGeo = trackGeo(new THREE.BoxGeometry(0.18, 0.17, 0.23));

    const receiverGeo = trackGeo(new THREE.BoxGeometry(0.08, 0.11, 0.42));
    const barrelGeo = trackGeo(new THREE.BoxGeometry(0.045, 0.045, 0.38));
    const magGeo = trackGeo(new THREE.BoxGeometry(0.055, 0.18, 0.09));
    const pkmBoxGeo = trackGeo(new THREE.BoxGeometry(0.14, 0.15, 0.16));

    // Tactical formation: 4 AK-74M riflemen (who can also ride atop BTR-80), 2 PKM gunners
    const specs: { weapon: WeaponKind; flankAngle: number; flankDist: number }[] = [
      { weapon: 'ak', flankAngle: 0.92, flankDist: 5.4 },
      { weapon: 'ak', flankAngle: -0.92, flankDist: 5.4 },
      { weapon: 'pkm', flankAngle: 1.52, flankDist: 6.4 },
      { weapon: 'ak', flankAngle: -1.52, flankDist: 6.4 },
      { weapon: 'ak', flankAngle: 2.35, flankDist: 6.8 },
      { weapon: 'pkm', flankAngle: -2.35, flankDist: 6.8 }
    ];

    for (let i = 0; i < SQUAD_SIZE; i++) {
      const spec = specs[i];
      const root = new THREE.Group();
      root.visible = false;

      const bodyPivot = new THREE.Group();
      bodyPivot.position.set(0, 0.58, 0);
      root.add(bodyPivot);

      const torsoMesh = new THREE.Mesh(torsoGeo, camoMat);
      torsoMesh.position.set(0, 0.28, 0);
      torsoMesh.castShadow = true;
      bodyPivot.add(torsoMesh);

      const vestMesh = new THREE.Mesh(vestGeo, vestMat);
      vestMesh.position.set(0, 0.28, 0);
      bodyPivot.add(vestMesh);

      const headGroup = new THREE.Group();
      headGroup.position.set(0, 0.58, 0);
      bodyPivot.add(headGroup);

      const headMesh = new THREE.Mesh(headGeo, skinMat);
      headMesh.position.set(0, 0.16, 0);
      const helmetMesh = new THREE.Mesh(helmetGeo, helmetMat);
      helmetMesh.position.set(0, 0.26, 0);
      headGroup.add(headMesh, helmetMesh);

      const leftArmPivot = new THREE.Group();
      leftArmPivot.position.set(-0.28, 0.48, 0);
      bodyPivot.add(leftArmPivot);
      const leftArmMesh = new THREE.Mesh(armGeo, camoDarkMat);
      leftArmMesh.position.set(0, -0.22, 0);
      leftArmPivot.add(leftArmMesh);

      const rightArmPivot = new THREE.Group();
      rightArmPivot.position.set(0.28, 0.48, 0);
      bodyPivot.add(rightArmPivot);
      const rightArmMesh = new THREE.Mesh(armGeo, camoDarkMat);
      rightArmMesh.position.set(0, -0.22, 0);
      rightArmPivot.add(rightArmMesh);

      // Rifle / PKM mounted in hands along -Z forward
      const weaponGroup = new THREE.Group();
      weaponGroup.position.set(-0.08, -0.36, -0.22);
      const receiver = new THREE.Mesh(receiverGeo, gunMetalMat);
      const barrel = new THREE.Mesh(barrelGeo, gunMetalMat);
      barrel.position.set(0, 0.02, -0.35);
      weaponGroup.add(receiver, barrel);

      if (spec.weapon === 'ak') {
        const mag = new THREE.Mesh(magGeo, gunWoodMat);
        mag.position.set(0, -0.11, -0.08);
        mag.rotation.x = 0.28;
        const stock = new THREE.Mesh(magGeo, gunWoodMat);
        stock.scale.set(1, 0.6, 1.5);
        stock.position.set(0, -0.02, 0.24);
        weaponGroup.add(mag, stock);
      } else {
        // PKM box magazine + heavier shroud
        const box = new THREE.Mesh(pkmBoxGeo, ammoBoxMat);
        box.position.set(0.05, -0.1, -0.06);
        weaponGroup.add(box);
      }

      const muzzlePoint = new THREE.Object3D();
      muzzlePoint.position.set(0, 0.02, -0.58);
      weaponGroup.add(muzzlePoint);
      rightArmPivot.add(weaponGroup);

      const leftLegPivot = new THREE.Group();
      leftLegPivot.position.set(-0.11, 0, 0);
      bodyPivot.add(leftLegPivot);
      const leftLeg = new THREE.Mesh(legGeo, camoDarkMat);
      leftLeg.position.set(0, -0.28, 0);
      const leftBoot = new THREE.Mesh(bootGeo, bootMat);
      leftBoot.position.set(0, -0.5, -0.02);
      leftLegPivot.add(leftLeg, leftBoot);

      const rightLegPivot = new THREE.Group();
      rightLegPivot.position.set(0.11, 0, 0);
      bodyPivot.add(rightLegPivot);
      const rightLeg = new THREE.Mesh(legGeo, camoDarkMat);
      rightLeg.position.set(0, -0.28, 0);
      const rightBoot = new THREE.Mesh(bootGeo, bootMat);
      rightBoot.position.set(0, -0.5, -0.02);
      rightLegPivot.add(rightLeg, rightBoot);

      this.group.add(root);

      this.soldiers.push({
        index: i,
        weaponKind: spec.weapon,
        rig: {
          root,
          bodyPivot,
          headGroup,
          leftArmPivot,
          rightArmPivot,
          leftLegPivot,
          rightLegPivot,
          muzzlePoint,
          torsoMesh
        },
        active: false,
        alive: false,
        hp: SOLDIER_MAX_HP,
        maxHp: SOLDIER_MAX_HP,
        mode: 'dead',
        seatIndex: i < 4 ? i : -1,
        flankAngle: spec.flankAngle,
        flankDist: spec.flankDist,
        position: new THREE.Vector3(),
        yaw: 0,
        speed: 0,
        animPhase: i * 1.1,
        fireCooldown: i * 0.08,
        hitCooldown: 0,
        damageFlashTimer: 0,
        deathTimer: 0
      });
    }
  }

  public spawnInitialSquad(playerTank: PlayerTank): void {
    this.constructingOutpost = false;
    const seatCount = playerTank.getRiderSeatWorldPositions(this.seatPositions);

    for (let i = 0; i < this.soldiers.length; i++) {
      const s = this.soldiers[i];
      s.active = true;
      s.alive = true;
      s.hp = SOLDIER_MAX_HP;
      s.maxHp = SOLDIER_MAX_HP;
      s.hitCooldown = 0;
      s.damageFlashTimer = 0;
      s.deathTimer = 0;
      s.fireCooldown = i * 0.09;
      s.rig.torsoMesh.material = this.baseCamoMat;
      s.rig.bodyPivot.rotation.set(0, 0, 0);
      s.rig.bodyPivot.position.set(0, 0.58, 0);
      s.rig.root.visible = true;

      if (s.seatIndex >= 0 && s.seatIndex < seatCount) {
        s.mode = 'riding';
        s.position.copy(this.seatPositions[s.seatIndex]);
        s.yaw = playerTank.hullYaw + (s.seatIndex % 2 === 0 ? Math.PI * 0.5 : -Math.PI * 0.5);
      } else {
        s.mode = 'escort';
        const a = playerTank.hullYaw + s.flankAngle;
        s.position.set(
          playerTank.position.x - Math.sin(a) * s.flankDist,
          0,
          playerTank.position.z - Math.cos(a) * s.flankDist
        );
        s.yaw = playerTank.hullYaw;
      }
      s.rig.root.position.copy(s.position);
      s.rig.root.rotation.set(0, s.yaw, 0);
    }
  }

  public deployDropSquad(dropX: number, dropZ: number): void {
    this.constructingOutpost = false;
    for (let i = 0; i < this.soldiers.length; i++) {
      const s = this.soldiers[i];
      s.active = true;
      s.alive = true;
      s.hp = SOLDIER_MAX_HP;
      s.maxHp = SOLDIER_MAX_HP;
      s.mode = 'dropping';
      s.hitCooldown = 0;
      s.damageFlashTimer = 0;
      s.deathTimer = 0;
      s.fireCooldown = 0.25 + i * 0.07;
      s.rig.torsoMesh.material = this.baseCamoMat;
      s.rig.bodyPivot.rotation.set(0, 0, 0);
      s.rig.bodyPivot.position.set(0, 0.58, 0);

      const angle = (i / SQUAD_SIZE) * Math.PI * 2;
      const dist = 1.6 + (i % 2) * 0.9;
      s.position.set(
        dropX + Math.cos(angle) * dist,
        3.4 + (i % 3) * 0.45,
        dropZ + Math.sin(angle) * dist
      );
      s.yaw = -Math.PI * 0.5;
      s.rig.root.position.copy(s.position);
      s.rig.root.rotation.set(0, s.yaw, 0);
      s.rig.root.visible = true;
    }
  }

  public setConstructingOutpost(active: boolean): void {
    this.constructingOutpost = active;
  }

  public update(
    dt: number,
    playerTank: PlayerTank,
    zombies: readonly ZombieEntity[],
    colliders: readonly BoxCollider[],
    worldHalfBound: number,
    worldMinX: number,
    projectileSystem: ProjectileSystem,
    effectsPool: EffectsPool,
    voxelChecker?: (x: number, z: number, radius: number) => boolean,
    audioManager?: AudioManager
  ): void {
    const seatCount = playerTank.getRiderSeatWorldPositions(this.seatPositions);
    const vehicleAbsSpeed = Math.abs(playerTank.speed);

    // Check closest threat to the vehicle to decide when riders dismount to fight
    let nearestThreatToVehicleSq = Infinity;
    for (let j = 0; j < zombies.length; j++) {
      const z = zombies[j];
      if (!z.activeInWorld || !z.alive) continue;
      const dx = z.position.x - playerTank.position.x;
      const dz = z.position.z - playerTank.position.z;
      const dSq = dx * dx + dz * dz;
      if (dSq < nearestThreatToVehicleSq) {
        nearestThreatToVehicleSq = dSq;
      }
    }

    const dismountForCombat = nearestThreatToVehicleSq < 18 * 18;
    const canRideHull =
      playerTank.vehicleType === 'btr80' &&
      !this.constructingOutpost &&
      !dismountForCombat &&
      (vehicleAbsSpeed > 2.2 || playerTank.position.x < -472);

    for (let i = 0; i < this.soldiers.length; i++) {
      const s = this.soldiers[i];
      if (!s.active) continue;

      if (s.damageFlashTimer > 0) {
        s.damageFlashTimer = Math.max(0, s.damageFlashTimer - dt);
        s.rig.torsoMesh.material = s.damageFlashTimer > 0 ? this.flashMat : this.baseCamoMat;
      }
      if (s.hitCooldown > 0) {
        s.hitCooldown = Math.max(0, s.hitCooldown - dt);
      }
      if (s.fireCooldown > 0) {
        s.fireCooldown = Math.max(0, s.fireCooldown - dt);
      }

      if (!s.alive) {
        s.deathTimer += dt;
        const p = Math.min(1, s.deathTimer / 0.55);
        s.rig.bodyPivot.rotation.x = p * Math.PI * 0.48;
        s.rig.bodyPivot.position.y = THREE.MathUtils.lerp(0.58, 0.16, p);
        if (s.deathTimer >= 1.8) {
          s.active = false;
          s.rig.root.visible = false;
        }
        continue;
      }

      if (s.mode === 'dropping') {
        s.position.y = Math.max(0, s.position.y - 5.2 * dt);
        s.rig.leftArmPivot.rotation.x = -2.2;
        s.rig.rightArmPivot.rotation.x = -2.0;
        s.rig.leftLegPivot.rotation.x = Math.sin(s.animPhase) * 0.25;
        s.rig.rightLegPivot.rotation.x = -Math.sin(s.animPhase) * 0.25;
        s.animPhase += dt * 7;
        if (s.position.y <= 0.01) {
          s.position.y = 0;
          s.mode = 'escort';
        }
        s.rig.root.position.copy(s.position);
        continue;
      }

      // Check melee hits from nearby zombies when on foot
      if (s.mode !== 'riding') {
        for (let j = 0; j < zombies.length; j++) {
          const z = zombies[j];
          if (!z.activeInWorld || !z.alive) continue;
          const dx = z.position.x - s.position.x;
          const dz = z.position.z - s.position.z;
          const reach = z.isBoss ? 2.85 : 1.75;
          if (dx * dx + dz * dz <= reach * reach && s.hitCooldown <= 0) {
            s.hitCooldown = 0.95;
            const dmg = Math.max(10, Math.round(z.stats.damage * (z.isBoss ? 2.6 : 1.8)));
            s.hp = Math.max(0, s.hp - dmg);
            s.damageFlashTimer = 0.2;
            s.rig.torsoMesh.material = this.flashMat;
            effectsPool.spawnTracerSpark(s.position);
            if (s.hp <= 0) {
              s.alive = false;
              s.mode = 'dead';
              s.deathTimer = 0;
              break;
            }
          }
        }
        if (!s.alive) continue;
      }

      // Tactical Target Prioritization: prioritize close runners/aggressive rushers with clear LOS
      let bestTarget: ZombieEntity | null = null;
      let bestTargetDistSq = 28 * 28;
      let bestScore = -Infinity;
      let nearestThreatX = 0;
      let nearestThreatZ = 0;
      let nearestThreatDistSq = Infinity;

      for (let j = 0; j < zombies.length; j++) {
        const z = zombies[j];
        if (!z.activeInWorld || !z.alive) continue;
        const dx = z.position.x - s.position.x;
        const dz = z.position.z - s.position.z;
        const dSq = dx * dx + dz * dz;
        if (dSq < nearestThreatDistSq) {
          nearestThreatDistSq = dSq;
          nearestThreatX = z.position.x;
          nearestThreatZ = z.position.z;
        }
        if (dSq > 28 * 28) continue;

        if (
          hasLineOfSight(
            s.position.x,
            s.position.z,
            z.position.x,
            z.position.z,
            colliders,
            voxelChecker
          )
        ) {
          const dist = Math.sqrt(dSq);
          let priorityBonus = 0;
          if (z.classId === 'RUNNER' || z.aggroBehavior === 'aggressive') priorityBonus += 6.5;
          if (z.isBoss) priorityBonus += 4.0;
          if (dist < 10) priorityBonus += 9.0;
          const score = priorityBonus - dist;
          if (score > bestScore) {
            bestScore = score;
            bestTarget = z;
            bestTargetDistSq = dSq;
          }
        }
      }

      // 1. Riding atop BTR-80 armor hull!
      if (canRideHull && s.seatIndex >= 0 && s.seatIndex < seatCount) {
        s.mode = 'riding';
        s.position.copy(this.seatPositions[s.seatIndex]);
        const outwardOffset = s.seatIndex % 2 === 0 ? Math.PI * 0.5 : -Math.PI * 0.5;
        s.yaw = playerTank.hullYaw + outwardOffset;
        s.speed = 0;

        // Seated pose
        s.rig.bodyPivot.position.y = 0.42;
        s.rig.bodyPivot.rotation.set(0, 0, 0);
        s.rig.leftLegPivot.rotation.x = 1.25;
        s.rig.rightLegPivot.rotation.x = 1.25;
        s.rig.rightArmPivot.rotation.x = 1.1;
        s.rig.leftArmPivot.rotation.x = 0.9;
        s.rig.root.position.copy(s.position);
        s.rig.root.rotation.set(0, s.yaw, 0);

        if (bestTarget && bestTargetDistSq < 22 * 22 && s.fireCooldown <= 0) {
          this.fireSoldierWeapon(s, bestTarget, projectileSystem, effectsPool);
        }
        continue;
      }

      // Dismount smoothly back to ground level if previously riding
      if (s.mode === 'riding') {
        s.position.y = 0;
        const sideSign = s.seatIndex % 2 === 0 ? -1 : 1;
        const sideX = Math.cos(playerTank.hullYaw) * sideSign * 2.9;
        const sideZ = -Math.sin(playerTank.hullYaw) * sideSign * 2.9;
        const candX = playerTank.position.x + sideX;
        const candZ = playerTank.position.z + sideZ;
        if (isPositionClearOfColliders(candX, candZ, 0.45, colliders, voxelChecker)) {
          s.position.x = candX;
          s.position.z = candZ;
        } else {
          s.position.x = playerTank.position.x - sideX;
          s.position.z = playerTank.position.z - sideZ;
        }
      }

      s.rig.bodyPivot.position.y = 0.58;
      s.rig.bodyPivot.rotation.set(0, 0, 0);

      // 2. Constructing Forward Outpost at mission end (collision-safe around BTR & Fountain)
      if (this.constructingOutpost) {
        s.mode = 'constructing';
        const buildAngle = (s.index / SQUAD_SIZE) * Math.PI * 2;
        const destX = this.outpostCenter.x + Math.cos(buildAngle) * 5.2;
        const destZ = this.outpostCenter.z + Math.sin(buildAngle) * 3.6;
        const dx = destX - s.position.x;
        const dz = destZ - s.position.z;
        const dist = Math.hypot(dx, dz);

        if (dist > 0.55) {
          const moveSpeed = dist > 18 ? 14.5 : 8.5;
          this.moveSoldierCollisionSafe(
            s,
            destX,
            destZ,
            moveSpeed,
            dt,
            colliders,
            worldHalfBound,
            worldMinX,
            playerTank,
            voxelChecker
          );
          s.yaw = Math.atan2(-dx, -dz);
          s.animPhase += dt * 11;
          this.applyWalkPose(s, 1.0);
        } else {
          s.yaw = Math.atan2(-(this.outpostCenter.x - s.position.x), -(this.outpostCenter.z - s.position.z));
          s.animPhase += dt * 8.5;
          s.rig.leftLegPivot.rotation.x = 0;
          s.rig.rightLegPivot.rotation.x = 0;
          s.rig.rightArmPivot.rotation.x = 1.15 + Math.sin(s.animPhase) * 0.45;
          s.rig.leftArmPivot.rotation.x = 0.95 + Math.cos(s.animPhase) * 0.35;
        }
        s.rig.root.position.set(s.position.x, 0, s.position.z);
        s.rig.root.rotation.set(0, s.yaw, 0);
        continue;
      }

      // 3. Tactical Foot Escort, Cover-Seeking (when low HP), and Kiting/Backpedaling
      const wounded = s.hp < 40;
      const effectiveDist = wounded ? Math.max(3.6, s.flankDist * 0.62) : s.flankDist;
      const effectiveAngle = wounded ? s.flankAngle + Math.sign(s.flankAngle || 1) * 0.45 : s.flankAngle;
      const worldAngle = playerTank.hullYaw + effectiveAngle;
      let desiredX = THREE.MathUtils.clamp(
        playerTank.position.x - Math.sin(worldAngle) * effectiveDist,
        worldMinX + 1.2,
        worldHalfBound - 1.2
      );
      let desiredZ = THREE.MathUtils.clamp(
        playerTank.position.z - Math.cos(worldAngle) * effectiveDist,
        -worldHalfBound + 1.2,
        worldHalfBound - 1.2
      );

      // Kiting / Backpedal if a zombie closes inside 7.5m
      const isKiting = nearestThreatDistSq < 7.5 * 7.5;
      if (isKiting) {
        const kx = s.position.x - nearestThreatX;
        const kz = s.position.z - nearestThreatZ;
        const kLen = Math.max(0.25, Math.hypot(kx, kz));
        // Retreat away from threat while staying loosely pulled toward BTR protection
        const toTankX = playerTank.position.x - s.position.x;
        const toTankZ = playerTank.position.z - s.position.z;
        const tLen = Math.max(0.5, Math.hypot(toTankX, toTankZ));
        desiredX = THREE.MathUtils.clamp(
          s.position.x + (kx / kLen) * 5.2 + (toTankX / tLen) * 2.1,
          worldMinX + 1.2,
          worldHalfBound - 1.2
        );
        desiredZ = THREE.MathUtils.clamp(
          s.position.z + (kz / kLen) * 5.2 + (toTankZ / tLen) * 2.1,
          -worldHalfBound + 1.2,
          worldHalfBound - 1.2
        );
      }

      const dxDest = desiredX - s.position.x;
      const dzDest = desiredZ - s.position.z;
      const distDest = Math.hypot(dxDest, dzDest);

      const maxMoveSpeed = isKiting
        ? 6.8
        : distDest > 12
        ? 12.8
        : distDest > 3.5
        ? 7.4
        : 4.4;

      if (distDest > 0.55) {
        const moved = this.moveSoldierCollisionSafe(
          s,
          desiredX,
          desiredZ,
          maxMoveSpeed,
          dt,
          colliders,
          worldHalfBound,
          worldMinX,
          playerTank,
          voxelChecker
        );
        s.speed = moved ? maxMoveSpeed : 0;
      } else {
        s.speed = 0;
      }

      // Soft soldier-to-soldier spacing
      for (let k = 0; k < i; k++) {
        const o = this.soldiers[k];
        if (!o.active || !o.alive || o.mode === 'riding') continue;
        const sdx = s.position.x - o.position.x;
        const sdz = s.position.z - o.position.z;
        const sdSq = sdx * sdx + sdz * sdz;
        if (sdSq < 1.15 * 1.15 && sdSq > 0.0001) {
          const sd = Math.sqrt(sdSq);
          const push = (1.15 - sd) * 0.5;
          s.position.x += (sdx / sd) * push;
          s.position.z += (sdz / sd) * push;
          o.position.x -= (sdx / sd) * push;
          o.position.z -= (sdz / sd) * push;
        }
      }

      if (bestTarget) {
        s.mode = 'combat';
        const tx = bestTarget.position.x - s.position.x;
        const tz = bestTarget.position.z - s.position.z;
        s.yaw = Math.atan2(-tx, -tz);
        if (s.fireCooldown <= 0) {
          this.fireSoldierWeapon(s, bestTarget, projectileSystem, effectsPool, audioManager);
        }
      } else {
        s.mode = 'escort';
        if (distDest > 0.75) {
          s.yaw = Math.atan2(-dxDest, -dzDest);
        } else {
          s.yaw = playerTank.hullYaw;
        }
      }

      s.rig.root.position.set(s.position.x, 0, s.position.z);
      s.rig.root.rotation.set(0, s.yaw, 0);

      if (s.speed > 0.3) {
        s.animPhase += dt * Math.min(14, s.speed * 1.9);
        this.applyWalkPose(s, bestTarget ? 0.65 : 1.0);
      } else {
        this.applyReadyPose(s, bestTarget !== null);
      }
    }
  }

  private moveSoldierCollisionSafe(
    s: SoldierUnit,
    goalX: number,
    goalZ: number,
    speed: number,
    dt: number,
    colliders: readonly BoxCollider[],
    worldHalfBound: number,
    worldMinX: number,
    playerTank: PlayerTank,
    voxelChecker?: (x: number, z: number, radius: number) => boolean
  ): boolean {
    const dx = goalX - s.position.x;
    const dz = goalZ - s.position.z;
    const dist = Math.hypot(dx, dz);
    if (dist < 0.05) return false;

    const dirX = dx / dist;
    const dirZ = dz / dist;
    const step = Math.min(dist, speed * dt);

    const isFree = (nx: number, nz: number): boolean => {
      if (nx < worldMinX + 0.8 || nx > worldHalfBound - 0.8 || Math.abs(nz) > worldHalfBound - 0.8) {
        return false;
      }
      if (!isPositionClearOfColliders(nx, nz, 0.45, colliders, voxelChecker)) return false;
      const vdx = nx - playerTank.position.x;
      const vdz = nz - playerTank.position.z;
      const minV = playerTank.tankRadius + 0.65;
      if (vdx * vdx + vdz * vdz < minV * minV) return false;
      return true;
    };

    const candX = s.position.x + dirX * step;
    const candZ = s.position.z + dirZ * step;
    if (isFree(candX, candZ)) {
      s.position.x = candX;
      s.position.z = candZ;
      return true;
    }

    const baseAng = Math.atan2(dirZ, dirX);
    for (const off of [0.65, -0.65, 1.25, -1.25]) {
      const a = baseAng + off;
      const ax = s.position.x + Math.cos(a) * step;
      const az = s.position.z + Math.sin(a) * step;
      if (isFree(ax, az)) {
        s.position.x = ax;
        s.position.z = az;
        return true;
      }
    }

    if (isFree(candX, s.position.z)) {
      s.position.x = candX;
      return true;
    }
    if (isFree(s.position.x, candZ)) {
      s.position.z = candZ;
      return true;
    }

    // Gentle hull pushout if stationary inside vehicle margin
    const vdx = s.position.x - playerTank.position.x;
    const vdz = s.position.z - playerTank.position.z;
    const vDistSq = vdx * vdx + vdz * vdz;
    const minV = playerTank.tankRadius + 0.7;
    if (vDistSq < minV * minV && vDistSq > 0.001) {
      const vd = Math.sqrt(vDistSq);
      s.position.x += (vdx / vd) * (minV - vd);
      s.position.z += (vdz / vd) * (minV - vd);
    }
    return false;
  }

  private fireSoldierWeapon(
    s: SoldierUnit,
    target: ZombieEntity,
    projectileSystem: ProjectileSystem,
    effectsPool: EffectsPool,
    audioManager?: AudioManager
  ): void {
    const isPkm = s.weaponKind === 'pkm';
    s.fireCooldown = isPkm ? 0.25 : 0.42;
    s.rig.root.updateMatrixWorld(true);
    s.rig.muzzlePoint.getWorldPosition(this.muzzleWorldScratch);
    this.targetAimScratch.set(target.position.x, 0.55, target.position.z);
    const yawToTarget = Math.atan2(
      -(target.position.x - this.muzzleWorldScratch.x),
      -(target.position.z - this.muzzleWorldScratch.z)
    );
    projectileSystem.spawnTracer(
      this.muzzleWorldScratch,
      this.targetAimScratch,
      yawToTarget,
      isPkm ? 14 : 11,
      isPkm ? 0.045 : 0.038
    );
    effectsPool.spawnMgMuzzleEffect(this.muzzleWorldScratch, yawToTarget, isPkm);
    audioManager?.playMgShot(isPkm, isPkm ? 0.52 : 0.38);
  }

  private applyWalkPose(s: SoldierUnit, armSwingScale: number): void {
    const swing = Math.sin(s.animPhase) * 0.62;
    s.rig.leftLegPivot.rotation.x = swing;
    s.rig.rightLegPivot.rotation.x = -swing;
    s.rig.leftArmPivot.rotation.x = 0.85 - swing * 0.3 * armSwingScale;
    s.rig.rightArmPivot.rotation.x = 1.25;
  }

  private applyReadyPose(s: SoldierUnit, aiming: boolean): void {
    s.rig.leftLegPivot.rotation.x = 0;
    s.rig.rightLegPivot.rotation.x = 0;
    s.rig.leftArmPivot.rotation.x = aiming ? 1.15 : 0.65;
    s.rig.rightArmPivot.rotation.x = aiming ? 1.48 : 0.95;
  }

  public getAliveCount(): number {
    let count = 0;
    for (let i = 0; i < this.soldiers.length; i++) {
      if (this.soldiers[i].active && this.soldiers[i].alive) count++;
    }
    return count;
  }

  public getMaxCount(): number {
    return SQUAD_SIZE;
  }

  public reset(): void {
    this.constructingOutpost = false;
    for (let i = 0; i < this.soldiers.length; i++) {
      const s = this.soldiers[i];
      s.active = false;
      s.alive = false;
      s.mode = 'dead';
      s.rig.root.visible = false;
    }
  }

  public dispose(): void {
    for (const g of this.geometries) g.dispose();
    for (const m of this.materials) m.dispose();
  }
}
