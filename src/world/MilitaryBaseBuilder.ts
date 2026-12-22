import * as THREE from 'three';
import { EffectsPool } from '../combat/EffectsPool';
import { BoxCollider, DynamicVehicleCollider } from '../core/types';
import { WreckCarSpec } from '../physics/VehicleWreckSystem';
import { PhysicalPropSpec } from '../physics/PhysicalPropSystem';
import { buildProceduralTigrModel } from '../vehicles/TigrModel';
import {
  createHighResAsphaltPbr,
  createHighResBrickPbr,
  createHighResCorrugatedMetalPbr,
  createHighResGrassPbr,
  createHighResWoodLogPbr
} from './ProceduralTextures';
import { StaticBatchCollector, makeTransformMatrix } from './StaticBatchCollector';

export interface MilitaryBaseController {
  group: THREE.Group;
  gateCollider: BoxCollider;
  setGateOpen: (open: boolean) => void;
  setOutpostProgress: (progress: number) => void;
  setConvoyProgress: (progress: number) => void;
  appendConvoyColliders: (out: DynamicVehicleCollider[]) => void;
  update: (
    dt: number,
    elapsedSec: number,
    windStrength?: number,
    effectsPool?: EffectsPool
  ) => void;
  reset: () => void;
  dispose: () => void;
}

export interface MilitaryBaseBuildResult {
  controller: MilitaryBaseController;
  extraColliders: BoxCollider[];
  highwayCars: WreckCarSpec[];
  highwayProps: PhysicalPropSpec[];
  corpseDecalSpots: { x: number; z: number }[];
}

function createSwatchMat(hex: number, tracked: THREE.Material[]): THREE.MeshStandardMaterial {
  const mat = new THREE.MeshStandardMaterial({ color: hex, roughness: 0.82, metalness: 0.1 });
  tracked.push(mat);
  return mat;
}

/**
 * Builds:
 * 1) Large Western Military Base (x = -542 .. -470, z = -35 .. +37) shifted west for a long highway drive
 * 2) Extended Highway Stretch 1 (-468..-362) & Stretch 2 (-204..-128) props, burning/wrecked vehicles & corpses
 * 3) Forward Outpost / Blockpost on Miass Central Square (x = 0, z = -26.2) cleanly behind Central Fountain
 * 4) Animated KamAZ-4310 & UAZ-469 reinforcement convoy with rotating wheels & collision-free plaza routing
 */
