import * as THREE from 'three';
import { ZombieVocalKind } from '../audio/AudioSynthesizer';
import { DamageSystem } from '../combat/DamageSystem';
import { EffectsPool } from '../combat/EffectsPool';
import { BoxCollider, DynamicVehicleCollider, QualityPreset } from '../core/types';
import { resolveCircleVsOrientedVehicle } from '../physics/VehicleCollisionUtil';
import { WorldPhysicsManager } from '../physics/WorldPhysicsManager';
import { PlayerTank } from '../vehicles/PlayerTank';
import { alertZombieToSound, updateZombieAI } from './ZombieAI';
import { updateZombieAnimation } from './ZombieAnimation';
import { ZombieCombat } from './ZombieCombat';
import { ZombieEntity } from './ZombieEntity';
import { buildZombieModel, ZombieAssetLibrary } from './ZombieModel';
import { resolveZombieCollisions, ZombieCrowdSeparator } from './ZombieNavigation';
import { POOL_CLASS_ROSTER, ZombieSpawner } from './ZombieSpawner';
import {
  ZOMBIE_QUALITY_PRESETS,
  ZombieClassId,
  ZombieQualityConfig,
  ZombieTelemetrySummary
} from './ZombieTypes';

export class ZombieManager {
  public readonly group = new THREE.Group();

  private readonly assets: ZombieAssetLibrary;
  private readonly entities: ZombieEntity[] = [];
  private readonly spawner: ZombieSpawner;
  private readonly combat: ZombieCombat;
  private readonly crowdSeparator: ZombieCrowdSeparator;
  private readonly damageSystem: DamageSystem;
  private readonly effectsPool: EffectsPool;

  private qualityConfig: ZombieQualityConfig = ZOMBIE_QUALITY_PRESETS.low;
  private targetActiveCount = ZOMBIE_QUALITY_PRESETS.low.maxActiveZombies;
  public autoReinforceEnabled = true;
  private killedCount = 0;
  private frameCounter = 0;
  private reinforceTimer = 0;
  private vocalTimer = 0;
  private bossRoarTimer = 0;
  private activeWorldPhysics: WorldPhysicsManager | null = null;
  private readonly onZombieAudio?: (kind: ZombieVocalKind) => void;
  private readonly zombieVoxelChecker = (x: number, z: number, radius: number): boolean =>
    this.activeWorldPhysics !== null && this.activeWorldPhysics.isPointBlockedForZombie(x, z, radius);

  private readonly poolSize = POOL_CLASS_ROSTER.length; // 200 pre-allocated zombies

  constructor(
    damageSystem: DamageSystem,
    effectsPool: EffectsPool,
    playerTank: PlayerTank,
    onTankHitShake: (intensity: number) => void,
    initialQuality: QualityPreset = 'low',
    onZombieAudio?: (kind: ZombieVocalKind) => void
  ) {
    this.damageSystem = damageSystem;
    this.effectsPool = effectsPool;
    this.onZombieAudio = onZombieAudio;
    this.assets = new ZombieAssetLibrary();
    this.spawner = new ZombieSpawner();
    this.combat = new ZombieCombat(playerTank, effectsPool, onTankHitShake);
    this.crowdSeparator = new ZombieCrowdSeparator(this.poolSize);

    const classVariantCounters: Record<ZombieClassId, number> = {
      CIVILIAN: 0,
      SOLDIER: 0,
      POLICE: 0,
      RUNNER: 0,
      ARMORED: 0,
      BRUTE: 0
    };

    for (let i = 0; i < this.poolSize; i++) {
      const classId = POOL_CLASS_ROSTER[i];
      const variantSeed = classVariantCounters[classId]++;
      const rig = buildZombieModel(classId, this.assets, variantSeed);
      const entity = new ZombieEntity(i, classId, rig);

      entity.onDamagedHook = (z, amount, hitPoint) => {
        this.combat.handleZombieDamaged(z, amount, hitPoint);
        this.effectsPool.spawnTracerSpark(hitPoint);
      };

      entity.onKilledHook = (z, hitPoint) => {
        this.killedCount++;
        this.combat.handleZombieKilled(z, hitPoint);
        this.onZombieAudio?.(z.isBoss ? 'boss_roar' : 'death');
        this.activeWorldPhysics?.groundTrails.stampZombieSplatter(
          z.position.x,
          z.position.z,
          z.classId === 'BRUTE' ? 1.35 : 0.95
        );
      };

      this.damageSystem.registerTarget(entity.damageTarget);
      this.group.add(rig.root);
      this.entities.push(entity);
    }

    this.setQualityPreset(initialQuality);
  }

