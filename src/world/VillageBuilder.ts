import * as THREE from 'three';
import { BoxCollider } from '../core/types';
import { TreeSpotSpec } from '../physics/DestructibleTreeSystem';
import { PhysicalPropSpec } from '../physics/PhysicalPropSystem';
import { WreckCarSpec } from '../physics/VehicleWreckSystem';
import {
  createDirtRoadPbr,
  createHighResBrickPbr,
  createHighResCorrugatedMetalPbr,
  createHighResGrassPbr,
  createHighResWaterRippleTexture,
  createHighResWoodLogPbr
} from './ProceduralTextures';
import { StaticBatchCollector, makeTransformMatrix } from './StaticBatchCollector';

export interface VillageBuildResult {
  group: THREE.Group;
  extraColliders: BoxCollider[];
  villageCars: WreckCarSpec[];
  villageProps: PhysicalPropSpec[];
  villageTrees: TreeSpotSpec[];
  corpseDecalSpots: { x: number; z: number }[];
  houseCount: number;
  evacuationZone: { x: number; z: number };
  setWetSurface: (wetness: number) => void;
  dispose: () => void;
}

function createMat(
  hex: number,
  tracked: THREE.Material[],
  roughness = 0.86,
  metalness = 0.06
): THREE.MeshStandardMaterial {
  const mat = new THREE.MeshStandardMaterial({ color: hex, roughness, metalness });
  tracked.push(mat);
  return mat;
}

/**
 * Builds the expanded Russian Village Settlement («Посёлок Береговой») along the highway
 * between the Western Military Base and Miass (x = -360 .. -205, z = -72 .. +62):
 * - 18 distinct Russian izba / brick / two-story village houses on both North & South sides of the highway
 * - Intersecting dirt lanes, fenced homestead yards, vegetable plots, greenhouses, firewood, haystacks
 * - Village shop («МАГАЗИН ПРОДУКТЫ») + evacuation plaza, blue tractor + trailer, ruined wooden church, rusty water tower
 * - Roadside creeks, bus stop shelter, highway sign, birch & pine groves, abandoned wrecks & corpses
 */
