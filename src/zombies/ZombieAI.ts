import * as THREE from 'three';
import { BoxCollider } from '../core/types';
import { ZombieEntity } from './ZombieEntity';
import { computeSteerDirection, hasLineOfSight } from './ZombieNavigation';
import { ZombieCombat } from './ZombieCombat';

const steerScratch = new THREE.Vector2();

function wrapAngle(a: number): number {
  let angle = a;
  while (angle > Math.PI) angle -= Math.PI * 2;
  while (angle < -Math.PI) angle += Math.PI * 2;
  return angle;
}

function rotateToward(current: number, target: number, maxStep: number): number {
  const diff = wrapAngle(target - current);
  if (Math.abs(diff) <= maxStep) return target;
  return wrapAngle(current + Math.sign(diff) * maxStep);
}

export function alertZombieToSound(
  zombie: ZombieEntity,
  soundPos: THREE.Vector3,
  baseRadius: number
): void {
  if (!zombie.activeInWorld || !zombie.alive) return;
  if (zombie.aiState === 'DEATH' || zombie.aiState === 'ATTACK') return;

  const effectiveRadius = baseRadius * zombie.stats.hearingMultiplier;
  const dx = soundPos.x - zombie.position.x;
  const dz = soundPos.z - zombie.position.z;
  if (dx * dx + dz * dz <= effectiveRadius * effectiveRadius) {
    zombie.alertAggroTimer = Math.max(zombie.alertAggroTimer, 11.0);
    if (zombie.aiState === 'IDLE') {
      zombie.aiState = 'DETECT';
      zombie.aiStateTimer = zombie.classId === 'RUNNER' ? 0.16 : 0.34;
    }
  }
}