  public setQualityPreset(preset: QualityPreset): void {
    this.qualityConfig = ZOMBIE_QUALITY_PRESETS[preset];
    this.targetActiveCount = this.qualityConfig.maxActiveZombies;

    let activeSeen = 0;
    for (let i = 0; i < this.entities.length; i++) {
      const e = this.entities[i];
      e.rig.setCastShadow(this.qualityConfig.allowShadows);
      if (!this.qualityConfig.allowDetailMeshes) {
        e.rig.setDetailVisible(false);
        e.lodDetailed = false;
      }

      if (e.activeInWorld) {
        activeSeen++;
        if (activeSeen > this.targetActiveCount) {
          e.deactivate();
        }
      }
    }
  }

  public setTargetActiveCount(count: number): void {
    this.targetActiveCount = Math.max(0, Math.min(this.poolSize, count));
  }

  public resetAllZombies(): void {
    this.killedCount = 0;
    this.reinforceTimer = 0;
    this.frameCounter = 0;
    this.spawner.reset();
    for (let i = 0; i < this.entities.length; i++) {
      this.entities[i].deactivate();
    }
  }

  public setAutoReinforceEnabled(enabled: boolean): void {
    this.autoReinforceEnabled = enabled;
  }

  public getTargetActiveCount(): number {
    return this.targetActiveCount;
  }

  public spawnCustomZombie(
    x: number,
    z: number,
    tankPos: THREE.Vector3,
    preferredClass?: ZombieClassId,
    alertImmediately = true,
    worldPhysics?: WorldPhysicsManager,
    aggroBehavior: 'aggressive' | 'slow' = 'aggressive'
  ): ZombieEntity | null {
    if (worldPhysics) {
      this.activeWorldPhysics = worldPhysics;
    }
    let chosen: ZombieEntity | null = null;
    for (let i = 0; i < this.entities.length; i++) {
      const e = this.entities[i];
      if (e.activeInWorld) continue;
      if (preferredClass && e.classId !== preferredClass) continue;
      chosen = e;
      break;
    }
    if (!chosen && preferredClass) {
      for (let i = 0; i < this.entities.length; i++) {
        const e = this.entities[i];
        if (!e.activeInWorld) {
          chosen = e;
          break;
        }
      }
    }
    if (!chosen) {
      for (let i = 0; i < this.entities.length; i++) {
        const e = this.entities[i];
        if (e.activeInWorld && e.aiState === 'DEATH' && !e.isBoss) {
          e.deactivate();
          chosen = e;
          break;
        }
      }
    }
    if (!chosen) return null;

    const yawToTank = Math.atan2(-(tankPos.x - x), -(tankPos.z - z));
    const surroundAngle = (chosen.index * 2.39996) % (Math.PI * 2);
    chosen.spawnAt(x, z, yawToTank, surroundAngle);
    chosen.aggroBehavior = aggroBehavior;
    if (alertImmediately) {
      chosen.aiState = 'CHASE';
      chosen.alertAggroTimer = aggroBehavior === 'aggressive' ? 45 : 30;
    }
    return chosen;
  }

  public spawnBossMutant(
    x: number,
    z: number,
    tankPos: THREE.Vector3,
    worldPhysics?: WorldPhysicsManager
  ): ZombieEntity | null {
    if (worldPhysics) {
      this.activeWorldPhysics = worldPhysics;
    }
    // Prefer a BRUTE slot (index 49 -> 9 -> 19 -> 33)
    let slot: ZombieEntity | null = null;
    for (let i = this.entities.length - 1; i >= 0; i--) {
      const e = this.entities[i];
      if (e.classId === 'BRUTE' && !e.activeInWorld) {
        slot = e;
        break;
      }
    }
    if (!slot) {
      for (let i = this.entities.length - 1; i >= 0; i--) {
        if (!this.entities[i].isBoss && this.entities[i].classId === 'BRUTE') {
          this.entities[i].deactivate();
          slot = this.entities[i];
          break;
        }
      }
    }
    if (!slot) return null;

    const yawToTank = Math.atan2(-(tankPos.x - x), -(tankPos.z - z));
    slot.spawnAsBoss(x, z, yawToTank, 0);
    this.bossRoarTimer = 5.5;
    this.onZombieAudio?.('boss_roar');
    return slot;
  }