export function buildMilitaryBaseAndOutpost(): MilitaryBaseBuildResult {
  const group = new THREE.Group();
  const extraColliders: BoxCollider[] = [];
  const geometries: THREE.BufferGeometry[] = [];
  const materials: THREE.Material[] = [];

  const trackGeo = <T extends THREE.BufferGeometry>(g: T): T => {
    geometries.push(g);
    return g;
  };
  const trackMat = <T extends THREE.Material>(m: T): T => {
    materials.push(m);
    return m;
  };

  const pbrCleanups: { dispose: () => void }[] = [];
  const brickPbr = createHighResBrickPbr('#985745', '#888078', 3, 2);
  const asphaltPbr = createHighResAsphaltPbr(4, 3);
  const hangarPbr = createHighResCorrugatedMetalPbr('#6e7478', 3, 2);
  const rustPbr = createHighResCorrugatedMetalPbr('#7c503e', 2, 2);
  const crateWoodPbr = createHighResWoodLogPbr(1, 1);
  const grassEdgePbr = createHighResGrassPbr(5, 2);
  pbrCleanups.push(brickPbr, asphaltPbr, hangarPbr, rustPbr, crateWoodPbr, grassEdgePbr);

  const concreteMat = createSwatchMat(0x888d87, materials);
  const concreteDarkMat = createSwatchMat(0x5b605c, materials);
  const asphaltPadMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: asphaltPbr.map ? 0xffffff : 0x3a3f3c,
      map: asphaltPbr.map ?? null,
      bumpMap: asphaltPbr.bumpMap ?? null,
      bumpScale: 0.03,
      roughnessMap: asphaltPbr.roughnessMap ?? null,
      roughness: 0.85,
      metalness: 0.06
    })
  );
  const wireMat = createSwatchMat(0x4b5156, materials);
  const brickRedMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: brickPbr.map ? 0xffffff : 0x985745,
      map: brickPbr.map ?? null,
      bumpMap: brickPbr.bumpMap ?? null,
      bumpScale: 0.035,
      roughness: 0.84,
      metalness: 0.05
    })
  );
  const brickTrimMat = createSwatchMat(0xc5b8a4, materials);
  const rustMetalMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: rustPbr.map ? 0xffffff : 0x7c503e,
      map: rustPbr.map ?? null,
      bumpMap: rustPbr.bumpMap ?? null,
      bumpScale: 0.03,
      roughness: 0.74,
      metalness: 0.25
    })
  );
  const hangarGrayMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: hangarPbr.map ? 0xffffff : 0x6e7478,
      map: hangarPbr.map ?? null,
      bumpMap: hangarPbr.bumpMap ?? null,
      bumpScale: 0.03,
      roughness: 0.66,
      metalness: 0.3
    })
  );
  const oliveMat = createSwatchMat(0x526139, materials);
  const oliveDarkMat = createSwatchMat(0x364126, materials);
  const tentMat = createSwatchMat(0x475534, materials);
  const sandbagMat = createSwatchMat(0xb99d6b, materials);
  const woodCrateMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: crateWoodPbr.map ? 0xffffff : 0x7c5f3b,
      map: crateWoodPbr.map ?? null,
      bumpMap: crateWoodPbr.bumpMap ?? null,
      bumpScale: 0.025,
      roughness: 0.86,
      metalness: 0.04
    })
  );
  const tireMat = createSwatchMat(0x1b1d1f, materials);
  const glassMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x182a36, roughness: 0.2, metalness: 0.65 })
  );
  const gateRedMat = createSwatchMat(0xc62828, materials);
  const gateWhiteMat = createSwatchMat(0xeceff1, materials);
  const skinMat = createSwatchMat(0xd6aa88, materials);
  const goldMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0xd4af37, roughness: 0.35, metalness: 0.75 })
  );
  const tankSteelMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x8f969c, roughness: 0.45, metalness: 0.5 })
  );
  const grassEdgeMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: grassEdgePbr.map ? 0xffffff : 0x465232,
      map: grassEdgePbr.map ?? null,
      bumpMap: grassEdgePbr.bumpMap ?? null,
      bumpScale: 0.035,
      roughness: 0.94,
      metalness: 0.02
    })
  );
  const gunMetalMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x222629, roughness: 0.4, metalness: 0.6 })
  );
  const beaconMat = trackMat(new THREE.MeshBasicMaterial({ color: 0xffe082 }));
  const flagBlueMat = createSwatchMat(0x1e56a0, materials);

  const unitBoxGeo = trackGeo(new THREE.BoxGeometry(1, 1, 1));
  const unitCylGeo = trackGeo(new THREE.CylinderGeometry(1, 1, 1, 8));

  const addBox = (
    parent: THREE.Object3D,
    x: number,
    y: number,
    z: number,
    sx: number,
    sy: number,
    sz: number,
    mat: THREE.Material,
    ry = 0,
    castShadow = false
  ): THREE.Mesh => {
    const m = new THREE.Mesh(unitBoxGeo, mat);
    m.position.set(x, y, z);
    m.scale.set(sx, sy, sz);
    m.rotation.y = ry;
    m.castShadow = castShadow;
    m.receiveShadow = true;
    parent.add(m);
    return m;
  };

  // Shift entire Military Base west by DX = -166 (x = -542 .. -470, z = -35 .. +37)
  const DX = -166;

  // =========================================================================
  // 1. LARGE WESTERN MILITARY BASE (x = -542 .. -470, z = -35 .. +37)
  // =========================================================================
  const baseGroup = new THREE.Group();
  group.add(baseGroup);
  const baseBatch = new StaticBatchCollector();

  baseBatch.add(unitBoxGeo, asphaltPadMat, -340 + DX, 0.012, -21.5, 72, 0.04, 27);
  baseBatch.add(unitBoxGeo, asphaltPadMat, -340 + DX, 0.012, 23.5, 72, 0.04, 27);
  baseBatch.add(unitBoxGeo, grassEdgeMat, -340 + DX, 0.01, -44, 84, 0.04, 16);
  baseBatch.add(unitBoxGeo, grassEdgeMat, -340 + DX, 0.01, 46, 84, 0.04, 16);

  for (const lz of [-11.5, 11.5]) {
    baseBatch.add(unitBoxGeo, gateWhiteMat, -340 + DX, 0.032, lz, 28, 0.02, 0.25);
  }
  for (const lx of [-354 + DX, -340 + DX, -326 + DX]) {
    baseBatch.add(unitBoxGeo, gateWhiteMat, lx, 0.032, 0, 0.25, 0.02, 23);
  }

  const wallSpecs: [number, number, number, number][] = [
    [-376.0 + DX, 1.0, 1.2, 72.0],
    [-340.0 + DX, -35.0, 72.0, 1.2],
    [-340.0 + DX, 37.0, 72.0, 1.2],
    [-304.0 + DX, -20.5, 1.2, 29.0],
    [-304.0 + DX, 22.5, 1.2, 29.0]
  ];
  for (const [wx, wz, ww, wd] of wallSpecs) {
    baseBatch.add(unitBoxGeo, concreteMat, wx, 1.5, wz, ww, 3.0, wd, 0, 0, 0, true);
    baseBatch.add(unitBoxGeo, concreteDarkMat, wx, 3.05, wz, ww + 0.16, 0.22, wd + 0.16);
    baseBatch.add(
      unitBoxGeo,
      wireMat,
      wx,
      3.42,
      wz,
      Math.max(0.25, ww * 0.96),
      0.38,
      Math.max(0.25, wd * 0.96)
    );
    extraColliders.push({
      minX: wx - ww * 0.5,
      maxX: wx + ww * 0.5,
      minZ: wz - wd * 0.5,
      maxZ: wz + wd * 0.5
    });
  }

  // 4 Corner Braced Watchtowers
  const watchtowerCoords: [number, number][] = [
    [-372 + DX, -31],
    [-308 + DX, -31],
    [-372 + DX, 33],
    [-308 + DX, 33]
  ];
  for (const [tx, tz] of watchtowerCoords) {
    for (const lx of [-1.45, 1.45]) {
      for (const lz of [-1.45, 1.45]) {
        baseBatch.add(unitBoxGeo, woodCrateMat, tx + lx, 3.0, tz + lz, 0.34, 6.0, 0.34, 0, 0, 0, true);
      }
    }
    baseBatch.add(unitBoxGeo, woodCrateMat, tx, 5.9, tz, 3.7, 0.36, 3.7);
    baseBatch.add(unitBoxGeo, woodCrateMat, tx, 6.7, tz, 3.5, 1.15, 3.5, 0, 0, 0, true);
    baseBatch.add(unitBoxGeo, glassMat, tx, 7.8, tz, 2.9, 0.9, 2.9);
    baseBatch.add(unitBoxGeo, concreteDarkMat, tx, 8.45, tz, 4.3, 0.36, 4.3, 0, 0, 0, true);
    extraColliders.push({ minX: tx - 2.0, maxX: tx + 2.0, minZ: tz - 2.0, maxZ: tz + 2.0 });
  }

  // 2-Story Red-Brick HQ Building (-522, -22)
  baseBatch.add(unitBoxGeo, brickRedMat, -356 + DX, 4.4, -22, 19.5, 8.8, 10.5, 0, 0, 0, true);
  baseBatch.add(unitBoxGeo, concreteDarkMat, -356 + DX, 9.0, -22, 20.1, 0.45, 11.1);
  baseBatch.add(unitBoxGeo, brickTrimMat, -356 + DX, 3.0, -16.6, 5.5, 0.4, 2.2);
  baseBatch.add(unitBoxGeo, concreteMat, -356 + DX, 0.4, -15.8, 5.8, 0.8, 2.6);
  baseBatch.add(unitBoxGeo, rustMetalMat, -366.3 + DX, 4.5, -22, 1.2, 8.4, 3.6);
  for (let row = 0; row < 2; row++) {
    for (let col = -7; col <= 7; col += 2.8) {
      baseBatch.add(unitBoxGeo, glassMat, -356 + DX + col, 2.8 + row * 3.3, -16.7, 1.35, 1.5, 0.14);
    }
  }
  baseBatch.add(unitBoxGeo, gateRedMat, -360 + DX, 12.2, -22, 0.55, 6.0, 0.55);
  baseBatch.add(unitBoxGeo, gateWhiteMat, -360 + DX, 14.2, -22, 0.42, 2.2, 0.42);
  baseBatch.add(unitCylGeo, tankSteelMat, -352 + DX, 10.4, -20, 1.5, 0.4, 1.5, 0.6, 0, 0.3);
  // HQ Flagpole with wind-animated Russian Tricolor
  baseBatch.add(unitCylGeo, wireMat, -350 + DX, 4.2, -14.2, 0.12, 8.4, 0.12);
  extraColliders.push({ minX: -366.5 + DX, maxX: -346.0 + DX, minZ: -27.6, maxZ: -16.2 });
  const baseFlagPivot = new THREE.Group();
  baseFlagPivot.position.set(-350 + DX, 7.56, -14.2);
  baseGroup.add(baseFlagPivot);
  addBox(baseFlagPivot, 0.9, 0.34, 0, 1.8, 0.34, 0.08, gateWhiteMat);
  addBox(baseFlagPivot, 0.9, 0.0, 0, 1.8, 0.34, 0.08, flagBlueMat);
  addBox(baseFlagPivot, 0.9, -0.34, 0, 1.8, 0.34, 0.08, gateRedMat);

  // Brick Barracks + West Armory
  baseBatch.add(unitBoxGeo, brickRedMat, -332 + DX, 3.1, -24, 14.5, 6.2, 9.0, 0, 0, 0, true);
  baseBatch.add(unitBoxGeo, concreteDarkMat, -332 + DX, 6.4, -24, 15.1, 0.42, 9.5);
  for (let col = -5; col <= 5; col += 2.5) {
    baseBatch.add(unitBoxGeo, glassMat, -332 + DX + col, 2.4, -19.4, 1.2, 1.3, 0.14);
    baseBatch.add(unitBoxGeo, glassMat, -332 + DX + col, 4.6, -19.4, 1.2, 1.3, 0.14);
  }
  extraColliders.push({ minX: -339.5 + DX, maxX: -324.5 + DX, minZ: -28.8, maxZ: -19.2 });

  baseBatch.add(unitBoxGeo, brickRedMat, -365 + DX, 2.3, 14.5, 11.5, 4.6, 7.0, 0, 0, 0, true);
  baseBatch.add(unitBoxGeo, concreteDarkMat, -365 + DX, 4.75, 14.5, 12.0, 0.36, 7.5);
  extraColliders.push({ minX: -371.2 + DX, maxX: -359.0 + DX, minZ: 10.8, maxZ: 18.2 });

  // 3-Bay Corrugated Hangar Garage
  baseBatch.add(unitBoxGeo, hangarGrayMat, -315 + DX, 2.8, -22, 12.5, 5.6, 11.0, 0, 0, 0, true);
  baseBatch.add(unitBoxGeo, concreteDarkMat, -315 + DX, 5.8, -22, 13.0, 0.45, 11.6);
  for (const bx of [-319 + DX, -315 + DX, -311 + DX]) {
    baseBatch.add(unitBoxGeo, glassMat, bx, 2.1, -16.4, 3.1, 3.6, 0.16);
  }
  extraColliders.push({ minX: -321.5 + DX, maxX: -308.5 + DX, minZ: -27.8, maxZ: -16.2 });

  // Concrete Helipad («H»)
  baseBatch.add(unitBoxGeo, concreteMat, -355 + DX, 0.14, 26, 13.5, 0.24, 13.5);
  baseBatch.add(unitBoxGeo, gateWhiteMat, -355 + DX, 0.27, 26, 8.6, 0.04, 0.45);
  baseBatch.add(unitBoxGeo, gateWhiteMat, -357.2 + DX, 0.27, 26, 0.55, 0.04, 5.5);
  baseBatch.add(unitBoxGeo, gateWhiteMat, -352.8 + DX, 0.27, 26, 0.55, 0.04, 5.5);
  baseBatch.add(unitBoxGeo, gateWhiteMat, -355 + DX, 0.27, 26, 4.4, 0.04, 0.55);

  // Fuel Depot
  for (const fz of [21, 26]) {
    baseBatch.add(unitCylGeo, tankSteelMat, -338 + DX, 1.8, fz, 1.4, 6.2, 1.4, 0, 0, Math.PI * 0.5, true);
    baseBatch.add(unitBoxGeo, concreteDarkMat, -339.8 + DX, 0.65, fz, 0.7, 1.3, 2.2);
    baseBatch.add(unitBoxGeo, concreteDarkMat, -336.2 + DX, 0.65, fz, 0.7, 1.3, 2.2);
  }
  extraColliders.push({ minX: -341.5 + DX, maxX: -334.5 + DX, minZ: 19.0, maxZ: 28.0 });

  // Red & White Radio Lattice Tower & Radar
  for (let seg = 0; seg < 5; seg++) {
    baseBatch.add(
      unitBoxGeo,
      seg % 2 === 0 ? gateRedMat : gateWhiteMat,
      -326 + DX,
      1.5 + seg * 2.2,
      23,
      1.6 - seg * 0.2,
      2.1,
      1.6 - seg * 0.2,
      0,
      0,
      0,
      true
    );
  }
  baseBatch.add(unitBoxGeo, wireMat, -326 + DX, 13.0, 23, 0.25, 3.0, 0.25);
  baseBatch.add(unitBoxGeo, beaconMat, -326 + DX, 14.6, 23, 0.45, 0.45, 0.45);
  baseBatch.add(unitBoxGeo, wireMat, -330 + DX, 2.6, 16, 0.9, 5.2, 0.9);
  baseBatch.add(unitBoxGeo, tankSteelMat, -330 + DX, 5.5, 16, 2.6, 2.2, 0.45, -0.35, 0.4, 0);
  extraColliders.push({ minX: -331.5 + DX, maxX: -324.5 + DX, minZ: 14.8, maxZ: 24.5 });

  // Corrugated Storage Sheds + Olive Containers
  baseBatch.add(unitBoxGeo, rustMetalMat, -315 + DX, 1.7, 25, 9.5, 3.4, 5.5, 0, 0, 0, true);
  baseBatch.add(unitBoxGeo, oliveDarkMat, -317 + DX, 1.35, 17, 6.2, 2.7, 2.6, 0, 0, 0, true);
  extraColliders.push({ minX: -320.5 + DX, maxX: -310.0 + DX, minZ: 15.2, maxZ: 28.0 });

  // Guardhouse Booth (КПП) & Sandbag MG Bunker beside Gate (-470)
  baseBatch.add(unitBoxGeo, concreteMat, -306.5 + DX, 1.45, -8.5, 3.4, 2.9, 3.4, 0, 0, 0, true);
  baseBatch.add(unitBoxGeo, glassMat, -305.5 + DX, 1.8, -8.5, 1.8, 0.9, 2.4);
  baseBatch.add(unitBoxGeo, concreteDarkMat, -306.5 + DX, 3.05, -8.5, 3.9, 0.3, 3.9);
  extraColliders.push({ minX: -308.5 + DX, maxX: -304.5 + DX, minZ: -10.5, maxZ: -6.5 });

  baseBatch.add(unitBoxGeo, sandbagMat, -314 + DX, 0.65, 12.2, 4.4, 1.3, 3.6, 0, 0, 0, true);
  baseBatch.add(unitBoxGeo, concreteDarkMat, -314 + DX, 1.5, 12.2, 4.8, 0.35, 4.0);
  baseBatch.add(unitBoxGeo, gunMetalMat, -311.5 + DX, 1.15, 12.2, 1.6, 0.18, 0.18);
  extraColliders.push({ minX: -316.5 + DX, maxX: -311.5 + DX, minZ: 10.2, maxZ: 14.2 });

  const buildStaticUaz = (batchTarget: StaticBatchCollector, x: number, z: number, ry: number, addCol: boolean): void => {
    const pm = makeTransformMatrix(x, z, ry);
    batchTarget.add(unitBoxGeo, oliveMat, 0, 0.68, 0, 1.82, 0.62, 3.65, 0, 0, 0, true, pm);
    batchTarget.add(unitBoxGeo, oliveDarkMat, 0, 1.28, 0.22, 1.72, 0.72, 2.1, 0, 0, 0, true, pm);
    batchTarget.add(unitBoxGeo, glassMat, 0, 1.18, -0.82, 1.56, 0.48, 0.1, 0, 0, 0, false, pm);
    batchTarget.add(unitBoxGeo, tireMat, 0, 0.52, -1.9, 1.86, 0.24, 0.22, 0, 0, 0, false, pm);
    for (const wx of [-0.94, 0.94]) {
      for (const wz of [-1.15, 1.15]) {
        batchTarget.add(unitCylGeo, tireMat, wx, 0.4, wz, 0.4, 0.28, 0.4, 0, 0, Math.PI * 0.5, false, pm);
      }
    }
    if (addCol) extraColliders.push({ minX: x - 1.9, maxX: x + 1.9, minZ: z - 1.4, maxZ: z + 1.4 });
  };

  const buildStaticKamaz = (batchTarget: StaticBatchCollector, x: number, z: number, ry: number, addCol: boolean): void => {
    const pm = makeTransformMatrix(x, z, ry);
    batchTarget.add(unitBoxGeo, tireMat, 0, 0.72, 0.2, 2.1, 0.42, 6.2, 0, 0, 0, false, pm);
    batchTarget.add(unitBoxGeo, oliveMat, 0, 1.65, -1.85, 2.38, 1.55, 1.75, 0, 0, 0, true, pm);
    batchTarget.add(unitBoxGeo, glassMat, 0, 1.95, -2.72, 2.08, 0.56, 0.1, 0, 0, 0, false, pm);
    batchTarget.add(unitBoxGeo, oliveDarkMat, 0, 1.32, 1.25, 2.36, 0.65, 3.9, 0, 0, 0, true, pm);
    batchTarget.add(unitBoxGeo, tentMat, 0, 2.25, 1.25, 2.32, 1.25, 3.85, 0, 0, 0, true, pm);
    for (const wx of [-1.16, 1.16]) {
      for (const wz of [-1.9, 0.75, 2.05]) {
        batchTarget.add(unitCylGeo, tireMat, wx, 0.52, wz, 0.52, 0.34, 0.52, 0, 0, Math.PI * 0.5, false, pm);
      }
    }
    if (addCol) extraColliders.push({ minX: x - 3.3, maxX: x + 3.3, minZ: z - 1.5, maxZ: z + 1.5 });
  };

  buildStaticUaz(baseBatch, -327 + DX, -12.8, -Math.PI * 0.42, true);
  buildStaticKamaz(baseBatch, -342 + DX, 13.8, -Math.PI * 0.5, true);
  baseBatch.add(unitBoxGeo, woodCrateMat, -310 + DX, 0.55, -13.5, 1.6, 1.1, 1.6);
  baseBatch.add(unitBoxGeo, woodCrateMat, -308 + DX, 0.55, -13.5, 1.4, 1.1, 1.4);
  baseBatch.add(unitCylGeo, oliveDarkMat, -312 + DX, 0.62, -13.2, 0.42, 1.2, 0.42);

  baseBatch.add(unitBoxGeo, concreteDarkMat, -304 + DX, 0.72, -5.6, 0.5, 1.44, 0.5);
  baseBatch.add(unitBoxGeo, concreteDarkMat, -304 + DX, 0.55, 7.2, 0.42, 1.1, 0.42);

  // Extended Highway Guardrails & Utility Poles along Stretch 1 (-468..-362) & Stretch 2 (-204..-128)
  const addGuardrailSpan = (x1: number, x2: number, z: number): void => {
    const cx = (x1 + x2) * 0.5;
    const len = Math.abs(x2 - x1);
    baseBatch.add(unitBoxGeo, tankSteelMat, cx, 0.62, z, len, 0.24, 0.14);
    for (let px = x1 + 2; px <= x2 - 2; px += 8) {
      baseBatch.add(unitBoxGeo, concreteDarkMat, px, 0.35, z, 0.16, 0.7, 0.16);
    }
  };
  // Stretch 1 (Base Gate -468 -> Village Edge -362)
  addGuardrailSpan(-468, -362, -9.4);
  addGuardrailSpan(-468, -362, 11.4);
  // Village Side Cutouts + Stretch 2 (Village Exit -204 -> Miass Entry -128)
  addGuardrailSpan(-204, -128, -9.4);
  addGuardrailSpan(-204, -128, 11.4);

  // Highway Roadside Kilometer Posts, Road Signs & Lighting Poles
  for (let px = -462; px <= -132; px += 24) {
    if (px > -362 && px < -204 && px % 48 === 0) continue; // open village front yards
    baseBatch.add(unitCylGeo, woodCrateMat, px, 3.4, -10.8, 0.14, 6.8, 0.14, 0, 0, 0, true);
    baseBatch.add(unitBoxGeo, wireMat, px, 6.4, -10.8, 0.14, 0.14, 1.4);
    if (px % 48 === 0) {
      baseBatch.add(unitCylGeo, woodCrateMat, px, 3.4, 12.6, 0.14, 6.8, 0.14, 0, 0, 0, true);
    } else {
      // Concrete kilometer marker post on south shoulder
      baseBatch.add(unitBoxGeo, gateWhiteMat, px + 6, 0.48, 12.0, 0.18, 0.95, 0.18);
      baseBatch.add(unitBoxGeo, gateRedMat, px + 6, 0.88, 12.0, 0.2, 0.16, 0.2);
    }
  }

  // Highway Direction & Biohazard Warning Signs along Stretch 1 & Stretch 2
  for (const sx of [-446, -372, -196, -138]) {
    baseBatch.add(unitCylGeo, wireMat, sx, 1.45, -10.4, 0.08, 2.9, 0.08);
    baseBatch.add(unitBoxGeo, flagBlueMat, sx, 2.55, -10.4, 0.12, 0.95, 1.85);
    baseBatch.add(unitBoxGeo, gateWhiteMat, sx + 0.07, 2.55, -10.4, 0.04, 0.16, 1.35);
  }

  // Abandoned Highway Checkpoint Cabin & Concrete Dragon-Teeth along Stretch 1 (-412)
  baseBatch.add(unitBoxGeo, concreteMat, -412, 1.45, -13.5, 4.4, 2.9, 3.6, 0, 0, 0, true);
  baseBatch.add(unitBoxGeo, rustMetalMat, -412, 3.05, -13.5, 4.8, 0.3, 4.0);
  extraColliders.push({ minX: -414.4, maxX: -409.6, minZ: -15.5, maxZ: -11.5 });
  // Additional Concrete Dragon-Teeth & Sandbag Fighting Position at Stretch 2 (-172)
  for (let dtZ = -8.5; dtZ <= -5.5; dtZ += 1.4) {
    baseBatch.add(unitBoxGeo, concreteDarkMat, -410, 0.45, dtZ, 0.75, 0.9, 0.75, 0, 0.3, 0, true);
  }
  baseBatch.add(unitBoxGeo, sandbagMat, -172, 0.55, -12.6, 3.8, 1.1, 1.6, 0, 0.12, 0, true);

  baseBatch.flushInto(baseGroup, trackGeo, true);

  // =========================================================================
  // 2. ANIMATED CHECKPOINT GATE (ШЛАГБАУМ at x = -470, z = 1)
  // =========================================================================
  const gatePostPivot = new THREE.Group();
  gatePostPivot.position.set(-304 + DX, 1.15, -5.4);
  baseGroup.add(gatePostPivot);

  const gateBatch = new StaticBatchCollector();
  const stripeCount = 8;
  const stripeLen = 12.4 / stripeCount;
  for (let s = 0; s < stripeCount; s++) {
    gateBatch.add(
      unitBoxGeo,
      s % 2 === 0 ? gateRedMat : gateWhiteMat,
      0,
      0,
      stripeLen * (s + 0.5),
      0.16,
      0.18,
      stripeLen * 0.96
    );
  }
  gateBatch.flushInto(gatePostPivot, trackGeo, true);

  const gateCollider: BoxCollider = {
    minX: -304.5 + DX,
    maxX: -303.5 + DX,
    minZ: -5.6,
    maxZ: 7.4,
    active: true
  };
  extraColliders.push(gateCollider);

  // =========================================================================
  // 3. BASE COMMANDER NPC STANDING BY KPP GATE (-478, -4.4)
  // =========================================================================
  const buildCommanderModel = (parent: THREE.Object3D): THREE.Group => {
    const cmdBatch = new StaticBatchCollector();
    cmdBatch.add(unitBoxGeo, oliveDarkMat, -0.14, 0.36, 0, 0.2, 0.72, 0.2);
    cmdBatch.add(unitBoxGeo, oliveDarkMat, 0.14, 0.36, 0, 0.2, 0.72, 0.2);
    cmdBatch.add(unitBoxGeo, oliveMat, 0, 1.05, 0, 0.5, 0.68, 0.28);
    cmdBatch.add(unitBoxGeo, skinMat, 0, 1.56, 0, 0.36, 0.36, 0.36);
    cmdBatch.add(unitBoxGeo, oliveDarkMat, 0, 1.8, 0, 0.44, 0.14, 0.44);
    cmdBatch.add(unitBoxGeo, goldMat, 0, 1.77, -0.23, 0.1, 0.08, 0.04);
    cmdBatch.add(unitBoxGeo, oliveMat, -0.34, 1.06, 0, 0.16, 0.52, 0.16);
    cmdBatch.flushInto(parent, trackGeo, false);

    const arm = new THREE.Group();
    arm.position.set(0.34, 1.32, 0);
    parent.add(arm);
    addBox(arm, 0, -0.24, 0, 0.16, 0.52, 0.16, oliveMat);
    return arm;
  };

  const commanderRoot = new THREE.Group();
  commanderRoot.position.set(-312 + DX, 0, -4.4);
  commanderRoot.rotation.y = Math.PI * 0.25;
  baseGroup.add(commanderRoot);
  const commanderArm = buildCommanderModel(commanderRoot);

  // =========================================================================
  // 4. EXPANDED FORWARD OUTPOST ON MIASS CENTRAL SQUARE (x = 0, z = -26.2)
  // Positioned cleanly between DK steps (z = -31.3) and Central Fountain (z = -20.5)
  // =========================================================================
  const outpostGroup = new THREE.Group();
  outpostGroup.position.set(0, 0.24, -26.2);
  outpostGroup.visible = false;
  group.add(outpostGroup);

  const stage1Blocks = new THREE.Group();
  const stage2MgNests = new THREE.Group();
  const stage3TowersTent = new THREE.Group();
  const stage4MastFlag = new THREE.Group();
  outpostGroup.add(stage1Blocks, stage2MgNests, stage3TowersTent, stage4MastFlag);

  const s1Batch = new StaticBatchCollector();
  for (const bx of [-6.4, -3.2, 3.2, 6.4]) {
    s1Batch.add(unitBoxGeo, concreteMat, bx, 0.65, 4.1, 2.8, 1.3, 0.9, 0, 0, 0, true);
    s1Batch.add(unitBoxGeo, concreteDarkMat, bx, 1.45, 4.1, 2.5, 0.35, 0.84);
    s1Batch.add(unitBoxGeo, concreteMat, bx, 0.65, -4.1, 2.8, 1.3, 0.9, 0, 0, 0, true);
  }
  for (const bz of [-2.4, 0, 2.4]) {
    s1Batch.add(unitBoxGeo, concreteMat, -8.0, 0.65, bz, 0.9, 1.3, 2.2, 0, 0, 0, true);
    s1Batch.add(unitBoxGeo, concreteMat, 8.0, 0.65, bz, 0.9, 1.3, 2.2, 0, 0, 0, true);
  }
  s1Batch.flushInto(stage1Blocks, trackGeo, true);

  const s2Batch = new StaticBatchCollector();
  for (const nx of [-5.4, 5.4]) {
    s2Batch.add(unitBoxGeo, sandbagMat, nx, 0.55, 2.8, 2.8, 1.1, 0.85, 0, 0, 0, true);
    s2Batch.add(unitBoxGeo, sandbagMat, nx - (nx < 0 ? 1.1 : -1.1), 0.55, 1.6, 0.85, 1.1, 2.1, 0, 0, 0, true);
    s2Batch.add(unitBoxGeo, gunMetalMat, nx, 1.22, 3.0, 0.24, 0.26, 0.9);
    s2Batch.add(unitBoxGeo, gunMetalMat, nx, 1.28, 3.7, 0.08, 0.08, 1.2);
    s2Batch.add(unitBoxGeo, oliveDarkMat, nx, 0.4, 2.0, 0.38, 0.72, 0.24);
    s2Batch.add(unitBoxGeo, oliveMat, nx, 1.05, 2.0, 0.48, 0.65, 0.28);
    s2Batch.add(unitBoxGeo, skinMat, nx, 1.52, 2.0, 0.32, 0.32, 0.32);
    s2Batch.add(unitBoxGeo, oliveDarkMat, nx, 1.72, 2.0, 0.38, 0.16, 0.38);
  }
  s2Batch.flushInto(stage2MgNests, trackGeo, true);

  const s3Batch = new StaticBatchCollector();
  s3Batch.add(unitBoxGeo, tentMat, 0, 1.35, -0.4, 5.2, 2.7, 3.8, 0, 0, 0, true);
  s3Batch.add(unitBoxGeo, oliveDarkMat, 0, 2.85, -0.4, 5.6, 0.45, 4.1);
  s3Batch.add(unitBoxGeo, woodCrateMat, -2.6, 0.45, 1.6, 1.1, 0.9, 1.1);
  s3Batch.add(unitBoxGeo, woodCrateMat, 2.6, 0.45, 1.6, 1.1, 0.9, 1.1);

  for (const tx of [-7.1, 7.1]) {
    for (const lx of [-1.0, 1.0]) {
      for (const lz of [-1.0, 1.0]) {
        s3Batch.add(unitBoxGeo, woodCrateMat, tx + lx, 2.25, -2.4 + lz, 0.26, 4.5, 0.26, 0, 0, 0, true);
      }
    }
    s3Batch.add(unitBoxGeo, woodCrateMat, tx, 4.5, -2.4, 2.7, 0.28, 2.7);
    s3Batch.add(unitBoxGeo, sandbagMat, tx, 5.15, -1.2, 2.5, 0.95, 0.45);
    s3Batch.add(unitBoxGeo, sandbagMat, tx, 5.15, -3.6, 2.5, 0.95, 0.45);
    s3Batch.add(unitBoxGeo, oliveDarkMat, tx, 6.85, -2.4, 3.0, 0.3, 3.0, 0, 0, 0, true);
    s3Batch.add(unitBoxGeo, oliveMat, tx, 5.3, -2.3, 0.44, 0.72, 0.26);
    s3Batch.add(unitBoxGeo, skinMat, tx, 5.8, -2.3, 0.3, 0.3, 0.3);
    s3Batch.add(unitBoxGeo, oliveDarkMat, tx, 6.0, -2.3, 0.36, 0.14, 0.36);
    s3Batch.add(unitBoxGeo, gunMetalMat, tx + 0.18, 5.45, -1.35, 0.08, 0.08, 1.45);
  }
  s3Batch.flushInto(stage3TowersTent, trackGeo, true);

  const s4Batch = new StaticBatchCollector();
  s4Batch.add(unitBoxGeo, oliveDarkMat, 3.4, 0.55, -1.6, 1.3, 1.1, 1.0);
  s4Batch.add(unitBoxGeo, wireMat, 3.4, 3.1, -1.6, 0.16, 5.2, 0.16);
  s4Batch.add(unitBoxGeo, beaconMat, 3.4, 5.6, -1.6, 0.7, 0.35, 0.35);
  s4Batch.flushInto(stage4MastFlag, trackGeo, true);

  addBox(stage4MastFlag, -3.4, 3.0, 1.6, 0.12, 6.0, 0.12, wireMat);
  const flagMesh = addBox(stage4MastFlag, -2.55, 5.4, 1.6, 1.65, 1.05, 0.08, flagBlueMat);
  addBox(flagMesh, 0, 0.33, 0, 1.0, 0.33, 1.05, gateWhiteMat);
  addBox(flagMesh, 0, -0.33, 0, 1.0, 0.33, 1.05, gateRedMat);

  // =========================================================================
  // 5. ANIMATED CONVOY ARRIVAL (Commander GAZ «Тигр» with long antennas + KamAZ-4310)
  // Clean pathing around Central Square Fountain (0, -17, r=3.5) and Outpost (z=-30..-22)
  // =========================================================================
  const convoyGroup = new THREE.Group();
  convoyGroup.visible = false;
  group.add(convoyGroup);

  const commanderTigr = buildProceduralTigrModel('commander_comms');
  const convoyKamazGroup = new THREE.Group();
  const convoyCmdGroup = new THREE.Group();
  convoyCmdGroup.visible = false;
  convoyGroup.add(commanderTigr.root, convoyKamazGroup, convoyCmdGroup);

  const kamazBatch = new StaticBatchCollector();
  buildStaticKamaz(kamazBatch, 0, 0, 0, false);
  kamazBatch.flushInto(convoyKamazGroup, trackGeo, true);

  const kamazExhaustTip = new THREE.Object3D();
  kamazExhaustTip.position.set(-1.1, 0.48, 3.15);
  convoyKamazGroup.add(kamazExhaustTip);

  const arrivalCmdArm = buildCommanderModel(convoyCmdGroup);

  // =========================================================================
  // 6. EXTENDED HIGHWAY WRECKS, BURNING VEHICLES & CORPSES ALONG APPROACH ROADS
  // Wrecks placed outside central lane z = -2.4 .. +2.4 so rescue Ural & convoy steer cleanly
  // =========================================================================
  const highwayCars: WreckCarSpec[] = [
    // Stretch 1 (West Base Gate -468 -> Village Edge -362)
    { x: -454, z: 5.0, yaw: 1.52, color: 0xb7b8af, variant: 'bukhanka', accentColor: 0xd0d0c6, burning: true },
    { x: -436, z: -4.8, yaw: 1.72, color: 0xc8c8c0, variant: 'sedan', accentColor: 0xd9a826, burning: true },
    { x: -418, z: 5.2, yaw: -1.42, color: 0x7c4f3d, variant: 'gazelle', accentColor: 0x623b2c, burning: true },
    { x: -396, z: -4.8, yaw: 1.48, color: 0xaa2e28, variant: 'suv', burning: true },
    { x: -378, z: 5.0, yaw: -1.62, color: 0x2f353b, variant: 'sedan', flipped: true },
    // Stretch 2 (Village Exit -204 -> Miass Entry -128)
    { x: -194, z: -4.8, yaw: 1.56, color: 0xd8b44c, variant: 'paz_bus', accentColor: 0xe8ddc2, burning: true },
    { x: -176, z: 5.2, yaw: 1.4, color: 0x264b75, variant: 'bukhanka', accentColor: 0xd9dde2, flipped: true },
    { x: -158, z: -4.8, yaw: -1.65, color: 0xaa2e28, variant: 'suv', burning: true },
    { x: -142, z: 4.9, yaw: 1.78, color: 0x2a2c30, variant: 'sedan', burning: true }
  ];

  const highwayProps: PhysicalPropSpec[] = [
    { id: 'hw_barrel_0', kind: 'barrel', x: -460, z: -6.2 },
    { id: 'hw_barrel_1', kind: 'barrel', x: -424, z: 6.4 },
    { id: 'hw_barrel_2', kind: 'barrel', x: -386, z: -6.2 },
    { id: 'hw_barrel_3', kind: 'barrel', x: -186, z: -6.2 },
    { id: 'hw_barrel_4', kind: 'barrel', x: -148, z: 6.4 },
    { id: 'hw_crate_0', kind: 'crate', x: -444, z: -6.8, yaw: 0.2 },
    { id: 'hw_crate_1', kind: 'crate', x: -404, z: 6.6, yaw: -0.3 },
    { id: 'hw_crate_2', kind: 'crate', x: -166, z: 6.2, yaw: -0.25 },
    { id: 'hw_barrier_0', kind: 'barrier', x: -450, z: -5.2, yaw: 1.48 },
    { id: 'hw_barrier_1', kind: 'barrier', x: -390, z: 5.2, yaw: 1.55 },
    { id: 'hw_weak_0', kind: 'weak_barricade', x: -368, z: 1.0, yaw: 1.55 },
    { id: 'hw_weak_1', kind: 'weak_barricade', x: -150, z: 1.0, yaw: 1.55 },
    // Fallen corpses along both highway stretches
    { id: 'hw_corpse_0', kind: 'corpse', x: -452, z: 1.4, yaw: 0.6, color: 0x45523b },
    { id: 'hw_corpse_1', kind: 'corpse', x: -430, z: -2.4, yaw: -0.9, color: 0x5c4b42 },
    { id: 'hw_corpse_2', kind: 'corpse', x: -408, z: 2.2, yaw: 1.4, color: 0x3b4450 },
    { id: 'hw_corpse_3', kind: 'corpse', x: -384, z: -1.8, yaw: -2.1, color: 0x563c37 },
    { id: 'hw_corpse_4', kind: 'corpse', x: -190, z: 2.2, yaw: -1.5, color: 0x2e3b4a },
    { id: 'hw_corpse_5', kind: 'corpse', x: -168, z: -2.0, yaw: 0.3, color: 0x4b4c4e },
    { id: 'hw_corpse_6', kind: 'corpse', x: -138, z: 1.8, yaw: 2.4, color: 0x543f39 }
  ];

  const corpseDecalSpots = highwayProps
    .filter((p) => p.kind === 'corpse')
    .map((p) => ({ x: p.x, z: p.z }));

  let gateTargetAngle = 0;
  let gateAngle = 0;
  let currentOutpostProgress = 0;
  let currentConvoyProgress = 0;
  let convoyWheelPhase = 0;
  let tigrDrivingSpeed = 0;
  let kamazDrivingSpeed = 0;
  let convoyExhaustAccum = 0;
  const prevTigrPos = new THREE.Vector3(-72, 0, 2.0);
  const prevKamazPos = new THREE.Vector3(-84, 0, 3.2);
  const exhaustWorldScratch = new THREE.Vector3();
  const convoyTigrCollider: DynamicVehicleCollider = {
    id: 'convoy_tigr',
    x: -72,
    z: 2.0,
    yaw: -Math.PI * 0.5,
    halfW: 1.16,
    halfL: 2.48,
    radius: 2.25,
    vx: 0,
    vz: 0,
    speed: 0,
    mass: 6.2,
    isMoving: false
  };
  const convoyKamazCollider: DynamicVehicleCollider = {
    id: 'convoy_kamaz',
    x: -84,
    z: 3.2,
    yaw: -Math.PI * 0.5,
    halfW: 1.32,
    halfL: 3.3,
    radius: 2.4,
    vx: 0,
    vz: 0,
    speed: 0,
    mass: 11.5,
    isMoving: false
  };

  const setGateOpen = (open: boolean): void => {
    gateTargetAngle = open ? -1.35 : 0;
    gateCollider.active = !open;
  };

  const setOutpostProgress = (progress: number): void => {
    const p = THREE.MathUtils.clamp(progress, 0, 1);
    currentOutpostProgress = p;
    if (p <= 0.01) {
      outpostGroup.visible = false;
      return;
    }
    outpostGroup.visible = true;
    stage1Blocks.visible = p >= 0.04;
    stage1Blocks.scale.y = THREE.MathUtils.clamp((p - 0.04) / 0.24, 0.1, 1);

    stage2MgNests.visible = p >= 0.28;
    stage2MgNests.scale.y = THREE.MathUtils.clamp((p - 0.28) / 0.26, 0.1, 1);

    stage3TowersTent.visible = p >= 0.54;
    stage3TowersTent.scale.y = THREE.MathUtils.clamp((p - 0.54) / 0.28, 0.1, 1);

    stage4MastFlag.visible = p >= 0.82;
    stage4MastFlag.scale.y = THREE.MathUtils.clamp((p - 0.82) / 0.18, 0.1, 1);
  };

  const setConvoyProgress = (progress: number): void => {
    const p = THREE.MathUtils.clamp(progress, 0, 1);
    currentConvoyProgress = p;
    if (p <= 0.005) {
      convoyGroup.visible = false;
      convoyCmdGroup.visible = false;
      tigrDrivingSpeed = 0;
      kamazDrivingSpeed = 0;
      prevTigrPos.set(-72, 0, 2.0);
      prevKamazPos.set(-84, 0, 3.2);
      return;
    }
    convoyGroup.visible = true;

    // Commander GAZ «Тигр» enters west avenue along z = 2.0, turns into west flank (-13.5, -14.5)
    const tigrDriveT = THREE.MathUtils.clamp(p / 0.78, 0, 1);
    let tigrSteer = 0;
    if (tigrDriveT < 0.72) {
      const seg = tigrDriveT / 0.72;
      const ease = 1 - Math.pow(1 - seg, 1.8);
      commanderTigr.root.position.set(THREE.MathUtils.lerp(-72, -13.5, ease), 0, 2.0);
      commanderTigr.root.rotation.y = -Math.PI * 0.5;
    } else {
      const turn = (tigrDriveT - 0.72) / 0.28;
      const smooth = turn * turn * (3 - 2 * turn);
      commanderTigr.root.position.set(-13.5, 0, THREE.MathUtils.lerp(2.0, -14.5, smooth));
      commanderTigr.root.rotation.y = THREE.MathUtils.lerp(-Math.PI * 0.5, 0.24, smooth);
      if (turn > 0.02 && turn < 0.85) tigrSteer = 0.26;
    }
    const tigrStep = commanderTigr.root.position.distanceTo(prevTigrPos);
    prevTigrPos.copy(commanderTigr.root.position);
    tigrDrivingSpeed = tigrStep > 0.002 && tigrDriveT < 0.995 ? 8.5 : 0;
    convoyWheelPhase += tigrStep * 1.9;
    commanderTigr.setWheelPhase(convoyWheelPhase, tigrSteer);
    commanderTigr.setSuspensionTilt(
      tigrDrivingSpeed > 0.5 && tigrDriveT > 0.9 ? 0.035 : 0,
      tigrSteer * -0.09,
      0
    );

    // KamAZ-4310 stays on Prospekt z = 3.2 past Fountain, then turns north at x = +13.5 -> parks at (13.5, -14.5)
    const kamazDriveT = THREE.MathUtils.clamp((p - 0.08) / 0.78, 0, 1);
    if (kamazDriveT < 0.76) {
      const seg = kamazDriveT / 0.76;
      const ease = 1 - Math.pow(1 - seg, 1.8);
      convoyKamazGroup.position.set(THREE.MathUtils.lerp(-84, 13.5, ease), 0, 3.2);
      convoyKamazGroup.rotation.y = -Math.PI * 0.5;
    } else {
      const turn = (kamazDriveT - 0.76) / 0.24;
      const smooth = turn * turn * (3 - 2 * turn);
      convoyKamazGroup.position.set(13.5, 0, THREE.MathUtils.lerp(3.2, -14.5, smooth));
      convoyKamazGroup.rotation.y = THREE.MathUtils.lerp(-Math.PI * 0.5, -0.26, smooth);
    }
    const kamazStep = convoyKamazGroup.position.distanceTo(prevKamazPos);
    prevKamazPos.copy(convoyKamazGroup.position);
    kamazDrivingSpeed = kamazStep > 0.002 && kamazDriveT < 0.995 ? 7.5 : 0;

    // Base Commander steps cleanly out of «Тигр» onto open square between Тигр and Fountain (-8.5, -16.8)
    if (p >= 0.8) {
      convoyCmdGroup.visible = true;
      const stepT = THREE.MathUtils.clamp((p - 0.8) / 0.18, 0, 1);
      convoyCmdGroup.position.set(
        THREE.MathUtils.lerp(-11.2, -8.5, stepT),
        0,
        THREE.MathUtils.lerp(-14.5, -16.8, stepT)
      );
      convoyCmdGroup.rotation.y = 0.25;
    } else {
      convoyCmdGroup.visible = false;
    }
  };

  const update = (
    dt: number,
    elapsedSec: number,
    windStrength = 1.0,
    effectsPool?: EffectsPool
  ): void => {
    if (Math.abs(gateTargetAngle - gateAngle) > 0.005) {
      gateAngle = THREE.MathUtils.lerp(gateAngle, gateTargetAngle, 1 - Math.exp(-5.5 * dt));
      gatePostPivot.rotation.x = gateAngle;
    }
    commanderArm.rotation.x = -0.35 + Math.sin(elapsedSec * 3.1) * 0.18;
    commanderRoot.position.y = Math.abs(Math.sin(elapsedSec * 2.2)) * 0.03;

    const flutterAmp = 0.12 + windStrength * 0.14;
    const flutterSpeed = 4.2 + windStrength * 2.4;
    baseFlagPivot.rotation.y = Math.sin(elapsedSec * flutterSpeed) * flutterAmp;

    if (convoyGroup.visible) {
      commanderTigr.setAntennaSway(elapsedSec, tigrDrivingSpeed, windStrength);

      if (effectsPool) {
        convoyExhaustAccum += dt;
        if (convoyExhaustAccum >= 0.16) {
          convoyExhaustAccum = 0;
          convoyGroup.updateMatrixWorld(true);
          commanderTigr.exhaustTip.getWorldPosition(exhaustWorldScratch);
          const tYaw = commanderTigr.root.rotation.y;
          effectsPool.spawnExhaustSmoke(
            exhaustWorldScratch,
            Math.sin(tYaw),
            Math.cos(tYaw),
            tigrDrivingSpeed > 0.5 ? 0.72 : 0.22
          );
          if (currentConvoyProgress >= 0.08) {
            kamazExhaustTip.getWorldPosition(exhaustWorldScratch);
            const kYaw = convoyKamazGroup.rotation.y;
            effectsPool.spawnExhaustSmoke(
              exhaustWorldScratch,
              Math.sin(kYaw),
              Math.cos(kYaw),
              kamazDrivingSpeed > 0.5 ? 0.85 : 0.28
            );
          }
        }
      }
    }

    if (currentConvoyProgress >= 0.8) {
      arrivalCmdArm.rotation.x = -1.9 + Math.sin(elapsedSec * 3.5) * 0.1;
    }

    if (currentOutpostProgress >= 0.82) {
      flagMesh.rotation.y = Math.sin(elapsedSec * (flutterSpeed + 0.6)) * flutterAmp;
    }
  };

  const reset = (): void => {
    gateTargetAngle = 0;
    gateAngle = 0;
    gatePostPivot.rotation.x = 0;
    gateCollider.active = true;
    setOutpostProgress(0);
    setConvoyProgress(0);
  };

  const dispose = (): void => {
    commanderTigr.dispose();
    for (const g of geometries) g.dispose();
    for (const m of materials) m.dispose();
    for (const c of pbrCleanups) c.dispose();
  };

  const appendConvoyColliders = (out: DynamicVehicleCollider[]): void => {
    if (!convoyGroup.visible) return;
    const tYaw = commanderTigr.root.rotation.y;
    convoyTigrCollider.x = commanderTigr.root.position.x;
    convoyTigrCollider.z = commanderTigr.root.position.z;
    convoyTigrCollider.yaw = tYaw;
    convoyTigrCollider.vx = -Math.sin(tYaw) * tigrDrivingSpeed;
    convoyTigrCollider.vz = -Math.cos(tYaw) * tigrDrivingSpeed;
    convoyTigrCollider.speed = tigrDrivingSpeed;
    convoyTigrCollider.isMoving = tigrDrivingSpeed >= 1.5;
    out.push(convoyTigrCollider);

    if (currentConvoyProgress >= 0.08) {
      const kYaw = convoyKamazGroup.rotation.y;
      convoyKamazCollider.x = convoyKamazGroup.position.x;
      convoyKamazCollider.z = convoyKamazGroup.position.z;
      convoyKamazCollider.yaw = kYaw;
      convoyKamazCollider.vx = -Math.sin(kYaw) * kamazDrivingSpeed;
      convoyKamazCollider.vz = -Math.cos(kYaw) * kamazDrivingSpeed;
      convoyKamazCollider.speed = kamazDrivingSpeed;
      convoyKamazCollider.isMoving = kamazDrivingSpeed >= 1.5;
      out.push(convoyKamazCollider);
    }
  };

  return {
    controller: {
      group,
      gateCollider,
      setGateOpen,
      setOutpostProgress,
      setConvoyProgress,
      appendConvoyColliders,
      update,
      reset,
      dispose
    },
    extraColliders,
    highwayCars,
    highwayProps,
    corpseDecalSpots
  };
}