export function updateZombieAI(
  zombie: ZombieEntity,
  dt: number,
  tankPos: THREE.Vector3,
  colliders: readonly BoxCollider[],
  worldHalfBound: number,
  combat: ZombieCombat,
  voxelChecker?: (x: number, z: number, radius: number) => boolean,
  worldMinX = -worldHalfBound
): void {
  if (!zombie.activeInWorld) return;

  if (zombie.hitFlashTimer > 0) {
    zombie.hitFlashTimer = Math.max(0, zombie.hitFlashTimer - dt);
  }
  if (zombie.attackCooldownTimer > 0) {
    zombie.attackCooldownTimer = Math.max(0, zombie.attackCooldownTimer - dt);
  }
  if (zombie.alertAggroTimer > 0) {
    zombie.alertAggroTimer = Math.max(0, zombie.alertAggroTimer - dt);
  }

  // Apply decaying blast/impact knockback velocity for any living or dying zombie
  if (Math.abs(zombie.knockbackVx) > 0.04 || Math.abs(zombie.knockbackVz) > 0.04) {
    zombie.position.x += zombie.knockbackVx * dt;
    zombie.position.z += zombie.knockbackVz * dt;
    const damp = Math.exp(-7.5 * dt);
    zombie.knockbackVx *= damp;
    zombie.knockbackVz *= damp;
  } else {
    zombie.knockbackVx = 0;
    zombie.knockbackVz = 0;
  }

  if (zombie.aiState === 'DEATH') {
    zombie.deathTimer += dt;
    zombie.animState = 'death';
    zombie.animStateTime = zombie.deathTimer;
    zombie.speed = 0;
    if (zombie.deathTimer >= 1.35) {
      zombie.deactivate();
    }
    return;
  }

  if (!zombie.alive) {
    zombie.aiState = 'DEATH';
    zombie.deathTimer = 0;
    zombie.animState = 'death';
    zombie.animStateTime = 0;
    return;
  }

  const dxTank = tankPos.x - zombie.position.x;
  const dzTank = tankPos.z - zombie.position.z;
  const distToTankSq = dxTank * dxTank + dzTank * dzTank;
  const distToTank = Math.sqrt(distToTankSq);
  const desiredYawToTank = Math.atan2(-dxTank, -dzTank);

  if (zombie.aiState === 'HIT') {
    zombie.aiStateTimer -= dt;
    zombie.animState = 'hit';
    zombie.animStateTime += dt;
    zombie.speed = 0;
    if (zombie.aiStateTimer <= 0) {
      zombie.aiState = 'CHASE';
      zombie.alertAggroTimer = Math.max(zombie.alertAggroTimer, 14.0);
      zombie.animStateTime = 0;
    }
    return;
  }

  if (zombie.aiState === 'IDLE') {
    zombie.speed = 0;
    // Check visual detection of tank
    if (
      distToTank <= zombie.stats.detectionRange &&
      hasLineOfSight(zombie.position.x, zombie.position.z, tankPos.x, tankPos.z, colliders, voxelChecker)
    ) {
      zombie.aiState = 'DETECT';
      zombie.aiStateTimer = zombie.classId === 'RUNNER' ? 0.14 : 0.32;
      zombie.alertAggroTimer = 10.0;
      zombie.animState = 'idle';
      zombie.animStateTime = 0;
      return;
    }

    // Slow local street patrol / idle wander
    zombie.wanderTimer -= dt;
    const wdx = zombie.wanderTargetX - zombie.position.x;
    const wdz = zombie.wanderTargetZ - zombie.position.z;
    const wDist = Math.hypot(wdx, wdz);

    if (wDist > 0.45) {
      const patrolSpeed = zombie.stats.moveSpeed * 0.36;
      const moveX = (wdx / wDist) * patrolSpeed;
      const moveZ = (wdz / wDist) * patrolSpeed;
      zombie.position.x += moveX * dt;
      zombie.position.z += moveZ * dt;
      zombie.yaw = rotateToward(zombie.yaw, Math.atan2(-wdx, -wdz), 3.2 * dt);
      zombie.speed = patrolSpeed;
      zombie.animState = 'walk';
      zombie.animPhase += dt * patrolSpeed * 2.2;
    } else {
      zombie.animState = 'idle';
      zombie.animPhase += dt * 1.9;
      zombie.animStateTime += dt;
      if (zombie.wanderTimer <= 0) {
        const angle = (zombie.index * 2.17 + zombie.animPhase * 0.35) % (Math.PI * 2);
        const r = 2.5 + (zombie.index % 4) * 1.1;
        zombie.wanderTargetX = THREE.MathUtils.clamp(
          zombie.wanderOriginX + Math.cos(angle) * r,
          worldMinX,
          worldHalfBound
        );
        zombie.wanderTargetZ = THREE.MathUtils.clamp(
          zombie.wanderOriginZ + Math.sin(angle) * r,
          -worldHalfBound,
          worldHalfBound
        );
        zombie.wanderTimer = 3.2 + (zombie.index % 4) * 0.9;
      }
    }
    return;
  }

  if (zombie.aiState === 'DETECT') {
    zombie.aiStateTimer -= dt;
    zombie.yaw = rotateToward(zombie.yaw, desiredYawToTank, 7.0 * dt);
    zombie.animState = 'idle';
    zombie.animPhase += dt * 3.0;
    zombie.speed = 0;
    if (zombie.aiStateTimer <= 0) {
      zombie.aiState = 'CHASE';
      zombie.animStateTime = 0;
    }
    return;
  }

  if (zombie.aiState === 'ATTACK') {
    zombie.yaw = rotateToward(zombie.yaw, desiredYawToTank, 8.0 * dt);
    zombie.speed = 0;
    zombie.animState = 'attack';
    zombie.animStateTime += dt;

    // Trigger melee strike at windup moment if tank is still within reach and LOS is clear
    if (!zombie.attackHitSent && zombie.animStateTime >= zombie.stats.attackWindupSec) {
      zombie.attackHitSent = true;
      combat.tryZombieAttackTank(zombie, tankPos, colliders, voxelChecker);
    }

    if (zombie.animStateTime >= zombie.stats.attackCooldown * 0.82) {
      if (
        distToTank <= zombie.stats.attackRange + 0.35 &&
        hasLineOfSight(zombie.position.x, zombie.position.z, tankPos.x, tankPos.z, colliders, voxelChecker)
      ) {
        // Ready for next attack cycle or wait cooldown
        zombie.attackCooldownTimer = Math.max(0.25, zombie.stats.attackCooldown - zombie.animStateTime);
        zombie.aiState = 'CHASE';
        zombie.animStateTime = 0;
      } else {
        zombie.aiState = 'CHASE';
        zombie.animStateTime = 0;
      }
    }
    return;
  }

  // CHASE state: surround tank & avoid obstacles
  if (
    distToTank > zombie.stats.detectionRange * 1.95 &&
    zombie.alertAggroTimer <= 0
  ) {
    zombie.aiState = 'IDLE';
    zombie.wanderOriginX = zombie.position.x;
    zombie.wanderOriginZ = zombie.position.z;
    zombie.wanderTargetX = zombie.position.x;
    zombie.wanderTargetZ = zombie.position.z;
    zombie.wanderTimer = 1.8;
    return;
  }

  // Check transition to ATTACK
  const effectiveAttackRange = zombie.isBoss ? 4.8 : zombie.stats.attackRange;
  if (
    distToTank <= effectiveAttackRange &&
    zombie.attackCooldownTimer <= 0 &&
    hasLineOfSight(zombie.position.x, zombie.position.z, tankPos.x, tankPos.z, colliders, voxelChecker) &&
    combat.canReserveAttackSlot()
  ) {
    zombie.aiState = 'ATTACK';
    zombie.attackHitSent = false;
    zombie.animState = 'attack';
    zombie.animStateTime = 0;
    zombie.speed = 0;
    return;
  }

  // Converge directly toward the tank so zombies coalesce into dense hordes
  const targetX = tankPos.x;
  const targetZ = tankPos.z;

  const steer = computeSteerDirection(
    zombie.position.x,
    zombie.position.z,
    targetX,
    targetZ,
    zombie.activeHitRadius,
    colliders,
    worldHalfBound,
    steerScratch,
    voxelChecker,
    worldMinX
  );

  const isSlowShambler = zombie.aggroBehavior === 'slow' && !zombie.isBoss;
  const isAggressiveRush = zombie.aggroBehavior === 'aggressive' && !zombie.isBoss && zombie.classId !== 'BRUTE';
  const isRunning =
    !isSlowShambler &&
    (zombie.classId === 'RUNNER' ||
      zombie.isBoss ||
      (isAggressiveRush && zombie.alertAggroTimer > 0 && distToTank <= 42) ||
      ((zombie.classId === 'SOLDIER' || zombie.classId === 'POLICE') &&
        zombie.alertAggroTimer > 0 &&
        distToTank <= 22));
  const moveSpeed = zombie.isBoss
    ? 2.25
    : isSlowShambler
    ? zombie.stats.moveSpeed * 0.58
    : isRunning
    ? zombie.stats.moveSpeed * zombie.stats.runSpeedMultiplier * (isAggressiveRush ? 1.18 : 1.0)
    : zombie.stats.moveSpeed;

  zombie.position.x += steer.x * moveSpeed * dt;
  zombie.position.z += steer.y * moveSpeed * dt;
  zombie.speed = moveSpeed;

  const moveYaw = Math.atan2(-steer.x, -steer.y);
  zombie.yaw = rotateToward(zombie.yaw, moveYaw, 5.5 * dt);

  zombie.animState = isRunning ? 'run' : 'walk';
  const animRate = zombie.classId === 'BRUTE' ? 1.8 : isRunning ? 2.65 : 2.35;
  zombie.animPhase += dt * moveSpeed * animRate;
}