  public getBossTelemetry(): { active: boolean; name: string; hp: number; maxHp: number } {
    for (let i = 0; i < this.entities.length; i++) {
      const z = this.entities[i];
      if (z.activeInWorld && z.isBoss && z.alive) {
        return {
          active: true,
          name: z.bossName || 'АЛЬФА-МУТАНТ',
          hp: Math.max(0, Math.round(z.hp)),
          maxHp: Math.max(1, Math.round(z.maxHp))
        };
      }
    }
    return { active: false, name: '', hp: 0, maxHp: 1 };
  }

  public spawnInitialWave(
    tankPos: THREE.Vector3,
    colliders: readonly BoxCollider[],
    worldHalfBound: number,
    count = this.qualityConfig.initialWaveCount,
    worldPhysics?: WorldPhysicsManager
  ): number {
    this.activeWorldPhysics = worldPhysics ?? null;
    const checker = worldPhysics ? this.zombieVoxelChecker : undefined;
    const clamped = Math.max(0, Math.min(this.targetActiveCount, count));
    let spawned = 0;
    for (let i = 0; i < this.entities.length && spawned < clamped; i++) {
      const e = this.entities[i];
      if (e.activeInWorld) continue;
      if (this.spawner.spawnEntity(e, tankPos, colliders, worldHalfBound, 15.5, false, checker)) {
        spawned++;
      }
    }
    return spawned;
  }

  public fillToTargetImmediate(
    tankPos: THREE.Vector3,
    colliders: readonly BoxCollider[],
    worldHalfBound: number,
    worldPhysics?: WorldPhysicsManager
  ): number {
    this.activeWorldPhysics = worldPhysics ?? null;
    const checker = worldPhysics ? this.zombieVoxelChecker : undefined;
    let alive = 0;
    for (let i = 0; i < this.entities.length; i++) {
      if (this.entities[i].activeInWorld) alive++;
    }
    let spawned = 0;
    for (let i = 0; i < this.entities.length && alive < this.targetActiveCount; i++) {
      const e = this.entities[i];
      if (e.activeInWorld) continue;
      if (this.spawner.spawnEntity(e, tankPos, colliders, worldHalfBound, 15.5, false, checker)) {
        alive++;
        spawned++;
      }
    }
    return spawned;
  }

  private readonly menuSafeTarget = new THREE.Vector3(9999, 0, 9999);

