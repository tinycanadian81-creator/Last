import * as THREE from 'three';
import { EffectsPool } from '../combat/EffectsPool';
import { TeardownDebrisSystem } from './TeardownDebrisSystem';

export interface VoxelBuildingSpec {
  id: string;
  x: number;
  z: number;
  w: number;
  d: number;
  h: number;
  baseY?: number;
  color: number;
  damaged?: boolean;
  onStructuralCollapse?: (center: THREE.Vector3) => void;
}

interface VoxelRecord {
  buildingIdx: number;
  gx: number;
  gy: number;
  gz: number;
  wx: number;
  wy: number;
  wz: number;
  sx: number;
  sy: number;
  sz: number;
  baseColor: number;
  hp: number;
  maxHp: number;
  alive: boolean;
  scorched: boolean;
}

interface BuildingGrid {
  spec: VoxelBuildingSpec;
  baseY: number;
  minX: number;
  maxX: number;
  minZ: number;
  maxZ: number;
  maxY: number;
  nx: number;
  ny: number;
  nz: number;
  cellW: number;
  cellH: number;
  cellD: number;
  gridToVoxel: Int32Array;
  initialGroundCount: number;
  collapsedAll: boolean;
}

export interface VoxelExplosionOutcome {
  voxelsDestroyed: number;
  voxelsDamaged: number;
  collapsedClusters: number;
}

/**
 * Teardown-inspired 3D voxel building destruction engine:
 * - Divides Miass buildings into colored structural voxels (walls, windows, cornices, floor slabs, roof)
 * - Carves blast craters with scorched rims & flying colored voxel debris
 * - Runs BFS flood-fill structural connectivity from ground level (gy=0) on every hit,
 *   collapsing unsupported overhangs, upper floors, or weakened buildings into tumbling rubble!
 */
export class VoxelBuildingSystem {
  public readonly group = new THREE.Group();

  private readonly buildings: BuildingGrid[] = [];
  private readonly voxels: VoxelRecord[] = [];
  private readonly voxelInst: THREE.InstancedMesh;
  private readonly geometry: THREE.BufferGeometry;
  private readonly material: THREE.Material;

  // Reusable BFS buffers (pre-allocated to max grid volume so 0 GC during explosions)
  private bfsVisited: Uint8Array;
  private bfsQueue: Int32Array;

  private readonly objScratch = new THREE.Object3D();
  private readonly colorScratch = new THREE.Color();
  private readonly zeroMatrix = new THREE.Matrix4().makeScale(0, 0, 0);
  private readonly collapseCenterScratch = new THREE.Vector3();

  private totalDestroyedVoxels = 0;

