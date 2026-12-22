import * as THREE from 'three';
import { BoxCollider } from '../core/types';
import { ZombieEntity } from './ZombieEntity';

export function hasLineOfSight(
  ax: number,
  az: number,
  bx: number,
  bz: number,
  colliders: readonly BoxCollider[],
  voxelChecker?: (x: number, z: number, radius: number) => boolean
): boolean {
  const dx = bx - ax;
  const dz = bz - az;
  const distSq = dx * dx + dz * dz;
  if (distSq < 0.0001) return true;

  for (let i = 0; i < colliders.length; i++) {
    const c = colliders[i];
    if (c.active === false) continue;

    // Only treat solid walls/large obstacles (>= ~1.5m wide) as LOS blockers
    const width = c.maxX - c.minX;
    const depth = c.maxZ - c.minZ;
    if (width < 1.5 && depth < 1.5) continue;

    let tMin = 0;
    let tMax = 1;

    if (Math.abs(dx) < 1e-6) {
      if (ax < c.minX || ax > c.maxX) continue;
    } else {
      const invDx = 1 / dx;
      let t1 = (c.minX - ax) * invDx;
      let t2 = (c.maxX - ax) * invDx;
      if (t1 > t2) {
        const tmp = t1;
        t1 = t2;
        t2 = tmp;
      }
      tMin = Math.max(tMin, t1);
      tMax = Math.min(tMax, t2);
      if (tMin > tMax) continue;
    }

    if (Math.abs(dz) < 1e-6) {
      if (az < c.minZ || az > c.maxZ) continue;
    } else {
      const invDz = 1 / dz;
      let t1 = (c.minZ - az) * invDz;
      let t2 = (c.maxZ - az) * invDz;
      if (t1 > t2) {
        const tmp = t1;
        t1 = t2;
        t2 = tmp;
      }
      tMin = Math.max(tMin, t1);
      tMax = Math.min(tMax, t2);
      if (tMin > tMax) continue;
    }

    if (tMin >= 0 && tMin <= 1) {
      return false;
    }
  }

  if (voxelChecker) {
    const dist = Math.sqrt(distSq);
    const steps = Math.min(24, Math.max(2, Math.ceil(dist / 2.2)));
    for (let s = 1; s < steps; s++) {
      const t = s / steps;
      if (voxelChecker(ax + dx * t, az + dz * t, 0.35)) {
        return false;
      }
    }
  }

  return true;
}

export function isPositionClearOfColliders(
  x: number,
  z: number,
  radius: number,
  colliders: readonly BoxCollider[],
  voxelChecker?: (x: number, z: number, radius: number) => boolean
): boolean {
  const rSq = radius * radius;
  for (let i = 0; i < colliders.length; i++) {
    const c = colliders[i];
    if (c.active === false) continue;
    const closestX = Math.max(c.minX, Math.min(x, c.maxX));
    const closestZ = Math.max(c.minZ, Math.min(z, c.maxZ));
    const dx = x - closestX;
    const dz = z - closestZ;
    if (dx * dx + dz * dz < rSq) {
      return false;
    }
  }
  if (voxelChecker && voxelChecker(x, z, radius)) {
    return false;
  }
  return true;
}

function probePointBlocked(
  x: number,
  z: number,
  radius: number,
  colliders: readonly BoxCollider[],
  worldHalfBound: number,
  voxelChecker?: (x: number, z: number, radius: number) => boolean,
  worldMinX = -worldHalfBound
): boolean {
  if (x < worldMinX || x > worldHalfBound || Math.abs(z) > worldHalfBound) return true;
  return !isPositionClearOfColliders(x, z, radius, colliders, voxelChecker);
}

/**
 * Lightweight city street & obstacle steering: tests forward probe and left/right whisker probes
 * so zombies steer smoothly around buildings, vehicles, and roadblocks without heavy pathfinding.
 */
export function computeSteerDirection(
  zx: number,
  zz: number,
  targetX: number,
  targetZ: number,
  radius: number,
  colliders: readonly BoxCollider[],
  worldHalfBound: number,
  outDir: THREE.Vector2,
  voxelChecker?: (x: number, z: number, radius: number) => boolean,
  worldMinX = -worldHalfBound
): THREE.Vector2 {
  const toX = targetX - zx;
  const toZ = targetZ - zz;
  const len = Math.hypot(toX, toZ);
  if (len < 0.001) {
    return outDir.set(0, 0);
  }

  const dirX = toX / len;
  const dirZ = toZ / len;
  const probeDist = Math.min(2.6, Math.max(1.2, len * 0.75));

  if (!probePointBlocked(zx + dirX * probeDist, zz + dirZ * probeDist, radius + 0.15, colliders, worldHalfBound, voxelChecker, worldMinX)) {
    return outDir.set(dirX, dirZ);
  }

  // Test symmetric whisker angles (±42°, ±80°, ±115°) to find open street route around obstacle
  const angles = [0.73, -0.73, 1.38, -1.38, 2.0, -2.0];
  let bestX = dirX;
  let bestZ = dirZ;
  let found = false;

  for (let i = 0; i < angles.length; i++) {
    const a = angles[i];
    const cos = Math.cos(a);
    const sin = Math.sin(a);
    const wx = dirX * cos - dirZ * sin;
    const wz = dirX * sin + dirZ * cos;
    if (!probePointBlocked(zx + wx * probeDist, zz + wz * probeDist, radius + 0.1, colliders, worldHalfBound, voxelChecker, worldMinX)) {
      bestX = wx;
      bestZ = wz;
      found = true;
      break;
    }
  }

  if (found) {
    return outDir.set(bestX, bestZ);
  }

  // Fallback: perpendicular slide
  return outDir.set(-dirZ, dirX);
}

