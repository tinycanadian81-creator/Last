import * as THREE from 'three';
import { EffectsPool } from '../combat/EffectsPool';
import { BoxCollider } from '../core/types';
import { PlayerTank } from '../vehicles/PlayerTank';
import { ZombieEntity } from './ZombieEntity';
import { hasLineOfSight } from './ZombieNavigation';

export class ZombieCombat {
  private readonly tank: PlayerTank;
  private readonly effectsPool: EffectsPool;
  private readonly onTankHitShake: (intensity: number) => void;

  private readonly maxConcurrentAttackers = 4;
  private attackSlotWindowTimer = 0;
  private attackersThisWindow = 0;

  private readonly sparkPosScratch = new THREE.Vector3();

  constructor(
    tank: PlayerTank,
    effectsPool: EffectsPool,
    onTankHitShake: (intensity: number) => void
  ) {
    this.tank = tank;
    this.effectsPool = effectsPool;
    this.onTankHitShake = onTankHitShake;
  }

  public updateWindow(dt: number): void {
    this.attackSlotWindowTimer -= dt;
    if (this.attackSlotWindowTimer <= 0) {
      this.attackSlotWindowTimer = 0.45;
      this.attackersThisWindow = 0;
    }
  }

  public canReserveAttackSlot(): boolean {
    if (this.attackersThisWindow >= this.maxConcurrentAttackers) {
      return false;
    }
    this.attackersThisWindow++;
    return true;
  }

  public tryZombieAttackTank(
    zombie: ZombieEntity,
    tankPos: THREE.Vector3,
    colliders: readonly BoxCollider[],
    voxelChecker?: (x: number, z: number, radius: number) => boolean
  ): boolean {
    if (!zombie.alive || !zombie.activeInWorld) return false;
    const dx = tankPos.x - zombie.position.x;
    const dz = tankPos.z - zombie.position.z;
    const dist = Math.hypot(dx, dz);
    const maxReach = zombie.isBoss ? 5.25 : zombie.stats.attackRange + 0.45;
    if (dist > maxReach) return false;

    if (!hasLineOfSight(zombie.position.x, zombie.position.z, tankPos.x, tankPos.z, colliders, voxelChecker)) {
      return false;
    }

    const damageAmount = zombie.isBoss ? 24 : zombie.stats.damage;
    const applied = this.tank.applyDamage(damageAmount);
    if (applied > 0) {
      const impactIntensity = zombie.isBoss ? 0.48 : zombie.classId === 'BRUTE' ? 0.28 : 0.12;
      this.onTankHitShake(impactIntensity);

      // Subtle spark/impact point on tank perimeter facing attacker
      const nx = dist > 0.01 ? dx / dist : 0;
      const nz = dist > 0.01 ? dz / dist : 1;
      this.sparkPosScratch.set(
        tankPos.x - nx * 1.95,
        0.95,
        tankPos.z - nz * 1.95
      );
      this.effectsPool.spawnTracerSpark(this.sparkPosScratch);
    }
    return true;
  }

  public applyBlastImpulse(
    zombie: ZombieEntity,
    center: THREE.Vector3,
    impulseStrength: number
  ): void {
    const dx = zombie.position.x - center.x;
    const dz = zombie.position.z - center.z;
    const dist = Math.hypot(dx, dz);
    const nx = dist > 0.05 ? dx / dist : Math.cos(zombie.index * 1.7);
    const nz = dist > 0.05 ? dz / dist : Math.sin(zombie.index * 1.7);
    const resist = 1 - zombie.stats.knockbackResistance;
    const force = impulseStrength * resist;
    zombie.knockbackVx += nx * force;
    zombie.knockbackVz += nz * force;
  }

  public handleZombieDamaged(
    zombie: ZombieEntity,
    amount: number,
    hitPoint: THREE.Vector3
  ): void {
    zombie.hitFlashTimer = 0.12;
    zombie.alertAggroTimer = 16.0;

    // Apply blast wave knockback impulse away from hitPoint/explosion center
    const impulse = Math.min(18, 5.5 + amount * 0.14);
    this.applyBlastImpulse(zombie, hitPoint, impulse);

    if (zombie.alive && zombie.aiState !== 'DEATH') {
      // Heavy classes shrug off light stagger faster
      const hitDuration =
        zombie.classId === 'BRUTE'
          ? 0.1
          : zombie.classId === 'ARMORED'
          ? 0.14
          : 0.24;
      zombie.aiState = 'HIT';
      zombie.aiStateTimer = hitDuration;
      zombie.animState = 'hit';
      zombie.animStateTime = 0;
    }
  }

  public handleZombieKilled(
    zombie: ZombieEntity,
    hitPoint: THREE.Vector3
  ): void {
    zombie.hitFlashTimer = 0.14;
    this.applyBlastImpulse(zombie, hitPoint, 14.5);
    zombie.aiState = 'DEATH';
    zombie.deathTimer = 0;
    zombie.animState = 'death';
    zombie.animStateTime = 0;
  }
}