export function buildVillageSettlement(): VillageBuildResult {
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

  const disposables: { dispose: () => void }[] = [];

  const grassPbr = createHighResGrassPbr(12, 6);
  const dirtPbr = createDirtRoadPbr(10, 2);
  const woodLogPbr = createHighResWoodLogPbr(2, 2);
  const brickPbr = createHighResBrickPbr('#944f3c', '#746b60', 2, 2);
  const slateRoofPbr = createHighResCorrugatedMetalPbr('#596066', 2, 2);
  const rustRoofPbr = createHighResCorrugatedMetalPbr('#8b4c34', 2, 2);
  const greenRoofPbr = createHighResCorrugatedMetalPbr('#3e5b42', 2, 2);
  const creekWaterTex = createHighResWaterRippleTexture(4, 2);
  disposables.push(grassPbr, dirtPbr, woodLogPbr, brickPbr, slateRoofPbr, rustRoofPbr, greenRoofPbr);
  if (creekWaterTex) disposables.push(creekWaterTex);

  const grassMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: grassPbr.map ? 0xffffff : 0x4a5932,
      map: grassPbr.map ?? null,
      bumpMap: grassPbr.bumpMap ?? null,
      bumpScale: 0.04,
      roughness: 0.94,
      metalness: 0.02
    })
  );
  const dirtRoadMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: dirtPbr.map ? 0xffffff : 0x6e5b43,
      map: dirtPbr.map ?? null,
      bumpMap: dirtPbr.bumpMap ?? null,
      bumpScale: 0.04,
      roughness: 0.92,
      metalness: 0.03
    })
  );
  const mudMat = createMat(0x544532, materials, 0.88, 0.05);
  const waterMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: creekWaterTex ? 0xd9f2f7 : 0x325866,
      map: creekWaterTex ?? null,
      roughness: 0.14,
      metalness: 0.48
    })
  );
  const woodLogMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: woodLogPbr.map ? 0xffffff : 0x7c5a3c,
      map: woodLogPbr.map ?? null,
      bumpMap: woodLogPbr.bumpMap ?? null,
      bumpScale: 0.03,
      roughness: 0.88,
      metalness: 0.04
    })
  );
  const woodDarkMat = createMat(0x4e3927, materials);
  const woodFenceMat = createMat(0x886b4a, materials);
  const brickWarmMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: brickPbr.map ? 0xffffff : 0x944f3c,
      map: brickPbr.map ?? null,
      bumpMap: brickPbr.bumpMap ?? null,
      bumpScale: 0.035,
      roughness: 0.86,
      metalness: 0.05
    })
  );
  const plasterMat = createMat(0xcac4b5, materials);
  const ochreMat = createMat(0xc69c64, materials);
  const slateRoofMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: slateRoofPbr.map ? 0xffffff : 0x596066,
      map: slateRoofPbr.map ?? null,
      bumpMap: slateRoofPbr.bumpMap ?? null,
      bumpScale: 0.035,
      roughness: 0.72,
      metalness: 0.22
    })
  );
  const rustRoofMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: rustRoofPbr.map ? 0xffffff : 0x8b4c34,
      map: rustRoofPbr.map ?? null,
      bumpMap: rustRoofPbr.bumpMap ?? null,
      bumpScale: 0.035,
      roughness: 0.76,
      metalness: 0.24
    })
  );
  const greenRoofMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: greenRoofPbr.map ? 0xffffff : 0x3e5b42,
      map: greenRoofPbr.map ?? null,
      bumpMap: greenRoofPbr.bumpMap ?? null,
      bumpScale: 0.035,
      roughness: 0.72,
      metalness: 0.2
    })
  );
  const shopSignMat = createMat(0xb5342b, materials);
  const roadSignBlueMat = createMat(0x1f5ca8, materials);
  const tealTrimMat = createMat(0x448088, materials);
  const glassMat = createMat(0x1d313d, materials, 0.18, 0.68);
  const warmWindowMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0xffd280,
      emissive: 0xffa73b,
      emissiveIntensity: 0.55,
      roughness: 0.28,
      metalness: 0.25
    })
  );
  const greenhouseMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0x9fd0d6,
      transparent: true,
      opacity: 0.65,
      roughness: 0.2,
      metalness: 0.2
    })
  );
  const hayMat = createMat(0xc5a24a, materials, 0.95);
  const cropGreenMat = createMat(0x528c3b, materials, 0.92);
  const tractorBlueMat = createMat(0x2568a8, materials, 0.55, 0.35);
  const tireMat = createMat(0x1a1c1e, materials, 0.9);
  const oliveMat = createMat(0x4f5e36, materials, 0.76, 0.15);
  const concreteMat = createMat(0x8a8f8a, materials, 0.85, 0.08);
  const metalMat = createMat(0x61676d, materials, 0.5, 0.45);
  const emberMat = trackMat(new THREE.MeshBasicMaterial({ color: 0xff8a24 }));

  const unitBox = trackGeo(new THREE.BoxGeometry(1, 1, 1));
  const unitCyl = trackGeo(new THREE.CylinderGeometry(1, 1, 1, 8));
  const unitCone = trackGeo(new THREE.ConeGeometry(1, 1, 7));

  const batch = new StaticBatchCollector();

  // 1. Expanded Village Terrain Pads (x = -360 .. -205)
  batch.add(unitBox, grassMat, -282.5, 0.02, -43, 158, 0.06, 66);
  batch.add(unitBox, grassMat, -282.5, 0.02, 36, 158, 0.06, 54);

  // Intersecting village dirt lanes (North & South)
  batch.add(unitBox, dirtRoadMat, -282.5, 0.055, -26, 146, 0.05, 5.4);
  batch.add(unitBox, dirtRoadMat, -282.5, 0.055, -48, 140, 0.05, 4.8);
  batch.add(unitBox, dirtRoadMat, -282.5, 0.055, 22, 142, 0.05, 5.0);
  // N-S Village connector roads (turning off main highway z = -8 .. +10)
  for (const laneX of [-336, -284, -236]) {
    batch.add(unitBox, dirtRoadMat, laneX, 0.055, -34, 6.2, 0.05, 54);
  }
  for (const southLaneX of [-324, -270, -228]) {
    batch.add(unitBox, dirtRoadMat, southLaneX, 0.055, 24, 5.6, 0.05, 32);
  }
  // Central Evacuation Square dirt/gravel apron in front of Shop (-274, -12)
  batch.add(unitBox, dirtRoadMat, -272, 0.06, -12.5, 24, 0.05, 7.5);

  // Muddy puddle & roadside creeks south and northwest
  batch.add(unitBox, mudMat, -304, 0.04, 15.8, 22, 0.05, 6.4, 0, -0.15, 0);
  batch.add(unitBox, waterMat, -304, 0.068, 15.8, 18, 0.04, 4.2, 0, -0.15, 0);
  batch.add(unitBox, mudMat, -242, 0.04, 15.5, 16, 0.05, 5.4, 0, 0.14, 0);
  batch.add(unitBox, waterMat, -242, 0.068, 15.5, 13, 0.04, 3.6, 0, 0.14, 0);

  // Wooden roadside memorial cross (on shoulder near pond)
  batch.add(unitBox, concreteMat, -318, 0.25, 13.5, 1.3, 0.5, 1.3);
  batch.add(unitBox, woodDarkMat, -318, 1.45, 13.5, 0.2, 2.2, 0.2);
  batch.add(unitBox, woodDarkMat, -318, 1.85, 13.5, 1.0, 0.16, 0.16);

  let houseCount = 0;

  // Helper: Pitched Gable House + Chimney + Porch + Windows
  const addGableHouse = (
    x: number,
    z: number,
    w: number,
    h: number,
    d: number,
    ry: number,
    wallMat: THREE.Material,
    roofMat: THREE.Material,
    trimMat: THREE.Material
  ): void => {
    houseCount++;
    const pm = makeTransformMatrix(x, z, ry);
    batch.add(unitBox, concreteMat, 0, 0.2, 0, w + 0.3, 0.4, d + 0.3, 0, 0, 0, false, pm);
    batch.add(unitBox, wallMat, 0, 0.4 + h * 0.5, 0, w, h, d, 0, 0, 0, true, pm);

    const slopeTilt = 0.52;
    const slopeW = w * 0.62;
    const roofBaseY = 0.4 + h;
    batch.add(
      unitBox,
      roofMat,
      -w * 0.26,
      roofBaseY + 0.72,
      0,
      slopeW,
      0.18,
      d + 0.8,
      0,
      0,
      slopeTilt,
      true,
      pm
    );
    batch.add(
      unitBox,
      roofMat,
      w * 0.26,
      roofBaseY + 0.72,
      0,
      slopeW,
      0.18,
      d + 0.8,
      0,
      0,
      -slopeTilt,
      true,
      pm
    );
    batch.add(unitBox, wallMat, 0, roofBaseY + 0.48, d * 0.48, w * 0.6, 0.95, 0.22, 0, 0, 0, false, pm);
    batch.add(unitBox, wallMat, 0, roofBaseY + 0.48, -d * 0.48, w * 0.6, 0.95, 0.22, 0, 0, 0, false, pm);
    batch.add(unitBox, brickWarmMat, w * 0.2, roofBaseY + 1.45, -d * 0.15, 0.65, 1.35, 0.65, 0, 0, 0, true, pm);

    for (const wz of [-d * 0.24, d * 0.24]) {
      const winMat = (houseCount + (wz > 0 ? 1 : 0)) % 3 === 0 ? warmWindowMat : glassMat;
      batch.add(unitBox, trimMat, -w * 0.5 - 0.04, 1.7, wz, 0.12, 1.05, 0.95, 0, 0, 0, false, pm);
      batch.add(unitBox, winMat, -w * 0.5 - 0.07, 1.7, wz, 0.08, 0.76, 0.68, 0, 0, 0, false, pm);
      batch.add(unitBox, trimMat, w * 0.5 + 0.04, 1.7, wz, 0.12, 1.05, 0.95, 0, 0, 0, false, pm);
      batch.add(unitBox, winMat, w * 0.5 + 0.07, 1.7, wz, 0.08, 0.76, 0.68, 0, 0, 0, false, pm);
    }
    batch.add(unitBox, woodDarkMat, 0, 0.35, d * 0.5 + 0.85, 2.2, 0.45, 1.4, 0, 0, 0, false, pm);
    batch.add(unitBox, roofMat, 0, 2.55, d * 0.5 + 0.85, 2.5, 0.16, 1.6, 0, 0, 0, false, pm);
    // Firewood log pile next to every second izba
    if (houseCount % 2 === 1) {
      batch.add(unitBox, woodLogMat, w * 0.5 + 0.55, 0.42, 0.2, 0.75, 0.84, 1.9, 0, 0, 0, true, pm);
      batch.add(unitBox, slateRoofMat, w * 0.5 + 0.55, 0.9, 0.2, 0.9, 0.1, 2.05, 0, 0, 0, false, pm);
    }
    // Roadside wooden bench facing the lane
    if (houseCount % 3 === 1) {
      batch.add(unitBox, woodDarkMat, -w * 0.5 - 1.0, 0.36, 0, 0.45, 0.12, 1.6, 0, 0, 0, false, pm);
      batch.add(unitBox, woodDarkMat, -w * 0.5 - 1.0, 0.18, -0.6, 0.38, 0.36, 0.14, 0, 0, 0, false, pm);
      batch.add(unitBox, woodDarkMat, -w * 0.5 - 1.0, 0.18, 0.6, 0.38, 0.36, 0.14, 0, 0, 0, false, pm);
    }

    const halfX = Math.abs(Math.cos(ry)) * (w * 0.5) + Math.abs(Math.sin(ry)) * (d * 0.5);
    const halfZ = Math.abs(Math.sin(ry)) * (w * 0.5) + Math.abs(Math.cos(ry)) * (d * 0.5);
    extraColliders.push({
      minX: x - halfX - 0.35,
      maxX: x + halfX + 0.35,
      minZ: z - halfZ - 0.35,
      maxZ: z + halfZ + 0.35
    });
  };

  const addFencePerimeter = (cx: number, cz: number, w: number, d: number, gateSide: 'south' | 'east'): void => {
    const hw = w * 0.5;
    const hd = d * 0.5;
    if (gateSide === 'south') {
      batch.add(unitBox, woodFenceMat, cx, 0.55, cz - hd, w, 1.1, 0.18, 0, 0, 0, true);
      batch.add(unitBox, woodFenceMat, cx - hw, 0.55, cz, 0.18, 1.1, d, 0, 0, 0, true);
      batch.add(unitBox, woodFenceMat, cx + hw, 0.55, cz, 0.18, 1.1, d, 0, 0, 0, true);
      batch.add(unitBox, woodFenceMat, cx - hw * 0.55, 0.55, cz + hd, w * 0.45, 1.1, 0.18, 0, 0, 0, true);
      batch.add(unitBox, woodFenceMat, cx + hw * 0.55, 0.55, cz + hd, w * 0.45, 1.1, 0.18, 0, 0, 0, true);
    } else {
      batch.add(unitBox, woodFenceMat, cx, 0.55, cz - hd, w, 1.1, 0.18, 0, 0, 0, true);
      batch.add(unitBox, woodFenceMat, cx, 0.55, cz + hd, w, 1.1, 0.18, 0, 0, 0, true);
      batch.add(unitBox, woodFenceMat, cx - hw, 0.55, cz, 0.18, 1.1, d, 0, 0, 0, true);
      batch.add(unitBox, woodFenceMat, cx + hw, 0.55, cz - hd * 0.55, 0.18, 1.1, d * 0.45, 0, 0, 0, true);
      batch.add(unitBox, woodFenceMat, cx + hw, 0.55, cz + hd * 0.55, 0.18, 1.1, d * 0.45, 0, 0, 0, true);
    }
  };

  const addGardenPatch = (x: number, z: number): void => {
    for (let r = -1; r <= 1; r++) {
      batch.add(unitBox, mudMat, x, 0.1, z + r * 1.1, 4.4, 0.18, 0.72);
      for (let c = -1.6; c <= 1.6; c += 0.8) {
        batch.add(unitBox, cropGreenMat, x + c, 0.28, z + r * 1.1, 0.42, 0.28, 0.42);
      }
    }
  };

  const addGreenhouse = (x: number, z: number): void => {
    batch.add(unitBox, woodDarkMat, x, 0.15, z, 4.2, 0.3, 2.4);
    batch.add(unitBox, greenhouseMat, x, 1.05, z, 4.0, 1.6, 2.2);
  };

  const addHaystack = (x: number, z: number): void => {
    batch.add(unitCyl, hayMat, x, 0.75, z, 1.5, 1.5, 1.5, 0, 0, 0, true);
    batch.add(unitCone, hayMat, x, 1.9, z, 1.55, 0.9, 1.55, 0, 0, 0, true);
  };

  // =========================================================================
  // 2. 18 DISTINCT VILLAGE HOUSES + GARDENS + FARMYARDS
  // =========================================================================
  // West North District (Houses 1-6)
  addGableHouse(-350, -21, 6.0, 2.7, 7.2, 0, woodLogMat, slateRoofMat, tealTrimMat);
  addFencePerimeter(-350, -22, 14, 13, 'south');
  addGardenPatch(-352, -32);

  addGableHouse(-350, -39, 6.4, 2.8, 7.8, Math.PI * 0.5, brickWarmMat, rustRoofMat, plasterMat);
  addFencePerimeter(-350, -40, 15, 13, 'east');
  addGreenhouse(-353, -44);

  addGableHouse(-350, -59, 6.2, 2.8, 7.4, 0, woodLogMat, greenRoofMat, tealTrimMat);
  addHaystack(-354, -66);

  addGableHouse(-322, -18, 5.8, 2.7, 7.0, Math.PI * 0.5, plasterMat, slateRoofMat, tealTrimMat);
  addFencePerimeter(-322, -19, 14, 12, 'south');
  addGardenPatch(-317, -14);

  addGableHouse(-322, -38, 6.4, 2.8, 7.8, 0, woodLogMat, slateRoofMat, plasterMat);
  addFencePerimeter(-322, -40, 16, 14, 'south');
  addGreenhouse(-316, -42);
  batch.add(unitBox, woodDarkMat, -328, 0.12, -35, 1.0, 0.2, 1.0);
  batch.add(unitBox, emberMat, -328, 0.32, -35, 0.55, 0.36, 0.55);

  addGableHouse(-322, -59, 6.6, 2.9, 8.0, 0, ochreMat, rustRoofMat, plasterMat);
  addHaystack(-314, -63);

  // Central North District (Houses 7-10)
  addGableHouse(-298, -36, 6.2, 2.8, 7.4, 0, woodLogMat, rustRoofMat, tealTrimMat);
  addFencePerimeter(-298, -38, 15, 14, 'south');
  addGardenPatch(-302, -41);

  addGableHouse(-298, -58, 6.0, 2.8, 7.4, Math.PI * 0.5, brickWarmMat, slateRoofMat, plasterMat);
  addGreenhouse(-294, -62);

  addGableHouse(-268, -36, 6.4, 2.9, 7.8, 0, plasterMat, greenRoofMat, tealTrimMat);
  addFencePerimeter(-268, -38, 15, 14, 'south');
  addGardenPatch(-264, -42);

  addGableHouse(-268, -58, 6.0, 2.7, 7.2, 0, woodLogMat, slateRoofMat, plasterMat);
  addHaystack(-274, -64);

  // East North District (Houses 11-13)
  addGableHouse(-246, -18, 5.8, 2.7, 7.0, Math.PI * 0.5, brickWarmMat, slateRoofMat, tealTrimMat);
  addFencePerimeter(-246, -19, 14, 12, 'south');
  addGardenPatch(-241, -14);

  addGableHouse(-246, -38, 6.2, 2.8, 7.6, 0, woodLogMat, rustRoofMat, plasterMat);
  addFencePerimeter(-246, -40, 15, 14, 'south');
  addGreenhouse(-250, -43);

  addGableHouse(-222, -57, 6.6, 3.0, 8.0, 0, ochreMat, slateRoofMat, plasterMat);
  addFencePerimeter(-222, -58, 16, 14, 'south');
  addHaystack(-215, -62);

  // South Side of Highway Houses (Houses 14-18)
  addGableHouse(-344, 30, 6.2, 2.8, 7.6, Math.PI, woodLogMat, slateRoofMat, tealTrimMat);
  addFencePerimeter(-344, 31, 15, 14, 'south');
  addGardenPatch(-348, 36);

  addGableHouse(-312, 34, 6.4, 2.8, 7.8, Math.PI, brickWarmMat, rustRoofMat, plasterMat);
  addFencePerimeter(-312, 35, 15, 14, 'south');
  addGreenhouse(-306, 40);

  addGableHouse(-284, 34, 6.2, 2.9, 7.6, Math.PI, plasterMat, greenRoofMat, tealTrimMat);
  addFencePerimeter(-284, 35, 16, 14, 'south');
  addGardenPatch(-288, 41);

  addGableHouse(-252, 32, 6.0, 2.7, 7.4, Math.PI * 0.5, woodLogMat, slateRoofMat, plasterMat);
  addFencePerimeter(-252, 33, 15, 14, 'south');
  addHaystack(-258, 39);

  addGableHouse(-218, 31, 6.4, 2.8, 7.8, Math.PI, ochreMat, rustRoofMat, plasterMat);
  addFencePerimeter(-218, 32, 15, 14, 'south');
  addGardenPatch(-214, 38);

  // 3. Village Grocery Shop («МАГАЗИН ПРОДУКТЫ») at (-286, -18.5) beside Evacuation Plaza
  const shopPm = makeTransformMatrix(-286, -18.5, 0);
  batch.add(unitBox, concreteMat, 0, 0.25, 0, 8.6, 0.5, 6.0, 0, 0, 0, false, shopPm);
  batch.add(unitBox, plasterMat, 0, 1.85, 0, 8.0, 2.7, 5.2, 0, 0, 0, true, shopPm);
  batch.add(unitBox, rustRoofMat, 0, 3.45, 0, 8.6, 0.45, 5.8, -0.08, 0, 0, true, shopPm);
  batch.add(unitBox, shopSignMat, 0, 3.05, 2.72, 6.4, 0.65, 0.16, 0, 0, 0, false, shopPm);
  batch.add(unitBox, glassMat, -2.0, 1.65, 2.64, 2.2, 1.3, 0.12, 0, 0, 0, false, shopPm);
  batch.add(unitBox, woodDarkMat, 1.4, 1.45, 2.64, 1.2, 2.1, 0.12, 0, 0, 0, false, shopPm);
  extraColliders.push({ minX: -290.5, maxX: -281.5, minZ: -21.8, maxZ: -15.2 });

  // Static UAZ-469 parked outside shop (-278, -19.2)
  const uazPm = makeTransformMatrix(-278, -19.2, -0.4);
  batch.add(unitBox, oliveMat, 0, 0.68, 0, 1.82, 0.62, 3.65, 0, 0, 0, true, uazPm);
  batch.add(unitBox, woodDarkMat, 0, 1.28, 0.22, 1.72, 0.72, 2.1, 0, 0, 0, true, uazPm);
  batch.add(unitBox, glassMat, 0, 1.18, -0.82, 1.56, 0.48, 0.1, 0, 0, 0, false, uazPm);
  for (const wx of [-0.94, 0.94]) {
    for (const wz of [-1.15, 1.15]) {
      batch.add(unitCyl, tireMat, wx, 0.4, wz, 0.4, 0.28, 0.4, 0, 0, Math.PI * 0.5, false, uazPm);
    }
  }
  extraColliders.push({ minX: -280.0, maxX: -276.0, minZ: -21.2, maxZ: -17.2 });

  // 4. Blue Village Tractor + Trailer at (-338, -13.5)
  const trPm = makeTransformMatrix(-338, -13.5, 0.45);
  batch.add(unitBox, tractorBlueMat, 0, 0.95, -0.35, 1.45, 0.85, 2.25, 0, 0, 0, true, trPm);
  batch.add(unitBox, tractorBlueMat, 0, 1.72, 0.35, 1.3, 1.1, 1.15, 0, 0, 0, true, trPm);
  batch.add(unitBox, glassMat, 0, 1.78, -0.22, 1.1, 0.62, 0.1, 0, 0, 0, false, trPm);
  batch.add(unitCyl, tireMat, -0.82, 0.62, 0.45, 0.62, 0.36, 0.62, 0, 0, Math.PI * 0.5, false, trPm);
  batch.add(unitCyl, tireMat, 0.82, 0.62, 0.45, 0.62, 0.36, 0.62, 0, 0, Math.PI * 0.5, false, trPm);
  batch.add(unitCyl, tireMat, -0.72, 0.38, -1.15, 0.38, 0.24, 0.38, 0, 0, Math.PI * 0.5, false, trPm);
  batch.add(unitCyl, tireMat, 0.72, 0.38, -1.15, 0.38, 0.24, 0.38, 0, 0, Math.PI * 0.5, false, trPm);
  batch.add(unitBox, woodFenceMat, 0, 0.82, 3.2, 1.7, 0.7, 2.5, 0, 0, 0, true, trPm);
  extraColliders.push({ minX: -340.5, maxX: -335.5, minZ: -16.2, maxZ: -10.2 });

  // 5. Ruined Wooden Church on East Village Edge (-222, -29)
  const chPm = makeTransformMatrix(-222, -29, 0);
  batch.add(unitBox, woodDarkMat, 0, 1.9, 0, 5.4, 3.8, 9.5, 0, 0, 0, true, chPm);
  batch.add(unitBox, woodLogMat, 0, 4.4, -3.2, 3.2, 3.4, 3.2, 0, 0, 0, true, chPm);
  batch.add(unitCone, slateRoofMat, 0, 7.6, -3.2, 2.2, 3.2, 2.2, 0, 0, 0, true, chPm);
  batch.add(unitBox, metalMat, 0, 9.55, -3.2, 0.14, 1.1, 0.14, 0, 0, 0, false, chPm);
  batch.add(unitBox, metalMat, 0, 9.75, -3.2, 0.68, 0.12, 0.12, 0, 0, 0, false, chPm);
  batch.add(unitBox, slateRoofMat, -1.4, 4.15, 1.4, 2.9, 0.18, 6.4, 0, 0, 0.52, true, chPm);
  batch.add(unitBox, woodDarkMat, 1.1, 4.15, 0.3, 2.4, 0.16, 0.24, 0, 0, -0.45, false, chPm);
  batch.add(unitBox, woodDarkMat, 1.1, 4.15, 2.1, 2.4, 0.16, 0.24, 0, 0, -0.45, false, chPm);
  batch.add(unitBox, woodDarkMat, 1.1, 4.15, 3.8, 2.4, 0.16, 0.24, 0, 0, -0.45, false, chPm);
  extraColliders.push({ minX: -225.2, maxX: -218.8, minZ: -34.2, maxZ: -24.0 });

  // 6. Rusty Cylindrical Water Tower (-256, -61)
  for (const lx of [-1.4, 1.4]) {
    for (const lz of [-1.4, 1.4]) {
      batch.add(unitCyl, metalMat, -256 + lx, 3.8, -61 + lz, 0.16, 7.6, 0.16, 0, 0, 0, true);
    }
  }
  batch.add(unitCyl, rustRoofMat, -256, 9.2, -61, 2.2, 3.2, 2.2, 0, 0, 0, true);
  batch.add(unitCone, slateRoofMat, -256, 11.4, -61, 2.4, 1.3, 2.4, 0, 0, 0, true);
  extraColliders.push({ minX: -258.0, maxX: -254.0, minZ: -63.0, maxZ: -59.0 });

  // 7. Highway Bus Stop Shelter («ОСТАНОВКА») & Blue Direction Sign
  batch.add(unitBox, concreteMat, -252, 1.25, -11.4, 5.2, 2.5, 0.3, 0, 0, 0, true);
  batch.add(unitBox, concreteMat, -254.5, 1.25, -10.3, 0.3, 2.5, 2.4, 0, 0, 0, true);
  batch.add(unitBox, concreteMat, -249.5, 1.25, -10.3, 0.3, 2.5, 2.4, 0, 0, 0, true);
  batch.add(unitBox, rustRoofMat, -252, 2.62, -10.2, 5.6, 0.22, 2.9, -0.06, 0, 0, true);
  batch.add(unitBox, shopSignMat, -252, 2.35, -8.8, 3.2, 0.35, 0.12);
  extraColliders.push({ minX: -255.0, maxX: -249.0, minZ: -12.0, maxZ: -9.0 });

  batch.add(unitCyl, metalMat, -210.6, 1.6, 11.8, 0.08, 3.2, 0.08);
  batch.add(unitCyl, metalMat, -209.4, 1.6, 11.8, 0.08, 3.2, 0.08);
  batch.add(unitBox, roadSignBlueMat, -210.0, 2.65, 11.8, 0.14, 1.25, 3.1);

  // 7b. Village Covered Timber Water Well (Колодец с крышей) at (-292, -30.5)
  batch.add(unitBox, concreteMat, -292, 0.12, -30.5, 2.6, 0.24, 2.6);
  batch.add(unitBox, woodLogMat, -292, 0.68, -30.5, 1.55, 0.95, 1.55, 0, 0, 0, true);
  batch.add(unitBox, woodDarkMat, -292.62, 1.75, -30.5, 0.16, 1.4, 0.16);
  batch.add(unitBox, woodDarkMat, -291.38, 1.75, -30.5, 0.16, 1.4, 0.16);
  batch.add(unitCyl, woodDarkMat, -292, 2.05, -30.5, 0.12, 1.4, 0.12, 0, 0, Math.PI * 0.5);
  batch.add(unitBox, rustRoofMat, -292.45, 2.55, -30.5, 1.15, 0.12, 1.85, 0, 0, 0.56, true);
  batch.add(unitBox, rustRoofMat, -291.55, 2.55, -30.5, 1.15, 0.12, 1.85, 0, 0, -0.56, true);
  extraColliders.push({ minX: -293.0, maxX: -291.0, minZ: -31.5, maxZ: -29.5 });

  // 8. Multi-species Wind-Animated Trees framing the expanded village (passed to DestructibleTreeSystem)
  const villageTrees: TreeSpotSpec[] = [
    { x: -358, z: -68, kind: 'conifer' },
    { x: -340, z: -70, kind: 'birch' },
    { x: -328, z: -71, kind: 'conifer' },
    { x: -308, z: -70, kind: 'birch' },
    { x: -286, z: -72, kind: 'conifer' },
    { x: -264, z: -71, kind: 'birch' },
    { x: -238, z: -70, kind: 'conifer' },
    { x: -212, z: -68, kind: 'birch' },
    { x: -358, z: 18, kind: 'birch' },
    { x: -356, z: 48, kind: 'conifer' },
    { x: -330, z: 52, kind: 'birch' },
    { x: -298, z: 54, kind: 'conifer' },
    { x: -268, z: 52, kind: 'birch' },
    { x: -236, z: 54, kind: 'conifer' },
    { x: -208, z: 48, kind: 'birch' },
    { x: -210, z: -18, kind: 'conifer' },
    // Extra homestead & creek trees inside village
    { x: -335, z: -26, kind: 'birch' },
    { x: -309, z: -21, kind: 'birch' },
    { x: -275, z: -27, kind: 'poplar' },
    { x: -257, z: -29, kind: 'conifer' },
    { x: -233, z: -21, kind: 'birch' },
    { x: -328, z: 21, kind: 'poplar' },
    { x: -296, z: 22, kind: 'birch' },
    { x: -264, z: 21, kind: 'conifer' },
    { x: -232, z: 20, kind: 'birch' },
    { x: -308, z: 14.5, kind: 'scorched' }
  ];

  batch.flushInto(group, trackGeo, true);

  // 9. Village Abandoned Vehicles + Roadblock Props + Corpses (central lane z = -2.4..+2.4 kept clear!)
  const villageCars: WreckCarSpec[] = [
    { x: -332, z: 4.8, yaw: 1.54, color: 0xb7b8af, variant: 'bukhanka', accentColor: 0xd0d0c6, burning: true },
    { x: -298, z: -4.9, yaw: -1.48, color: 0x4b5c3b, variant: 'kamaz', accentColor: 0x6f5436 },
    { x: -242, z: 5.0, yaw: 1.6, color: 0x874534, variant: 'sedan', burning: true },
    { x: -222, z: -4.7, yaw: -1.52, color: 0x264b75, variant: 'bukhanka', accentColor: 0xd9dde2 },
    { x: -284, z: -29.0, yaw: 0.12, color: 0x495b3d, variant: 'suv' }
  ];

  const villageProps: PhysicalPropSpec[] = [
    { id: 'vil_barrier_0', kind: 'barrier', x: -328, z: -6.2, yaw: 0.1 },
    { id: 'vil_weak_0', kind: 'weak_barricade', x: -294, z: 0.8, yaw: 1.55 },
    { id: 'vil_barrel_0', kind: 'barrel', x: -285, z: -11.8 },
    { id: 'vil_crate_0', kind: 'crate', x: -290, z: -14.5, yaw: 0.2 },
    { id: 'vil_corpse_0', kind: 'corpse', x: -320, z: 2.8, yaw: 0.8, color: 0x3b4d3e },
    { id: 'vil_corpse_1', kind: 'corpse', x: -302, z: -10.5, yaw: -1.2, color: 0x5c4738 },
    { id: 'vil_corpse_2', kind: 'corpse', x: -262, z: -4.2, yaw: 2.1, color: 0x454a54 },
    { id: 'vil_corpse_3', kind: 'corpse', x: -238, z: -21.0, yaw: 0.4, color: 0x523b38 },
    { id: 'vil_corpse_4', kind: 'corpse', x: -280, z: 20.0, yaw: -0.6, color: 0x465238 }
  ];

  const corpseDecalSpots = villageProps
    .filter((p) => p.kind === 'corpse')
    .map((p) => ({ x: p.x, z: p.z }));

  return {
    group,
    extraColliders,
    villageCars,
    villageProps,
    villageTrees,
    corpseDecalSpots,
    houseCount,
    evacuationZone: { x: -272, z: -12.5 },
    setWetSurface: (wetness: number) => {
      dirtRoadMat.roughness = THREE.MathUtils.lerp(0.92, 0.48, wetness);
      mudMat.roughness = THREE.MathUtils.lerp(0.88, 0.3, wetness);
      slateRoofMat.roughness = THREE.MathUtils.lerp(0.72, 0.35, wetness);
      rustRoofMat.roughness = THREE.MathUtils.lerp(0.76, 0.38, wetness);
      greenRoofMat.roughness = THREE.MathUtils.lerp(0.72, 0.35, wetness);
    },
    dispose: () => {
      for (const g of geometries) g.dispose();
      for (const m of materials) m.dispose();
      for (const d of disposables) d.dispose();
    }
  };
}