export function resolveZombieCollisions(
  pos: THREE.Vector3,
  radius: number,
  colliders: readonly BoxCollider[],
  worldHalfBound: number,
  tankPos: THREE.Vector3,
  tankPushRadius: number,
  tankMoving = false,
  worldMinX = -worldHalfBound
): void {
  pos.x = THREE.MathUtils.clamp(pos.x, worldMinX, worldHalfBound);
  pos.z = THREE.MathUtils.clamp(pos.z, -worldHalfBound, worldHalfBound);

  const rSq = radius * radius;
  for (let i = 0; i < colliders.length; i++) {
    const c = colliders[i];
    if (c.active === false) continue;
    const closestX = Math.max(c.minX, Math.min(pos.x, c.maxX));
    const closestZ = Math.max(c.minZ, Math.min(pos.z, c.maxZ));
    const dx = pos.x - closestX;
    const dz = pos.z - closestZ;
    const distSq = dx * dx + dz * dz;
    if (distSq < rSq) {
      if (distSq > 0.00001) {
        const dist = Math.sqrt(distSq);
        const overlap = radius - dist;
        pos.x += (dx / dist) * overlap;
        pos.z += (dz / dist) * overlap;
      } else {
        // Inside AABB: push toward nearest edge
        const toLeft = Math.abs(pos.x - c.minX);
        const toRight = Math.abs(c.maxX - pos.x);
        const toTop = Math.abs(pos.z - c.minZ);
        const toBot = Math.abs(c.maxZ - pos.z);
        const minEdge = Math.min(toLeft, toRight, toTop, toBot);
        if (minEdge === toLeft) pos.x = c.minX - radius;
        else if (minEdge === toRight) pos.x = c.maxX + radius;
        else if (minEdge === toTop) pos.z = c.minZ - radius;
        else pos.z = c.maxZ + radius;
      }
    }
  }

  // Only push zombies outside stationary tank; moving tank runs right over and crushes them!
  if (!tankMoving) {
    const tdx = pos.x - tankPos.x;
    const tdz = pos.z - tankPos.z;
    const tDistSq = tdx * tdx + tdz * tdz;
    const minTankDist = tankPushRadius + radius * 0.65;
    if (tDistSq < minTankDist * minTankDist && tDistSq > 0.00001) {
      const tDist = Math.sqrt(tDistSq);
      const overlap = minTankDist - tDist;
      pos.x += (tdx / tDist) * overlap;
      pos.z += (tdz / tDist) * overlap;
    }
  }
}

/**
 * Lightweight O(N) spatial-grid separation pass covering the full Military Base -> Village -> Miass map
 * (-560..+176 x -168..+168) so up to 200 zombies spread naturally without stacking.
 */
export class ZombieCrowdSeparator {
  private readonly cols = 184;
  private readonly rows = 84;
  private readonly cellSize = 4.0;
  private readonly minX = -560.0;
  private readonly minZ = -168.0;
  private readonly heads: Int32Array;
  private readonly next: Int32Array;

  constructor(maxEntities: number) {
    this.heads = new Int32Array(this.cols * this.rows);
    this.next = new Int32Array(maxEntities);
  }

  public separate(entities: readonly ZombieEntity[]): void {
    this.heads.fill(-1);

    for (let i = 0; i < entities.length; i++) {
      const e = entities[i];
      if (!e.activeInWorld || !e.alive) {
        this.next[i] = -1;
        continue;
      }
      const cx = Math.max(0, Math.min(this.cols - 1, Math.floor((e.position.x - this.minX) / this.cellSize)));
      const cz = Math.max(0, Math.min(this.rows - 1, Math.floor((e.position.z - this.minZ) / this.cellSize)));
      const cell = cz * this.cols + cx;
      this.next[i] = this.heads[cell];
      this.heads[cell] = i;
    }

    for (let i = 0; i < entities.length; i++) {
      const a = entities[i];
      if (!a.activeInWorld || !a.alive) continue;

      const cx = Math.max(0, Math.min(this.cols - 1, Math.floor((a.position.x - this.minX) / this.cellSize)));
      const cz = Math.max(0, Math.min(this.rows - 1, Math.floor((a.position.z - this.minZ) / this.cellSize)));

      for (let dz = -1; dz <= 1; dz++) {
        const nz = cz + dz;
        if (nz < 0 || nz >= this.rows) continue;
        for (let dx = -1; dx <= 1; dx++) {
          const nx = cx + dx;
          if (nx < 0 || nx >= this.cols) continue;
          let j = this.heads[nz * this.cols + nx];
          while (j !== -1) {
            if (j > i) {
              const b = entities[j];
              const minSep = (a.activeHitRadius + b.activeHitRadius) * 0.58;
              const sdx = a.position.x - b.position.x;
              const sdz = a.position.z - b.position.z;
              const dSq = sdx * sdx + sdz * sdz;
              if (dSq < minSep * minSep && dSq > 0.00001) {
                const d = Math.sqrt(dSq);
                const push = (minSep - d) * 0.26;
                const px = (sdx / d) * push;
                const pz = (sdz / d) * push;
                a.position.x += px;
                a.position.z += pz;
                b.position.x -= px;
                b.position.z -= pz;
              } else if (dSq > minSep * minSep && dSq < 49.0) {
                // Horde cohesion: nearby zombies pull toward each other to form dense clumps!
                const d = Math.sqrt(dSq);
                const pull = Math.min(0.032, (d - minSep) * 0.0065);
                const px = (sdx / d) * pull;
                const pz = (sdz / d) * pull;
                a.position.x -= px;
                a.position.z -= pz;
                b.position.x += px;
                b.position.z += pz;
              }
            }
            j = this.next[j];
          }
        }
      }
    }
  }
}
