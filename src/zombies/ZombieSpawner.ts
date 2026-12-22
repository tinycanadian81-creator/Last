import * as THREE from 'three';
import { BoxCollider } from '../core/types';
import { ZombieEntity } from './ZombieEntity';
import { hasLineOfSight, isPositionClearOfColliders } from './ZombieNavigation';
import { ZombieClassId } from './ZombieTypes';

interface SpawnAnchor {
  x: number;
  z: number;
  zone: 'intersection' | 'street' | 'building' | 'car' | 'ruin';
}

const CITY_SPAWN_ANCHORS: readonly SpawnAnchor[] = [
  // Prospekt Avtozavodtsev (West & East approaches from Tank spawn at (0, 2))
  { x: -24, z: 2.5, zone: 'street' },
  { x: 25, z: -1.5, zone: 'street' },
  { x: -38, z: -2.0, zone: 'street' },
  { x: 40, z: 3.0, zone: 'street' },
  { x: -50, z: 4.0, zone: 'street' },
  { x: 50, z: -3.5, zone: 'street' },

  // Central Square & DK Avtomobilestroiteley front steps
  { x: -12, z: -18, zone: 'street' },
  { x: 12, z: -18, zone: 'street' },
  { x: 0, z: -27, zone: 'building' },
  { x: -18, z: -28, zone: 'building' },
  { x: 18, z: -28, zone: 'building' },

  // Approaches around Twin Clock Towers (pr. Avtozavodtsev, 19 & 23)
  { x: -36, z: -14, zone: 'building' },
  { x: 36, z: -14, zone: 'building' },
  { x: -52, z: -24, zone: 'building' },
  { x: 52, z: -24, zone: 'building' },

  // Skver 250-letiya Miassa (South avenues & park walkways)
  { x: -20, z: 16, zone: 'ruin' },
  { x: 14, z: 22, zone: 'ruin' },
  { x: -6, z: 27, zone: 'street' },
  { x: 28, z: 22, zone: 'ruin' },
  { x: -30, z: 38, zone: 'street' },
  { x: 30, z: 38, zone: 'street' },

  // Intersections: ul. Romanenko (-61), ul. 8 Marta (+61), ul. Likhacheva (+51), North Drive (-76)
  { x: -61, z: -8, zone: 'intersection' },
  { x: -61, z: 14, zone: 'intersection' },
  { x: 61, z: -8, zone: 'intersection' },
  { x: 61, z: 14, zone: 'intersection' },
  { x: -61, z: -38, zone: 'intersection' },
  { x: 61, z: -38, zone: 'intersection' },
  { x: -61, z: 48, zone: 'intersection' },
  { x: 61, z: 48, zone: 'intersection' },
  { x: -18, z: 51, zone: 'street' },
  { x: 18, z: 51, zone: 'street' },
  { x: -24, z: -76, zone: 'street' },
  { x: 24, z: -76, zone: 'street' },

  // Behind Abandoned Cars & Rubble Clusters
  { x: -18, z: -7.5, zone: 'car' },
  { x: 19, z: 9.2, zone: 'car' },
  { x: -34, z: 9.0, zone: 'car' },
  { x: 35, z: -7.5, zone: 'car' },
  { x: -46, z: -17, zone: 'ruin' },
  { x: 46, z: 17, zone: 'ruin' },
  { x: -72, z: -12, zone: 'building' },
  { x: 72, z: -12, zone: 'building' },

  // Expanded Miass avenues, South ring, North bridges & Ural Factory approach
  { x: -92, z: 6, zone: 'street' },
  { x: 92, z: -6, zone: 'street' },
  { x: -112, z: 14, zone: 'street' },
  { x: 112, z: -14, zone: 'street' },
  { x: -86, z: 48, zone: 'building' },
  { x: 86, z: 48, zone: 'building' },
  { x: -40, z: 98, zone: 'street' },
  { x: 0, z: 98, zone: 'street' },
  { x: 40, z: 98, zone: 'street' },
  { x: -61, z: -64, zone: 'intersection' },
  { x: 61, z: -64, zone: 'intersection' },
  { x: -61, z: -78, zone: 'intersection' },
  { x: 61, z: -78, zone: 'intersection' },
  { x: 0, z: -98, zone: 'building' },
  { x: -34, z: -98, zone: 'building' },
  { x: 34, z: -98, zone: 'building' }
];

