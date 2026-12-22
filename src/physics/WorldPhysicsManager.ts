import * as THREE from 'three';
import { DamageSystem } from '../combat/DamageSystem';
import { EffectsPool } from '../combat/EffectsPool';
import { DestructibleTreeSystem, TreeSpotSpec } from './DestructibleTreeSystem';
import { GroundTrailSystem } from './GroundTrailSystem';
import { PhysicalPropSpec, PhysicalPropSystem } from './PhysicalPropSystem';
import { TeardownDebrisSystem } from './TeardownDebrisSystem';
import { VehicleWreckSystem, WreckCarSpec } from './VehicleWreckSystem';
import {
  VoxelBuildingSpec,
  VoxelBuildingSystem,
  VoxelExplosionOutcome
} from './VoxelBuildingSystem';

export interface WorldPhysicsConfig {
  buildings: readonly VoxelBuildingSpec[];
  cars: readonly WreckCarSpec[];
  trees: readonly TreeSpotSpec[];
  props?: readonly PhysicalPropSpec[];
  damageSystem?: DamageSystem;
  effectsPool?: EffectsPool;
}

/**
 * Coordinates all Teardown-style world physics & destruction layers:
 * - Voxel building craters, tank storefront breaches & BFS structural collapses
 * - Deformable abandoned cars with flying detached parts
 * - Breakable / falling trees
 * - Pushable & shatterable street props (barrels, crates, barricades, barriers, rubble, lamps, clock, stele)
 * - Dynamic GPU-instanced voxel rubble & car parts
 * - Persistent ground track ruts, bloody tread trails & gore puddles
 */
export class WorldPhysicsManager {
  public readonly group = new THREE.Group();
  public readonly debris: TeardownDebrisSystem;
  public readonly groundTrails: GroundTrailSystem;
  public readonly voxelBuildings: VoxelBuildingSystem;
  public readonly vehicles: VehicleWreckSystem;
  public readonly trees: DestructibleTreeSystem;
  public readonly props: PhysicalPropSystem;

  private readonly hitScratch = new THREE.Vector3();
  private readonly bestPropHitScratch = new THREE.Vector3();

  constructor(config: WorldPhysicsConfig) {
    this.debris = new TeardownDebrisSystem();
    this.groundTrails = new GroundTrailSystem();
    this.voxelBuildings = new VoxelBuildingSystem(config.buildings);
    this.vehicles = new VehicleWreckSystem(config.cars);
    this.trees = new DestructibleTreeSystem(config.trees);
    this.props = new PhysicalPropSystem(
      config.props ?? [],
      config.damageSystem,
      config.effectsPool
    );

    this.group.add(
      this.groundTrails.group,
      this.voxelBuildings.group,
      this.vehicles.group,
      this.trees.group,
      this.props.group,
      this.debris.group
    );
  }

  public findSegmentHit(
    start: THREE.Vector3,
    end: THREE.Vector3,
    shellRadius: number,
    outHit: THREE.Vector3,
    applyHitImpulse = false,
    hitDamage = 18,
    effectsPool?: EffectsPool
  ): boolean {
    let bestDistSq = Infinity;
    let found = false;

    if (this.voxelBuildings.findSegmentHit(start, end, shellRadius, this.hitScratch)) {
      const dSq = start.distanceToSquared(this.hitScratch);
      if (dSq < bestDistSq) {
        bestDistSq = dSq;
        outHit.copy(this.hitScratch);
        found = true;
      }
    }
    if (this.vehicles.findSegmentHit(start, end, shellRadius, this.hitScratch)) {
      const dSq = start.distanceToSquared(this.hitScratch);
      if (dSq < bestDistSq) {
        bestDistSq = dSq;
        outHit.copy(this.hitScratch);
        found = true;
      }
    }
    if (this.trees.findSegmentHit(start, end, shellRadius, this.hitScratch)) {
      const dSq = start.distanceToSquared(this.hitScratch);
      if (dSq < bestDistSq) {
        bestDistSq = dSq;
        outHit.copy(this.hitScratch);
        found = true;
      }
    }
    if (
      this.props.findSegmentHit(
        start,
        end,
        shellRadius,
        this.bestPropHitScratch,
        false,
        hitDamage,
        this.debris,
        effectsPool
      )
    ) {
      const dSq = start.distanceToSquared(this.bestPropHitScratch);
      if (dSq < bestDistSq) {
        outHit.copy(this.bestPropHitScratch);
        found = true;
        if (applyHitImpulse) {
          this.props.findSegmentHit(
            start,
            end,
            shellRadius,
            this.hitScratch,
            true,
            hitDamage,
            this.debris,
            effectsPool
          );
        }
      }
    }

    return found;
  }

  public handleExplosion(
    center: THREE.Vector3,
    blastRadius: number,
    maxDamage: number,
    effectsPool: EffectsPool,
    onCollapseShake?: (intensity: number) => void
  ): VoxelExplosionOutcome {
    const bOutcome = this.voxelBuildings.applyExplosion(
      center,
      blastRadius,
      maxDamage,
      this.debris,
      effectsPool
    );
    this.vehicles.applyExplosion(center, blastRadius, maxDamage, this.debris);
    this.trees.applyExplosion(center, blastRadius, this.debris);
    this.props.applyExplosion(center, blastRadius, maxDamage, this.debris, effectsPool);

    if (bOutcome.collapsedClusters > 0) {
      onCollapseShake?.(Math.min(0.95, 0.42 + bOutcome.collapsedClusters * 0.28));
    }

    return bOutcome;
  }