  constructor(specs: readonly VoxelBuildingSpec[]) {
    this.geometry = new THREE.BoxGeometry(1, 1, 1);
    this.material = new THREE.MeshLambertMaterial({ color: 0xffffff });

    let maxGridVolume = 1;

    for (let bIdx = 0; bIdx < specs.length; bIdx++) {
      const spec = specs[bIdx];
      const baseY = spec.baseY ?? 0.22;
      const nx = Math.max(4, Math.min(10, Math.round(spec.w / 2.4)));
      const nz = Math.max(4, Math.min(8, Math.round(spec.d / 2.4)));
      const ny = Math.max(3, Math.min(9, Math.round(spec.h / 2.5)));

      const cellW = spec.w / nx;
      const cellD = spec.d / nz;
      const cellH = spec.h / ny;

      const minX = spec.x - spec.w * 0.5;
      const maxX = spec.x + spec.w * 0.5;
      const minZ = spec.z - spec.d * 0.5;
      const maxZ = spec.z + spec.d * 0.5;
      const maxY = baseY + spec.h;

      const volume = nx * ny * nz;
      if (volume > maxGridVolume) maxGridVolume = volume;
      const gridToVoxel = new Int32Array(volume);
      gridToVoxel.fill(-1);

      let groundCount = 0;
      const midSlabY = Math.floor(ny * 0.5);

      for (let gy = 0; gy < ny; gy++) {
        for (let gz = 0; gz < nz; gz++) {
          for (let gx = 0; gx < nx; gx++) {
            const isOuterX = gx === 0 || gx === nx - 1;
            const isOuterZ = gz === 0 || gz === nz - 1;
            const isRoof = gy === ny - 1;
            const isMidSlab = gy === midSlabY && (gx % 2 === 0 || gz % 2 === 0);
            const isInteriorPillar =
              gy < ny - 1 &&
              gx === Math.floor(nx * 0.5) &&
              gz === Math.floor(nz * 0.5);

            // Hollow interior rooms (Teardown feel!) with exterior walls, roof, mid-floor slab & center column
            if (!isOuterX && !isOuterZ && !isRoof && !isMidSlab && !isInteriorPillar) {
              continue;
            }

            // Pre-damaged buildings have a missing upper corner notch
            if (
              spec.damaged &&
              gy >= ny - 2 &&
              gx <= 1 &&
              gz >= nz - 2
            ) {
              continue;
            }

            const wx = minX + (gx + 0.5) * cellW;
            const wy = baseY + (gy + 0.5) * cellH;
            const wz = minZ + (gz + 0.5) * cellD;

            // Assign realistic Teardown voxel material/color & strength (solid masonry + floor cornices; facade windows/balconies overlay cleanly)
            const isCorner = isOuterX && isOuterZ;
            const isFloorBand = gy > 0 && gy % 2 === 0;

            let colorHex = spec.color;
            let voxelHp = 52;

            if (isRoof) {
              colorHex = (gx + gz) % 2 === 0 ? 0x353c42 : 0x2c3238;
              voxelHp = 48;
            } else if (gy === 0) {
              // Rusticated darker concrete plinth base (storefront bays can be breached by heavy armor ram)
              const isBreachableBay =
                !isCorner &&
                !spec.id.startsWith('twin_tower') &&
                ((isOuterX && gz % 2 === 1) || (isOuterZ && gx % 2 === 1));
              colorHex = this.darkenHex(spec.color, isBreachableBay ? 0.64 : 0.76);
              voxelHp = isBreachableBay ? 28 : 65;
            } else {
              // Subtle horizontal floor band + brick/panel weathering without black vertical stripes
              const hash = ((gx * 37 + gy * 17 + gz * 53 + bIdx * 13) % 11) - 5;
              const bandShift = isFloorBand ? 0.032 : -0.018;
              colorHex = this.jitterHex(spec.color, bandShift + hash * 0.012);
              voxelHp = isCorner ? 64 : 46;
            }

            const vIdx = this.voxels.length;
            gridToVoxel[(gy * nz + gz) * nx + gx] = vIdx;
            if (gy === 0) groundCount++;

            this.voxels.push({
              buildingIdx: bIdx,
              gx,
              gy,
              gz,
              wx,
              wy,
              wz,
              sx: cellW * 0.995,
              sy: cellH * 0.995,
              sz: cellD * 0.995,
              baseColor: colorHex,
              hp: voxelHp,
              maxHp: voxelHp,
              alive: true,
              scorched: false
            });
          }
        }
      }

      this.buildings.push({
        spec,
        baseY,
        minX,
        maxX,
        minZ,
        maxZ,
        maxY,
        nx,
        ny,
        nz,
        cellW,
        cellH,
        cellD,
        gridToVoxel,
        initialGroundCount: Math.max(1, groundCount),
        collapsedAll: false
      });
    }

    this.bfsVisited = new Uint8Array(maxGridVolume);
    this.bfsQueue = new Int32Array(maxGridVolume);

    this.voxelInst = new THREE.InstancedMesh(
      this.geometry,
      this.material,
      Math.max(1, this.voxels.length)
    );
    this.voxelInst.castShadow = true;
    this.voxelInst.receiveShadow = true;
    this.voxelInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);