  public spawnMenuWanderers(
    centerX: number,
    centerZ: number,
    colliders: readonly BoxCollider[],
    worldHalfBound: number,
    worldPhysics?: WorldPhysicsManager
  ): number {
    this.resetAllZombies();
    this.activeWorldPhysics = worldPhysics ?? null;
    const checker = worldPhysics ? this.zombieVoxelChecker : undefined;

    const spots: Array<{ dx: number; dz: number; cls: ZombieClassId }> = [
      { dx: -16, dz: -8, cls: 'CIVILIAN' },
      { dx: -9, dz: 6, cls: 'POLICE' },
      { dx: -24, dz: -2, cls: 'RUNNER' },
      { dx: 12, dz: -12, cls: 'SOLDIER' },
      { dx: 20, dz: 5, cls: 'CIVILIAN' },
      { dx: -18, dz: -18, cls: 'ARMORED' },
      { dx: 6, dz: -20, cls: 'POLICE' },
      { dx: 26, dz: -14, cls: 'CIVILIAN' },
      { dx: -30, dz: 9, cls: 'SOLDIER' },
      { dx: -4, dz: -14, cls: 'BRUTE' },
      { dx: 15, dz: 14, cls: 'RUNNER' },
      { dx: -12, dz: 15, cls: 'CIVILIAN' },
      { dx: 29, dz: -3, cls: 'ARMORED' },
      { dx: -2, dz: 9, cls: 'CIVILIAN' }
    ];

    let spawned = 0;
    const maxWanted = Math.min(spots.length, Math.max(8, this.qualityConfig.initialWaveCount));
    for (let s = 0; s < maxWanted; s++) {
      const sp = spots[s];
      const wx = THREE.MathUtils.clamp(centerX + sp.dx, -worldHalfBound + 6, worldHalfBound - 6);
      const wz = THREE.MathUtils.clamp(centerZ + sp.dz, -worldHalfBound + 6, worldHalfBound - 6);
      if (checker && checker(wx, wz, 0.8)) continue;
      let blockedByStatic = false;
      for (let cIdx = 0; cIdx < colliders.length; cIdx++) {
        const c = colliders[cIdx];
        if (c.active === false) continue;
        if (wx >= c.minX - 0.8 && wx <= c.maxX + 0.8 && wz >= c.minZ - 0.8 && wz <= c.maxZ + 0.8) {
          blockedByStatic = true;
          break;
        }
      }
      if (blockedByStatic) continue;

      let chosen: ZombieEntity | null = null;
      for (let i = 0; i < this.entities.length; i++) {
        const e = this.entities[i];
        if (!e.activeInWorld && e.classId === sp.cls) {
          chosen = e;
          break;
        }
      }
      if (!chosen) continue;

      const yaw = ((s * 1.9) % (Math.PI * 2)) - Math.PI;
      chosen.spawnAt(wx, wz, yaw, yaw);
      chosen.aiState = 'IDLE';
      chosen.alertAggroTimer = 0;
      chosen.wanderOriginX = wx;
      chosen.wanderOriginZ = wz;
      chosen.wanderTargetX = THREE.MathUtils.clamp(wx + Math.cos(yaw) * 4.5, -worldHalfBound + 4, worldHalfBound - 4);
      chosen.wanderTargetZ = THREE.MathUtils.clamp(wz + Math.sin(yaw) * 4.5, -worldHalfBound + 4, worldHalfBound - 4);
      chosen.wanderTimer = 1.5 + (s % 4) * 0.7;
      chosen.rig.root.position.copy(chosen.position);
      chosen.rig.root.rotation.y = chosen.yaw;
      spawned++;
    }
    return spawned;
  }

  public updateMenuWanderers(
    dt: number,
    colliders: readonly BoxCollider[],
    worldHalfBound: number,
    worldPhysics?: WorldPhysicsManager,
    worldMinX = -worldHalfBound
  ): void {
    this.frameCounter++;
    this.activeWorldPhysics = worldPhysics ?? null;
    const voxelChecker = worldPhysics ? this.zombieVoxelChecker : undefined;

    for (let i = 0; i < this.entities.length; i++) {
      const z = this.entities[i];
      if (!z.activeInWorld) continue;

      z.aiState = 'IDLE';
      z.alertAggroTimer = 0;
      updateZombieAI(
        z,
        dt,
        this.menuSafeTarget,
        colliders,
        worldHalfBound,
        this.combat,
        voxelChecker,
        worldMinX
      );
      if (z.activeInWorld) {
        z.rig.root.position.copy(z.position);
        z.rig.root.rotation.y = z.yaw;
        updateZombieAnimation(z.rig, {
          state: z.animState,
          profile: z.stats.animationProfile,
          phase: z.animPhase,
          stateTime: z.animStateTime,
          speedRatio: z.speed / Math.max(0.1, z.stats.moveSpeed),
          deathDuration: 0.85,
          hitDuration: 0.24,
          attackDuration: z.stats.attackCooldown * 0.82
        });
      }
    }

    this.crowdSeparator.separate(this.entities);
    for (let i = 0; i < this.entities.length; i++) {
      const z = this.entities[i];
      if (!z.activeInWorld || !z.alive) continue;
      resolveZombieCollisions(
        z.position,
        z.activeHitRadius,
        colliders,
        worldHalfBound,
        this.menuSafeTarget,
        1.0,
        false,
        worldMinX
      );
      worldPhysics?.voxelBuildings.resolveTankCollision(z.position, z.activeHitRadius);
      z.rig.root.position.x = z.position.x;
      z.rig.root.position.z = z.position.z;
    }
  }

  public notifySoundEvent(soundPos: THREE.Vector3, radius: number): void {
    for (let i = 0; i < this.entities.length; i++) {
      alertZombieToSound(this.entities[i], soundPos, radius);
    }
  }

