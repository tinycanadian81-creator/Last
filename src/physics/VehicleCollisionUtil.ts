import * as THREE from 'three';
import { BoxCollider, DynamicVehicleCollider } from '../core/types';

export interface OrientedCollisionResult {
  collided: boolean;
  pushX: number;
  pushZ: number;
  normalX: number;
  normalZ: number;
}

/**
 * Resolves a circle of given radius against an oriented vehicle OBB (center x, z, yaw, halfW, halfL).
 * Mutates `pos.x` and `pos.z` to stay strictly outside the vehicle armor envelope!
 */
export function resolveCircleVsOrientedVehicle(
  pos: THREE.Vector3,
  radius: number,
  veh: DynamicVehicleCollider,
  extraMargin = 0.0
): boolean {
  const dx = pos.x - veh.x;
  const dz = pos.z - veh.z;
  const maxReach = Math.hypot(veh.halfW, veh.halfL) + radius + extraMargin;
  if (dx * dx + dz * dz >= maxReach * maxReach) {
    return false;
  }

  const cosY = Math.cos(veh.yaw);
  const sinY = Math.sin(veh.yaw);
  // World -> local (transpose of R_y(yaw))
  const lx = dx * cosY - dz * sinY;
  const lz = dx * sinY + dz * cosY;

  const hw = veh.halfW + extraMargin;
  const hl = veh.halfL + extraMargin;

  const clx = Math.max(-hw, Math.min(lx, hw));
  const clz = Math.max(-hl, Math.min(lz, hl));

  const diffLx = lx - clx;
  const diffLz = lz - clz;
  const distSq = diffLx * diffLx + diffLz * diffLz;

  if (distSq >= radius * radius) {
    return false;
  }

  let pushLx = 0;
  let pushLz = 0;

  if (distSq > 0.00001) {
    const dist = Math.sqrt(distSq);
    const overlap = radius - dist;
    pushLx = (diffLx / dist) * overlap;
    pushLz = (diffLz / dist) * overlap;
  } else {
    // Center is strictly inside OBB -> push toward nearest face
    const toSideX = hw - Math.abs(lx);
    const toSideZ = hl - Math.abs(lz);
    if (toSideX < toSideZ) {
      pushLx = (lx >= 0 ? 1 : -1) * (toSideX + radius);
    } else {
      pushLz = (lz >= 0 ? 1 : -1) * (toSideZ + radius);
    }
  }

  // Local -> world (R_y(yaw): x' = lx*cosY + lz*sinY, z' = -lx*sinY + lz*cosY)
  pos.x += pushLx * cosY + pushLz * sinY;
  pos.z += -pushLx * sinY + pushLz * cosY;
  return true;
}

/**
 * Checks whether a point/circle overlaps an oriented vehicle OBB (for steering probes).
 */
export function isCircleOverlappingOrientedVehicle(
  x: number,
  z: number,
  radius: number,
  veh: DynamicVehicleCollider
): boolean {
  const dx = x - veh.x;
  const dz = z - veh.z;
  const cosY = Math.cos(veh.yaw);
  const sinY = Math.sin(veh.yaw);
  const lx = dx * cosY - dz * sinY;
  const lz = dx * sinY + dz * cosY;
  const clx = Math.max(-veh.halfW, Math.min(lx, veh.halfW));
  const clz = Math.max(-veh.halfL, Math.min(lz, veh.halfL));
  const diffX = lx - clx;
  const diffZ = lz - clz;
  return diffX * diffX + diffZ * diffZ < radius * radius;
}

/**
 * Resolves a moving vehicle body represented as front + rear bumper spheres (matching a long 4x4 hull)
 * against static AABB BoxColliders so the front/rear overhangs never clip into walls or bridge rails!
 */
export function resolveHullEndSpheresVsBoxColliders(
  pos: THREE.Vector3,
  hullYaw: number,
  halfLengthOffset: number,
  sphereRadius: number,
  colliders: readonly BoxCollider[]
): boolean {
  let hit = false;
  const fwdX = -Math.sin(hullYaw);
  const fwdZ = -Math.cos(hullYaw);
  const rSq = sphereRadius * sphereRadius;

  for (const endSign of [-1, 0, 1]) {
    const off = endSign * halfLengthOffset;
    let sx = pos.x + fwdX * off;
    let sz = pos.z + fwdZ * off;
    let pushedX = 0;
    let pushedZ = 0;

    for (let i = 0; i < colliders.length; i++) {
      const c = colliders[i];
      if (c.active === false) continue;
      const closestX = Math.max(c.minX, Math.min(sx, c.maxX));
      const closestZ = Math.max(c.minZ, Math.min(sz, c.maxZ));
      const dx = sx - closestX;
      const dz = sz - closestZ;
      const distSq = dx * dx + dz * dz;
      if (distSq < rSq) {
        hit = true;
        if (distSq > 0.00001) {
          const dist = Math.sqrt(distSq);
          const overlap = sphereRadius - dist;
          const px = (dx / dist) * overlap;
          const pz = (dz / dist) * overlap;
          sx += px;
          sz += pz;
          pushedX += px;
          pushedZ += pz;
        } else {
          const toL = Math.abs(sx - c.minX);
          const toR = Math.abs(c.maxX - sx);
          const toT = Math.abs(sz - c.minZ);
          const toB = Math.abs(c.maxZ - sz);
          const m = Math.min(toL, toR, toT, toB);
          let px = 0;
          let pz = 0;
          if (m === toL) px = -(toL + sphereRadius);
          else if (m === toR) px = toR + sphereRadius;
          else if (m === toT) pz = -(toT + sphereRadius);
          else pz = toB + sphereRadius;
          sx += px;
          sz += pz;
          pushedX += px;
          pushedZ += pz;
        }
      }
    }
    if (pushedX !== 0 || pushedZ !== 0) {
      pos.x += pushedX;
      pos.z += pushedZ;
    }
  }
  return hit;
}