    this.syncAllVoxelsToInstanceMesh();
    this.group.add(this.voxelInst);
  }

  private syncAllVoxelsToInstanceMesh(): void {
    for (let i = 0; i < this.voxels.length; i++) {
      const v = this.voxels[i];
      v.hp = v.maxHp;
      v.alive = true;
      v.scorched = false;
      this.objScratch.position.set(v.wx, v.wy, v.wz);
      this.objScratch.rotation.set(0, 0, 0);
      this.objScratch.scale.set(v.sx, v.sy, v.sz);
      this.objScratch.updateMatrix();
      this.voxelInst.setMatrixAt(i, this.objScratch.matrix);
      this.colorScratch.setHex(v.baseColor);
      this.voxelInst.setColorAt(i, this.colorScratch);
    }
    this.voxelInst.instanceMatrix.needsUpdate = true;
    if (this.voxelInst.instanceColor) this.voxelInst.instanceColor.needsUpdate = true;
  }

  public setShadowCastingEnabled(enabled: boolean): void {
    this.voxelInst.castShadow = enabled;
  }

  public reset(): void {
    this.totalDestroyedVoxels = 0;
    for (let i = 0; i < this.buildings.length; i++) {
      this.buildings[i].collapsedAll = false;
    }
    this.syncAllVoxelsToInstanceMesh();
  }

  public getDestroyedVoxelCount(): number {
    return this.totalDestroyedVoxels;
  }

  /**
   * Sweeps shell segment against active building voxels for exact Teardown hit points.
   */
  public findSegmentHit(
    start: THREE.Vector3,
    end: THREE.Vector3,
    shellRadius: number,
    outHit: THREE.Vector3
  ): boolean {
    const dx = end.x - start.x;
    const dy = end.y - start.y;
    const dz = end.z - start.z;
    const dist = Math.hypot(dx, dy, dz);
    const steps = Math.max(1, Math.ceil(dist / 0.75));

    for (let s = 1; s <= steps; s++) {
      const t = s / steps;
      const px = start.x + dx * t;
      const py = start.y + dy * t;
      const pz = start.z + dz * t;

      for (let bIdx = 0; bIdx < this.buildings.length; bIdx++) {
        const b = this.buildings[bIdx];
        if (b.collapsedAll) continue;
        if (
          px < b.minX - shellRadius ||
          px > b.maxX + shellRadius ||
          pz < b.minZ - shellRadius ||
          pz > b.maxZ + shellRadius ||
          py < b.baseY - shellRadius ||
          py > b.maxY + shellRadius
        ) {
          continue;
        }

        const gx = Math.max(0, Math.min(b.nx - 1, Math.floor((px - b.minX) / b.cellW)));
        const gy = Math.max(0, Math.min(b.ny - 1, Math.floor((py - b.baseY) / b.cellH)));
        const gz = Math.max(0, Math.min(b.nz - 1, Math.floor((pz - b.minZ) / b.cellD)));
        const vIdx = b.gridToVoxel[(gy * b.nz + gz) * b.nx + gx];
        if (vIdx !== -1 && this.voxels[vIdx].alive) {
          outHit.set(px, py, pz);
          return true;
        }
      }
    }
    return false;
  }

  /**
   * Resolves circle-vs-voxel-column collision at tank height (gy 0..1) so the tank can
   * drive directly through blown-out holes, smash weak storefront bays at speed, and
   * navigate collapsed buildings!
   */
  public resolveTankCollision(
    pos: THREE.Vector3,
    tankRadius: number,
    absSpeed = 0,
    debris?: TeardownDebrisSystem,
    effectsPool?: EffectsPool,
    onCrushBump?: (intensity: number) => void,
    allowBreach = true
  ): boolean {
    let hit = false;
    const rSq = tankRadius * tankRadius;
    const canBreachWeak = allowBreach && absSpeed >= 8.0 && debris !== undefined;
    let breachedDirty = false;
    const breachedBuildings: number[] = [];

    for (let bIdx = 0; bIdx < this.buildings.length; bIdx++) {
      const b = this.buildings[bIdx];
      if (b.collapsedAll) continue;
      if (
        pos.x + tankRadius < b.minX ||
        pos.x - tankRadius > b.maxX ||
        pos.z + tankRadius < b.minZ ||
        pos.z - tankRadius > b.maxZ
      ) {
        continue;
      }

      const gxMin = Math.max(0, Math.floor((pos.x - tankRadius - b.minX) / b.cellW));
      const gxMax = Math.min(b.nx - 1, Math.floor((pos.x + tankRadius - b.minX) / b.cellW));
      const gzMin = Math.max(0, Math.floor((pos.z - tankRadius - b.minZ) / b.cellD));
      const gzMax = Math.min(b.nz - 1, Math.floor((pos.z + tankRadius - b.minZ) / b.cellD));
      const maxCheckGy = Math.min(b.ny - 1, 1);

      let destroyedInBuilding = 0;
      let colorDirty = false;
      const ramDamage =
        allowBreach && absSpeed >= 8.5 && !b.spec.id.startsWith('twin_tower') ? absSpeed * 3.0 : 0;

      for (let gz = gzMin; gz <= gzMax; gz++) {
        for (let gx = gxMin; gx <= gxMax; gx++) {
          let blocked = false;
          let columnBreakable = canBreachWeak;
          for (let gy = 0; gy <= maxCheckGy; gy++) {
            const vIdx = b.gridToVoxel[(gy * b.nz + gz) * b.nx + gx];
            if (vIdx !== -1 && this.voxels[vIdx].alive) {
              blocked = true;
              if (this.voxels[vIdx].hp > 32) {
                columnBreakable = false;
              }
            }
          }
          if (!blocked) continue;

          const cMinX = b.minX + gx * b.cellW;
          const cMaxX = cMinX + b.cellW;
          const cMinZ = b.minZ + gz * b.cellD;
          const cMaxZ = cMinZ + b.cellD;

          const closestX = Math.max(cMinX, Math.min(pos.x, cMaxX));
          const closestZ = Math.max(cMinZ, Math.min(pos.z, cMaxZ));
          const dx = pos.x - closestX;
          const dz = pos.z - closestZ;
          const distSq = dx * dx + dz * dz;
          if (distSq < rSq && distSq > 0.00001) {
            if (columnBreakable && debris) {
              for (let gy = 0; gy <= maxCheckGy; gy++) {
                const vIdx = b.gridToVoxel[(gy * b.nz + gz) * b.nx + gx];
                if (vIdx !== -1 && this.voxels[vIdx].alive) {
                  const v = this.voxels[vIdx];
                  v.alive = false;
                  this.voxelInst.setMatrixAt(vIdx, this.zeroMatrix);
                  breachedDirty = true;
                  destroyedInBuilding++;
                  this.totalDestroyedVoxels++;
                  const sub = Math.min(0.95, v.sx * 0.45);
                  for (let c = 0; c < 2; c++) {
                    debris.spawnVoxelChunk(
                      v.wx,
                      v.wy,
                      v.wz,
                      -dx * 3.5 + (Math.random() - 0.5) * 6,
                      2.8 + Math.random() * 5.0,
                      -dz * 3.5 + (Math.random() - 0.5) * 6,
                      sub,
                      sub * 0.85,
                      sub,
                      v.baseColor,
                      14.0
                    );
                  }
                }
              }
              onCrushBump?.(0.45);
              continue;
            }

            if (ramDamage > 0 && debris) {
              let brokeAny = false;
              for (let gy = 0; gy <= maxCheckGy; gy++) {
                const vIdx = b.gridToVoxel[(gy * b.nz + gz) * b.nx + gx];
                if (vIdx !== -1 && this.voxels[vIdx].alive) {
                  const v = this.voxels[vIdx];
                  v.hp -= ramDamage;
                  if (v.hp <= 0) {
                    v.alive = false;
                    this.voxelInst.setMatrixAt(vIdx, this.zeroMatrix);
                    breachedDirty = true;
                    destroyedInBuilding++;
                    this.totalDestroyedVoxels++;
                    brokeAny = true;
                    const sub = Math.min(0.95, v.sx * 0.45);
                    for (let c = 0; c < 2; c++) {
                      debris.spawnVoxelChunk(
                        v.wx,
                        v.wy,
                        v.wz,
                        -dx * 3.5 + (Math.random() - 0.5) * 6,
                        2.8 + Math.random() * 5.0,
                        -dz * 3.5 + (Math.random() - 0.5) * 6,
                        sub,
                        sub * 0.85,
                        sub,
                        v.baseColor,
                        14.0
                      );
                    }
                  } else if (!v.scorched) {
                    v.scorched = true;
                    this.colorScratch.setHex(this.darkenHex(v.baseColor, 0.58));
                    this.voxelInst.setColorAt(vIdx, this.colorScratch);
                    colorDirty = true;
                  }
                }
              }
              if (brokeAny) {
                onCrushBump?.(0.48);
                continue;
              }
            }

            const dist = Math.sqrt(distSq);
            const overlap = tankRadius - dist;
            pos.x += (dx / dist) * overlap;
            pos.z += (dz / dist) * overlap;
            hit = true;
          }
        }
      }

      if (colorDirty && this.voxelInst.instanceColor) {
        this.voxelInst.instanceColor.needsUpdate = true;
      }

      if (destroyedInBuilding > 0) {
        breachedBuildings.push(bIdx);
      }
    }

    if (breachedDirty) {
      for (let i = 0; i < breachedBuildings.length; i++) {
        const b = this.buildings[breachedBuildings[i]];
        this.runStructuralSupportCollapse(b, pos, debris!, effectsPool);
      }
      this.voxelInst.instanceMatrix.needsUpdate = true;
    }

    return hit;
  }

  /**
   * Checks whether a ground point (zombie steering/LOS) is blocked by standing ground voxels.
   */
  public isPointBlocked(x: number, z: number, radius: number): boolean {
    const rSq = radius * radius;
    for (let bIdx = 0; bIdx < this.buildings.length; bIdx++) {
      const b = this.buildings[bIdx];
      if (b.collapsedAll) continue;
      if (
        x + radius < b.minX ||
        x - radius > b.maxX ||
        z + radius < b.minZ ||
        z - radius > b.maxZ
      ) {
        continue;
      }

      const gxMin = Math.max(0, Math.floor((x - radius - b.minX) / b.cellW));
      const gxMax = Math.min(b.nx - 1, Math.floor((x + radius - b.minX) / b.cellW));
      const gzMin = Math.max(0, Math.floor((z - radius - b.minZ) / b.cellD));
      const gzMax = Math.min(b.nz - 1, Math.floor((z + radius - b.minZ) / b.cellD));

      for (let gz = gzMin; gz <= gzMax; gz++) {
        for (let gx = gxMin; gx <= gxMax; gx++) {
          const vIdx0 = b.gridToVoxel[gz * b.nx + gx];
          const vIdx1 = b.ny > 1 ? b.gridToVoxel[(b.nz + gz) * b.nx + gx] : -1;
          const alive =
            (vIdx0 !== -1 && this.voxels[vIdx0].alive) ||
            (vIdx1 !== -1 && this.voxels[vIdx1].alive);
          if (!alive) continue;

          const cMinX = b.minX + gx * b.cellW;
          const cMaxX = cMinX + b.cellW;
          const cMinZ = b.minZ + gz * b.cellD;
          const cMaxZ = cMinZ + b.cellD;
          const cx = Math.max(cMinX, Math.min(x, cMaxX));
          const cz = Math.max(cMinZ, Math.min(z, cMaxZ));
          const dx = x - cx;
          const dz = z - cz;
          if (dx * dx + dz * dz < rSq) {
            return true;
          }
        }
      }
    }
    return false;
  }

  /**
   * Carves an explosion crater into nearby buildings, darkens crater rim,
   * launches colored voxel chunks, and runs Teardown structural BFS collapse!
   */
  public applyExplosion(
    center: THREE.Vector3,
    blastRadius: number,
    maxDamage: number,
    debris: TeardownDebrisSystem,
    effectsPool?: EffectsPool
  ): VoxelExplosionOutcome {
    const outcome: VoxelExplosionOutcome = {
      voxelsDestroyed: 0,
      voxelsDamaged: 0,
      collapsedClusters: 0
    };

    const damageRadius = blastRadius * 1.15;
    const damageRadiusSq = damageRadius * damageRadius;
    let matrixDirty = false;
    let colorDirty = false;

    const touchedBuildings: number[] = [];

    for (let bIdx = 0; bIdx < this.buildings.length; bIdx++) {
      const b = this.buildings[bIdx];
      if (b.collapsedAll) continue;
      if (
        center.x + damageRadius < b.minX ||
        center.x - damageRadius > b.maxX ||
        center.z + damageRadius < b.minZ ||
        center.z - damageRadius > b.maxZ ||
        center.y - damageRadius > b.maxY
      ) {
        continue;
      }

      const gxMin = Math.max(0, Math.floor((center.x - damageRadius - b.minX) / b.cellW));
      const gxMax = Math.min(b.nx - 1, Math.floor((center.x + damageRadius - b.minX) / b.cellW));
      const gyMin = Math.max(0, Math.floor((center.y - damageRadius - b.baseY) / b.cellH));
      const gyMax = Math.min(b.ny - 1, Math.floor((center.y + damageRadius - b.baseY) / b.cellH));
      const gzMin = Math.max(0, Math.floor((center.z - damageRadius - b.minZ) / b.cellD));
      const gzMax = Math.min(b.nz - 1, Math.floor((center.z + damageRadius - b.minZ) / b.cellD));

      let destroyedInBuilding = 0;

      for (let gy = gyMin; gy <= gyMax; gy++) {
        for (let gz = gzMin; gz <= gzMax; gz++) {
          for (let gx = gxMin; gx <= gxMax; gx++) {
            const vIdx = b.gridToVoxel[(gy * b.nz + gz) * b.nx + gx];
            if (vIdx === -1) continue;
            const v = this.voxels[vIdx];
            if (!v.alive) continue;

            const dx = v.wx - center.x;
            const dy = v.wy - center.y;
            const dz = v.wz - center.z;
            const distSq = dx * dx + dy * dy + dz * dz;
            if (distSq > damageRadiusSq) continue;

            const dist = Math.sqrt(distSq);
            const falloff = Math.max(0.18, 1 - dist / damageRadius);
            const dmg = maxDamage * falloff;
            v.hp -= dmg;

            if (v.hp <= 0) {
              v.alive = false;
              this.voxelInst.setMatrixAt(vIdx, this.zeroMatrix);
              matrixDirty = true;
              destroyedInBuilding++;
              outcome.voxelsDestroyed++;
              this.totalDestroyedVoxels++;

              // Spawn 2 dynamic Teardown voxel chunks flying outward per destroyed cell
              const invD = dist > 0.1 ? 1 / dist : 1;
              const speed = 7.5 + falloff * 11.5;
              const subScale = Math.min(1.15, v.sx * 0.48);
              for (let c = 0; c < 2; c++) {
                debris.spawnVoxelChunk(
                  v.wx + (c === 0 ? -0.3 : 0.3),
                  v.wy + (c === 0 ? -0.2 : 0.25),
                  v.wz + (Math.random() - 0.5) * 0.6,
                  dx * invD * speed + (Math.random() - 0.5) * 6.5,
                  3.5 + Math.random() * 8.5,
                  dz * invD * speed + (Math.random() - 0.5) * 6.5,
                  subScale,
                  subScale * 0.85,
                  subScale,
                  v.baseColor,
                  16.0
                );
              }
            } else if (!v.scorched) {
              // Teardown scorched crater edge
              v.scorched = true;
              this.colorScratch.setHex(this.darkenHex(v.baseColor, 0.52));
              this.voxelInst.setColorAt(vIdx, this.colorScratch);
              colorDirty = true;
              outcome.voxelsDamaged++;
            }
          }
        }
      }

      if (destroyedInBuilding > 0) {
        touchedBuildings.push(bIdx);
      }
    }

    // Run Teardown BFS structural support check on every building that lost voxels!
    for (let i = 0; i < touchedBuildings.length; i++) {
      const b = this.buildings[touchedBuildings[i]];
      const collapsed = this.runStructuralSupportCollapse(b, center, debris, effectsPool);
      if (collapsed > 0) {
        outcome.voxelsDestroyed += collapsed;
        outcome.collapsedClusters++;
        matrixDirty = true;
      }
    }

    if (matrixDirty) this.voxelInst.instanceMatrix.needsUpdate = true;
    if (colorDirty && this.voxelInst.instanceColor) this.voxelInst.instanceColor.needsUpdate = true;

    return outcome;
  }

  private runStructuralSupportCollapse(
    b: BuildingGrid,
    blastCenter: THREE.Vector3,
    debris: TeardownDebrisSystem,
    effectsPool?: EffectsPool
  ): number {
    const totalCells = b.nx * b.ny * b.nz;
    this.bfsVisited.fill(0, 0, totalCells);

    let head = 0;
    let tail = 0;
    let groundAliveCount = 0;

    // Seed BFS from all intact ground-floor (gy = 0) voxels
    for (let gz = 0; gz < b.nz; gz++) {
      for (let gx = 0; gx < b.nx; gx++) {
        const cellIdx = gz * b.nx + gx;
        const vIdx = b.gridToVoxel[cellIdx];
        if (vIdx !== -1 && this.voxels[vIdx].alive) {
          groundAliveCount++;
          this.bfsVisited[cellIdx] = 1;
          this.bfsQueue[tail++] = cellIdx;
        }
      }
    }

    // Structural failure rule: if < 34% of ground-floor pillars remain, upper floors buckle & collapse!
    const structuralFailure = groundAliveCount < Math.ceil(b.initialGroundCount * 0.34);

    if (!structuralFailure) {
      while (head < tail) {
        const curr = this.bfsQueue[head++];
        const gy = Math.floor(curr / (b.nx * b.nz));
        const rem = curr - gy * b.nx * b.nz;
        const gz = Math.floor(rem / b.nx);
        const gx = rem - gz * b.nx;

        // 6-neighbor flood-fill
        const tryPush = (nx: number, ny: number, nz: number): void => {
          if (nx < 0 || nx >= b.nx || ny < 0 || ny >= b.ny || nz < 0 || nz >= b.nz) return;
          const nCell = (ny * b.nz + nz) * b.nx + nx;
          if (this.bfsVisited[nCell]) return;
          const nv = b.gridToVoxel[nCell];
          if (nv === -1 || !this.voxels[nv].alive) return;
          this.bfsVisited[nCell] = 1;
          this.bfsQueue[tail++] = nCell;
        };

        tryPush(gx + 1, gy, gz);
        tryPush(gx - 1, gy, gz);
        tryPush(gx, gy + 1, gz);
        tryPush(gx, gy - 1, gz);
        tryPush(gx, gy, gz + 1);
        tryPush(gx, gy, gz - 1);
      }
    }

    // Any surviving voxel NOT visited (or whole building on structural failure) collapses!
    let collapsedCount = 0;
    let sumX = 0;
    let sumY = 0;
    let sumZ = 0;
    let debrisBudget = structuralFailure ? 72 : 44;

    for (let gy = 0; gy < b.ny; gy++) {
      for (let gz = 0; gz < b.nz; gz++) {
        for (let gx = 0; gx < b.nx; gx++) {
          const cellIdx = (gy * b.nz + gz) * b.nx + gx;
          if (!structuralFailure && this.bfsVisited[cellIdx]) continue;

          const vIdx = b.gridToVoxel[cellIdx];
          if (vIdx === -1) continue;
          const v = this.voxels[vIdx];
          if (!v.alive) continue;

          v.alive = false;
          this.voxelInst.setMatrixAt(vIdx, this.zeroMatrix);
          collapsedCount++;
          this.totalDestroyedVoxels++;
          sumX += v.wx;
          sumY += v.wy;
          sumZ += v.wz;

          if (debrisBudget > 0 && (collapsedCount % 2 === 1 || gy >= b.ny - 2)) {
            debrisBudget--;
            const outX = v.wx - b.spec.x;
            const outZ = v.wz - b.spec.z;
            debris.spawnVoxelChunk(
              v.wx,
              v.wy,
              v.wz,
              outX * 0.45 + (Math.random() - 0.5) * 4.2,
              -1.5 + Math.random() * 3.0,
              outZ * 0.45 + (Math.random() - 0.5) * 4.2,
              v.sx * 0.68,
              v.sy * 0.68,
              v.sz * 0.68,
              v.baseColor,
              18.0
            );
          }
        }
      }
    }

    if (structuralFailure) {
      b.collapsedAll = true;
    }

    if (collapsedCount > 0) {
      this.collapseCenterScratch.set(
        sumX / collapsedCount,
        Math.max(1.2, (sumY / collapsedCount) * 0.45),
        sumZ / collapsedCount
      );
      effectsPool?.spawnExplosion(
        this.collapseCenterScratch,
        structuralFailure ? 8.0 : 4.5,
        structuralFailure ? 16 : 10
      );
      if (structuralFailure) {
        b.spec.onStructuralCollapse?.(blastCenter);
      }
    }

    return collapsedCount;
  }

  private darkenHex(hex: number, factor: number): number {
    const r = Math.max(0, Math.min(255, Math.round(((hex >> 16) & 255) * factor)));
    const g = Math.max(0, Math.min(255, Math.round(((hex >> 8) & 255) * factor)));
    const b = Math.max(0, Math.min(255, Math.round((hex & 255) * factor)));
    return (r << 16) | (g << 8) | b;
  }

  private jitterHex(hex: number, delta: number): number {
    return this.darkenHex(hex, 1 + delta);
  }

  public dispose(): void {
    this.geometry.dispose();
    this.material.dispose();
  }
}