  public update(
    dt: number,
    tankPos: THREE.Vector3,
    colliders: readonly BoxCollider[],
    worldHalfBound: number,
    tankVx = 0,
    tankVz = 0,
    tankYaw = 0,
    tankSpeed = 0,
    worldPhysics?: WorldPhysicsManager,
    onTankCrushThud?: (intensity: number) => void,
    worldMinX = -worldHalfBound,
    dynamicVehicles?: readonly DynamicVehicleCollider[],
    onVehicleCrush?: (vehicleId: string, intensity: number) => void
  ): void {
    this.frameCounter++;
    this.combat.updateWindow(dt);
    this.activeWorldPhysics = worldPhysics ?? null;
    const voxelChecker = worldPhysics ? this.zombieVoxelChecker : undefined;

    const absTankSpeed = Math.abs(tankSpeed);
    const tankMoving = absTankSpeed >= 1.35;
    const cosHull = Math.cos(tankYaw);
    const sinHull = Math.sin(tankYaw);

    this.vocalTimer -= dt;
    this.bossRoarTimer -= dt;
    let nearestAliveDistSq = Infinity;
    let anyAttackingNear = false;
    let aliveBossNear = false;

    // Gradually reinforce up to targetActiveCount in Free Patrol mode
    if (this.autoReinforceEnabled) {
      this.reinforceTimer -= dt;
      let currentInWorld = 0;
      for (let i = 0; i < this.entities.length; i++) {
        if (this.entities[i].activeInWorld) currentInWorld++;
      }

      if (this.reinforceTimer <= 0 && currentInWorld < this.targetActiveCount) {
        this.reinforceTimer = 0.55;
        let spawnedBatch = 0;
        for (let i = 0; i < this.entities.length && currentInWorld < this.targetActiveCount && spawnedBatch < 2; i++) {
          const e = this.entities[i];
          if (e.activeInWorld) continue;
          if (this.spawner.spawnEntity(e, tankPos, colliders, worldHalfBound, 20.0, true, voxelChecker)) {
            currentInWorld++;
            spawnedBatch++;
          }
        }
      }
    }

    // Update each active zombie with distance-aware AI, tank track crushing & animation throttling
    for (let i = 0; i < this.entities.length; i++) {
      const z = this.entities[i];
      if (!z.activeInWorld) continue;

      const dx = z.position.x - tankPos.x;
      const dz = z.position.z - tankPos.z;
      const distSq = dx * dx + dz * dz;
      if (z.alive) {
        if (distSq < nearestAliveDistSq) nearestAliveDistSq = distSq;
        if (z.aiState === 'ATTACK' && distSq < 18 * 18) anyAttackingNear = true;
        if (z.isBoss && distSq < 55 * 55) aliveBossNear = true;
      }

      // Check oriented hull crush check EVERY frame when zombie is close to a moving vehicle
      if (tankMoving && z.alive && distSq < 20.0) {
        const lx = dx * cosHull - dz * sinHull;
        const lz = dx * sinHull + dz * cosHull;
        const crushHalfW = 1.72 + z.activeHitRadius * 0.4;
        const crushHalfL = 2.95 + z.activeHitRadius * 0.4;
        if (Math.abs(lx) <= crushHalfW && Math.abs(lz) <= crushHalfL) {
          if (z.isBoss || (z.classId === 'BRUTE' && z.hp > 140 && absTankSpeed < 9.0)) {
            // Heavy ram knocks Brute/Boss aside & deals crush trauma without instant kill
            const sideSign = lx >= 0 ? 1 : -1;
            z.knockbackVx = tankVx * 0.8 + cosHull * sideSign * 7.0;
            z.knockbackVz = tankVz * 0.8 - sinHull * sideSign * 7.0;
            if (z.hitFlashTimer <= 0.02) {
              this.damageSystem.applyPointDamage(z.damageTarget, z.isBoss ? 110 : 145, z.position);
              worldPhysics?.debris.spawnZombieCrushSplatter(z.position.x, z.position.z, tankVx, tankVz, true);
              onTankCrushThud?.(0.5);
            }
          } else {
            // Track crush kill!
            z.markCrushed();
            this.killedCount++;
            z.knockbackVx = tankVx * 0.3;
            z.knockbackVz = tankVz * 0.3;
            worldPhysics?.groundTrails.notifyZombieCrushed(z.position.x, z.position.z, tankYaw);
            worldPhysics?.debris.spawnZombieCrushSplatter(
              z.position.x,
              z.position.z,
              tankVx,
              tankVz,
              z.classId === 'BRUTE'
            );
            this.effectsPool.spawnTracerSpark(z.position);
            onTankCrushThud?.(z.classId === 'BRUTE' ? 0.55 : 0.24);
          }
        }
      }

      // Oriented hull crush check against secondary moving armored vehicles (GAZ Tigr support / evac / convoy)
      if (dynamicVehicles && z.alive) {
        for (let vIdx = 0; vIdx < dynamicVehicles.length; vIdx++) {
          const dv = dynamicVehicles[vIdx];
          if (!dv.isMoving || dv.id === 'player') continue;
          const vdx = z.position.x - dv.x;
          const vdz = z.position.z - dv.z;
          const vReach = dv.radius + 1.4;
          if (vdx * vdx + vdz * vdz > vReach * vReach) continue;

          const vCos = Math.cos(dv.yaw);
          const vSin = Math.sin(dv.yaw);
          const vlx = vdx * vCos - vdz * vSin;
          const vlz = vdx * vSin + vdz * vCos;
          const hitW = dv.halfW + z.activeHitRadius * 0.45;
          const hitL = dv.halfL + z.activeHitRadius * 0.45;
          if (Math.abs(vlx) <= hitW && Math.abs(vlz) <= hitL) {
            const absVSpeed = Math.abs(dv.speed);
            if (z.isBoss || (z.classId === 'BRUTE' && z.hp > 95) || absVSpeed < 3.4) {
              const sideSign = vlx >= 0 ? 1 : -1;
              z.knockbackVx = dv.vx * 0.75 + vCos * sideSign * 6.5;
              z.knockbackVz = dv.vz * 0.75 - vSin * sideSign * 6.5;
              if (z.hitFlashTimer <= 0.02) {
                this.damageSystem.applyPointDamage(
                  z.damageTarget,
                  z.isBoss ? 65 : 85,
                  z.position
                );
                worldPhysics?.debris.spawnZombieCrushSplatter(z.position.x, z.position.z, dv.vx, dv.vz, false);
                onVehicleCrush?.(dv.id, 0.42);
              }
            } else {
              z.markCrushed();
              this.killedCount++;
              z.knockbackVx = dv.vx * 0.32;
              z.knockbackVz = dv.vz * 0.32;
              worldPhysics?.groundTrails.notifySecondaryBloodyTires(
                dv.id,
                z.position.x,
                z.position.z,
                dv.yaw
              );
              worldPhysics?.debris.spawnZombieCrushSplatter(
                z.position.x,
                z.position.z,
                dv.vx,
                dv.vz,
                z.classId === 'BRUTE'
              );
              this.effectsPool.spawnTracerSpark(z.position);
              onVehicleCrush?.(dv.id, z.classId === 'BRUTE' ? 0.5 : 0.24);
            }
            break;
          }
        }
      }

      // LOD simplification at far distance (1-mesh proxy >26m keeps 200-zombie horde smooth)
      const wantProxy = distSq > 26 * 26 && !z.isBoss && z.aiState !== 'DEATH';
      if (z.lodProxy !== wantProxy) {
        z.lodProxy = wantProxy;
        z.rig.setProxyMode?.(wantProxy);
      }

      const wantDetail =
        !wantProxy && this.qualityConfig.allowDetailMeshes && distSq <= this.qualityConfig.detailDistanceSq;
      if (z.lodDetailed !== wantDetail) {
        z.lodDetailed = wantDetail;
        z.rig.setDetailVisible(wantDetail);
      }

      z.animAccumDt += dt;

      // Far zombies (> 45m) throttle AI/animation to every 3rd frame; mid (28..45m) every 2nd frame
      const updateStride = distSq > 45 * 45 ? 3 : distSq > 28 * 28 ? 2 : 1;
      const shouldStepThisFrame =
        z.aiState === 'HIT' ||
        z.aiState === 'DEATH' ||
        z.aiState === 'ATTACK' ||
        (this.frameCounter + z.animFrameOffset) % updateStride === 0;

      if (!shouldStepThisFrame) {
        continue;
      }

      const stepDt = Math.min(0.14, z.animAccumDt);
      z.animAccumDt = 0;

      updateZombieAI(z, stepDt, tankPos, colliders, worldHalfBound, this.combat, voxelChecker, worldMinX);

      if (z.activeInWorld) {
        z.rig.root.position.copy(z.position);
        z.rig.root.rotation.y = z.yaw;
        z.rig.setHitFlash(z.hitFlashTimer > 0, this.assets.hitFlashMat);

        if (!z.lodProxy) {
          updateZombieAnimation(z.rig, {
            state: z.animState,
            profile: z.stats.animationProfile,
            phase: z.animPhase,
            stateTime: z.animStateTime,
            speedRatio: z.speed / Math.max(0.1, z.stats.moveSpeed),
            deathDuration: 0.85,
            hitDuration: 0.24,
            attackDuration: z.stats.attackCooldown * 0.82
          });
        }
      }
    }

    // O(N) spatial-grid separation & horde cohesion
    this.crowdSeparator.separate(this.entities);
    for (let i = 0; i < this.entities.length; i++) {
      const z = this.entities[i];
      if (!z.activeInWorld || !z.alive) continue;
      resolveZombieCollisions(
        z.position,
        z.activeHitRadius,
        colliders,
        worldHalfBound,
        tankPos,
        2.35,
        tankMoving,
        worldMinX
      );
      worldPhysics?.voxelBuildings.resolveTankCollision(z.position, z.activeHitRadius);
      if (dynamicVehicles && dynamicVehicles.length > 0) {
        for (let vIdx = 0; vIdx < dynamicVehicles.length; vIdx++) {
          const dv = dynamicVehicles[vIdx];
          if (dv.id === 'player') continue;
          resolveCircleVsOrientedVehicle(z.position, z.activeHitRadius, dv, 0.12);
        }
      }
      z.rig.root.position.x = z.position.x;
      z.rig.root.position.z = z.position.z;
    }

    if (aliveBossNear && this.bossRoarTimer <= 0) {
      this.bossRoarTimer = 6.5;
      this.onZombieAudio?.('boss_roar');
    } else if (this.vocalTimer <= 0 && nearestAliveDistSq < 36 * 36) {
      this.vocalTimer = anyAttackingNear ? 1.65 : 2.9;
      this.onZombieAudio?.(anyAttackingNear ? 'aggro' : 'idle');
    }
  }