const STRATIFIED_20_BLOCK: readonly ZombieClassId[] = [
  'CIVILIAN', 'SOLDIER', 'POLICE', 'RUNNER', 'CIVILIAN',
  'ARMORED', 'CIVILIAN', 'RUNNER', 'SOLDIER', 'BRUTE',
  'CIVILIAN', 'POLICE', 'CIVILIAN', 'RUNNER', 'SOLDIER',
  'CIVILIAN', 'ARMORED', 'POLICE', 'SOLDIER', 'BRUTE'
];

/**
 * Stratified 260-slot roster so slots 0..19 contain all 6 zombie classes,
 * and slots 20..259 scale cleanly up to 260 simultaneous horde zombies.
 */
export const POOL_CLASS_ROSTER: readonly ZombieClassId[] = Array.from(
  { length: 260 },
  (_, idx) => STRATIFIED_20_BLOCK[idx % STRATIFIED_20_BLOCK.length]
);

export class ZombieSpawner {
  private anchorCursor = 0;
  private clusterCount = 0;

  public reset(): void {
    this.anchorCursor = 0;
    this.clusterCount = 0;
  }

  public findValidSpawnPoint(
    tankPos: THREE.Vector3,
    hitRadius: number,
    colliders: readonly BoxCollider[],
    worldHalfBound: number,
    minDistFromTank: number,
    preferOutOfSight: boolean,
    voxelChecker?: (x: number, z: number, radius: number) => boolean
  ): { x: number; z: number } | null {
    const totalAnchors = CITY_SPAWN_ANCHORS.length;
    const minDistSq = minDistFromTank * minDistFromTank;
    const maxPreferDistSq = 72 * 72;
    let fallbackPoint: { x: number; z: number } | null = null;

    for (let attempt = 0; attempt < totalAnchors; attempt++) {
      const idx = (this.anchorCursor + attempt) % totalAnchors;
      const anchor = CITY_SPAWN_ANCHORS[idx];

      // Tight cluster scatter (1.0m - 2.6m) around the street anchor so zombies spawn in packs
      const jitterAngle = ((this.clusterCount + attempt) * 2.39996) % (Math.PI * 2);
      const jitterR = 1.0 + ((this.clusterCount % 3) * 0.65);
      const x = THREE.MathUtils.clamp(
        anchor.x + Math.cos(jitterAngle) * jitterR,
        -worldHalfBound + 1.5,
        worldHalfBound - 1.5
      );
      const z = THREE.MathUtils.clamp(
        anchor.z + Math.sin(jitterAngle) * jitterR,
        -worldHalfBound + 1.5,
        worldHalfBound - 1.5
      );

      const dx = x - tankPos.x;
      const dz = z - tankPos.z;
      const distSq = dx * dx + dz * dz;
      if (distSq < minDistSq) continue;

      if (!isPositionClearOfColliders(x, z, hitRadius + 0.35, colliders, voxelChecker)) {
        continue;
      }

      if (!fallbackPoint) {
        fallbackPoint = { x, z };
      }

      if (distSq > maxPreferDistSq && attempt < totalAnchors - 6) {
        continue;
      }

      if (preferOutOfSight) {
        const visibleToPlayer =
          distSq < 26 * 26 && hasLineOfSight(x, z, tankPos.x, tankPos.z, colliders, voxelChecker);
        if (visibleToPlayer) {
          continue;
        }
      }

      this.clusterCount++;
      if (this.clusterCount % 4 === 0) {
        this.anchorCursor = (idx + 1) % totalAnchors;
      } else {
        this.anchorCursor = idx;
      }
      return { x, z };
    }

    if (fallbackPoint) {
      this.anchorCursor = (this.anchorCursor + 1) % totalAnchors;
    }
    return fallbackPoint;
  }

  public spawnEntity(
    entity: ZombieEntity,
    tankPos: THREE.Vector3,
    colliders: readonly BoxCollider[],
    worldHalfBound: number,
    minDistFromTank: number,
    preferOutOfSight: boolean,
    voxelChecker?: (x: number, z: number, radius: number) => boolean
  ): boolean {
    const pt = this.findValidSpawnPoint(
      tankPos,
      entity.stats.hitRadius,
      colliders,
      worldHalfBound,
      minDistFromTank,
      preferOutOfSight,
      voxelChecker
    );
    if (!pt) return false;

    const yawToTank = Math.atan2(-(tankPos.x - pt.x), -(tankPos.z - pt.z));
    const surroundAngle = ((entity.index * 2.39996) % (Math.PI * 2));
    entity.spawnAt(pt.x, pt.z, yawToTank, surroundAngle);
    return true;
  }
}