  public interactWithTank(
    tankPos: THREE.Vector3,
    tankRadius: number,
    tankVx: number,
    tankVz: number,
    tankSpeed: number,
    effectsPool: EffectsPool,
    onCrushBump: (intensity: number) => void,
    dt = 1 / 60
  ): { blockedByBuilding: boolean; speedMultiplier: number } {
    const absSpeed = Math.abs(tankSpeed);
    const blockedByBuilding = this.voxelBuildings.resolveTankCollision(
      tankPos,
      tankRadius,
      absSpeed,
      this.debris,
      effectsPool,
      onCrushBump
    );
    const carMult = this.vehicles.interactWithTank(
      tankPos,
      tankRadius,
      tankVx,
      tankVz,
      tankSpeed,
      this.debris,
      effectsPool,
      onCrushBump
    );
    const treeMult = this.trees.interactWithTank(
      tankPos,
      tankRadius,
      tankVx,
      tankVz,
      tankSpeed,
      this.debris,
      onCrushBump
    );
    const propMult = this.props.interactWithTank(
      tankPos,
      tankRadius,
      tankVx,
      tankVz,
      tankSpeed,
      dt,
      this.debris,
      effectsPool,
      onCrushBump
    );

    return {
      blockedByBuilding,
      speedMultiplier: Math.min(carMult, treeMult, propMult)
    };
  }

  public interactWithLightVehicle(
    vehPos: THREE.Vector3,
    vehRadius: number,
    vehVx: number,
    vehVz: number,
    vehSpeed: number,
    effectsPool: EffectsPool,
    onCrushBump: (intensity: number) => void,
    dt = 1 / 60
  ): { blockedByBuilding: boolean; speedMultiplier: number } {
    const absSpeed = Math.abs(vehSpeed);
    const blockedByBuilding = this.voxelBuildings.resolveTankCollision(
      vehPos,
      vehRadius,
      absSpeed,
      this.debris,
      effectsPool,
      onCrushBump,
      false
    );
    const carMult = this.vehicles.interactWithTank(
      vehPos,
      vehRadius,
      vehVx,
      vehVz,
      vehSpeed,
      this.debris,
      effectsPool,
      onCrushBump,
      0.45
    );
    const treeMult = this.trees.interactWithTank(
      vehPos,
      vehRadius,
      vehVx,
      vehVz,
      vehSpeed * 0.55,
      this.debris,
      onCrushBump
    );
    const propMult = this.props.interactWithTank(
      vehPos,
      vehRadius,
      vehVx,
      vehVz,
      vehSpeed * 0.72,
      dt,
      this.debris,
      effectsPool,
      onCrushBump
    );

    return {
      blockedByBuilding,
      speedMultiplier: Math.min(carMult, treeMult, propMult)
    };
  }

  public isPointBlockedForZombie(x: number, z: number, radius: number): boolean {
    return this.voxelBuildings.isPointBlocked(x, z, radius);
  }

  public isPointBlockedForVehicle(x: number, z: number, radius: number): boolean {
    return (
      this.voxelBuildings.isPointBlocked(x, z, radius) ||
      this.vehicles.isPointBlockedByWreck(x, z, radius * 0.92) ||
      this.props.isPointBlockedByHeavyProp(x, z, radius * 0.9) ||
      this.trees.isPointBlockedByTree(x, z, radius * 0.85)
    );
  }

  public setWindAndWeather(
    elapsedSec: number,
    windStrength: number,
    windDirX: number,
    windDirZ: number,
    wetness: number
  ): void {
    this.trees.setWind(elapsedSec, windStrength, windDirX, windDirZ);
    this.trees.setWetSurface(wetness);
  }

  public update(
    dt: number,
    worldHalfBound: number,
    tankPos: THREE.Vector3,
    tankRadius: number,
    tankVx: number,
    tankVz: number,
    tankHullYaw = 0,
    worldMinX = -worldHalfBound,
    isWheeled = false
  ): void {
    this.groundTrails.updateTankMovement(dt, tankPos.x, tankPos.z, tankHullYaw, isWheeled);
    this.trees.update(dt);
    this.vehicles.update(dt, worldHalfBound, this.voxelBuildings, worldMinX);
    this.props.update(dt, worldHalfBound, this.voxelBuildings, worldMinX);
    this.debris.update(dt, tankPos, tankRadius, tankVx, tankVz);
  }

  public reset(): void {
    this.groundTrails.reset();
    this.voxelBuildings.reset();
    this.vehicles.reset();
    this.trees.reset();
    this.props.reset();
    this.debris.reset();
  }

  public dispose(): void {
    this.groundTrails.dispose();
    this.voxelBuildings.dispose();
    this.vehicles.dispose();
    this.trees.dispose();
    this.props.dispose();
    this.debris.dispose();
  }
}