  public routRemainingForCutscene(): number {
    let cleared = 0;
    for (let i = 0; i < this.entities.length; i++) {
      const z = this.entities[i];
      if (z.activeInWorld && z.alive && !z.isBoss) {
        z.alive = false;
        z.damageTarget.alive = false;
        z.aiState = 'DEATH';
        z.deathTimer = 0;
        z.animState = 'death';
        z.animStateTime = 0;
        this.killedCount++;
        cleared++;
      }
    }
    return cleared;
  }

  public getTelemetrySummary(): ZombieTelemetrySummary {
    let aliveCount = 0;
    let activeCount = 0;
    for (let i = 0; i < this.entities.length; i++) {
      const z = this.entities[i];
      if (!z.activeInWorld || !z.alive) continue;
      aliveCount++;
      if (z.aiState === 'DETECT' || z.aiState === 'CHASE' || z.aiState === 'ATTACK' || z.aiState === 'HIT') {
        activeCount++;
      }
    }
    return {
      aliveCount,
      activeCount,
      killedCount: this.killedCount
    };
  }

  public getEntities(): readonly ZombieEntity[] {
    return this.entities;
  }

  public getAliveClassCounts(): Record<ZombieClassId, number> {
    const counts: Record<ZombieClassId, number> = {
      CIVILIAN: 0,
      SOLDIER: 0,
      POLICE: 0,
      RUNNER: 0,
      ARMORED: 0,
      BRUTE: 0
    };
    for (let i = 0; i < this.entities.length; i++) {
      const z = this.entities[i];
      if (z.activeInWorld && z.alive) {
        counts[z.classId]++;
      }
    }
    return counts;
  }

  public dispose(): void {
    for (let i = 0; i < this.entities.length; i++) {
      this.damageSystem.unregisterTarget(this.entities[i].id);
      this.entities[i].deactivate();
    }
    this.entities.length = 0;
    this.group.clear();
    this.assets.dispose();
  }
}
