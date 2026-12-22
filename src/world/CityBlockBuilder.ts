import * as THREE from 'three';
import { DamageSystem } from '../combat/DamageSystem';
import { EffectsPool } from '../combat/EffectsPool';
import { BoxCollider } from '../core/types';
import { TreeSpotSpec } from '../physics/DestructibleTreeSystem';
import { PhysicalPropSpec } from '../physics/PhysicalPropSystem';
import { WreckCarSpec } from '../physics/VehicleWreckSystem';
import { VoxelBuildingSpec } from '../physics/VoxelBuildingSystem';
import { WorldPhysicsManager } from '../physics/WorldPhysicsManager';
import { buildMilitaryBaseAndOutpost, MilitaryBaseController } from './MilitaryBaseBuilder';
import {
  createHighResAsphaltPbr,
  createHighResBrickPbr,
  createHighResCobblePbr,
  createHighResCorrugatedMetalPbr,
  createHighResGrassPbr,
  createHighResWaterRippleTexture,
  createRoadLanePbr
} from './ProceduralTextures';
import { StaticBatchCollector } from './StaticBatchCollector';
import { buildVillageSettlement } from './VillageBuilder';

export interface CityBlockWorld {
  group: THREE.Group;
  colliders: BoxCollider[];
  worldHalfBound: number;
  worldMinX: number;
  worldPhysics: WorldPhysicsManager;
  militaryBase: MilitaryBaseController;
  burningFireSpots: { x: number; y: number; z: number; scale: number }[];
  evacuationZone: { x: number; z: number };
  villageHouseCount: number;
  setWetSurface: (wetness: number) => void;
  updateEnvironment: (dt: number, elapsedSec: number, windStrength: number) => void;
  resetWorld: () => void;
  dispose: () => void;
}

function createClockFaceTexture(): THREE.CanvasTexture | null {
  if (typeof document === 'undefined') return null;
  const canvas = document.createElement('canvas');
  canvas.width = 128;
  canvas.height = 128;
  const ctx = canvas.getContext('2d');
  if (!ctx) return null;

  ctx.fillStyle = '#25292e';
  ctx.fillRect(0, 0, 128, 128);

  ctx.beginPath();
  ctx.arc(64, 64, 58, 0, Math.PI * 2);
  ctx.fillStyle = '#b9934c';
  ctx.fill();

  ctx.beginPath();
  ctx.arc(64, 64, 51, 0, Math.PI * 2);
  ctx.fillStyle = '#f6edd5';
  ctx.fill();

  ctx.strokeStyle = '#1b1d20';
  for (let i = 0; i < 12; i++) {
    const a = (i / 12) * Math.PI * 2;
    const r1 = i % 3 === 0 ? 36 : 41;
    const r2 = 48;
    ctx.lineWidth = i % 3 === 0 ? 4 : 2;
    ctx.beginPath();
    ctx.moveTo(64 + Math.cos(a) * r1, 64 + Math.sin(a) * r1);
    ctx.lineTo(64 + Math.cos(a) * r2, 64 + Math.sin(a) * r2);
    ctx.stroke();
  }

  ctx.lineCap = 'round';
  ctx.strokeStyle = '#141618';
  ctx.lineWidth = 5;
  ctx.beginPath();
  ctx.moveTo(64, 64);
  ctx.lineTo(42, 46);
  ctx.stroke();

  ctx.lineWidth = 3.5;
  ctx.beginPath();
  ctx.moveTo(64, 64);
  ctx.lineTo(94, 42);
  ctx.stroke();

  ctx.beginPath();
  ctx.arc(64, 64, 4.5, 0, Math.PI * 2);
  ctx.fillStyle = '#141618';
  ctx.fill();

  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

function createSignBannerTexture(text: string, bg: string, fg: string): THREE.CanvasTexture | null {
  if (typeof document === 'undefined') return null;
  const canvas = document.createElement('canvas');
  canvas.width = 256;
  canvas.height = 64;
  const ctx = canvas.getContext('2d');
  if (!ctx) return null;

  ctx.fillStyle = bg;
  ctx.fillRect(0, 0, 256, 64);
  ctx.strokeStyle = 'rgba(255,255,255,0.28)';
  ctx.lineWidth = 4;
  ctx.strokeRect(4, 4, 248, 56);

  ctx.fillStyle = fg;
  ctx.font = 'bold 34px Arial, sans-serif';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText(text, 128, 34);

  const tex = new THREE.CanvasTexture(canvas);
  tex.magFilter = THREE.LinearFilter;
  tex.minFilter = THREE.LinearMipmapLinearFilter;
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

/**
 * Builds the expanded Restand-inspired Miass City + Ural Automobile Plant + River & Railway Corridor:
 * - Prospekt Avtozavodtsev (E-W main avenue & long highway from -544 to +144)
 * - DK Avtomobilestroiteley, Twin Clock Towers, Central Square Fountain & Skver 250-letiya Miassa
 * - Expanded 4-5 story Soviet residential courtyards across West/East/South sectors
 * - Concrete River Canal with 2 Bridges, parallel Railway Corridor with freight cars, and the «УРАЛ» Factory Complex
 */
export function buildCityBlockWorld(
  damageSystem?: DamageSystem,
  effectsPool?: EffectsPool
): CityBlockWorld {
  const group = new THREE.Group();
  const colliders: BoxCollider[] = [];
  const geometries: THREE.BufferGeometry[] = [];
  const materials: THREE.Material[] = [];
  const textures: THREE.Texture[] = [];

  const trackGeo = <T extends THREE.BufferGeometry>(g: T): T => {
    geometries.push(g);
    return g;
  };
  const trackMat = <T extends THREE.Material>(m: T): T => {
    materials.push(m);
    return m;
  };

  function makeCrispPatternTexture(
    size: number,
    repeatX: number,
    repeatY: number,
    draw: (ctx: CanvasRenderingContext2D) => void
  ): THREE.CanvasTexture | null {
    if (typeof document === 'undefined') return null;
    const canvas = document.createElement('canvas');
    canvas.width = size;
    canvas.height = size;
    const ctx = canvas.getContext('2d');
    if (!ctx) return null;
    draw(ctx);
    const tex = new THREE.CanvasTexture(canvas);
    tex.wrapS = THREE.RepeatWrapping;
    tex.wrapT = THREE.RepeatWrapping;
    tex.repeat.set(repeatX, repeatY);
    tex.magFilter = THREE.LinearFilter;
    tex.minFilter = THREE.LinearMipmapLinearFilter;
    tex.anisotropy = 4;
    tex.colorSpace = THREE.SRGBColorSpace;
    textures.push(tex);
    return tex;
  }

  const extraDisposers: Array<() => void> = [];
  const asphaltPbr = createHighResAsphaltPbr(38, 22);
  const roadMainPbr = createRoadLanePbr(44, 1);
  const roadAvePbr = createRoadLanePbr(19, 1);
  const roadRingPbr = createRoadLanePbr(12, 1);
  const sidewalkPbr = createHighResCobblePbr(14, 14);
  const plazaPbr = createHighResCobblePbr(12, 8);
  const grassPbr = createHighResGrassPbr(14, 14);
  const dkWallPbr = createHighResBrickPbr('#d9ccb4', '#b6a68c', 6, 3);
  const towerWallPbr = createHighResBrickPbr('#cbb38a', '#9e8862', 4, 5);
  const factoryWallPbr = createHighResCorrugatedMetalPbr('#bcbab2', 6, 2);
  const factoryRoofPbr = createHighResCorrugatedMetalPbr('#646b72', 6, 3);
  const factoryBrickPbr = createHighResBrickPbr('#99533e', '#6f4234', 4, 4);
  const waterRippleTex = createHighResWaterRippleTexture(18, 3);
  if (waterRippleTex) textures.push(waterRippleTex);
  extraDisposers.push(
    asphaltPbr.dispose,
    roadMainPbr.dispose,
    roadAvePbr.dispose,
    roadRingPbr.dispose,
    sidewalkPbr.dispose,
    plazaPbr.dispose,
    grassPbr.dispose,
    dkWallPbr.dispose,
    towerWallPbr.dispose,
    factoryWallPbr.dispose,
    factoryRoofPbr.dispose,
    factoryBrickPbr.dispose
  );

  const ballastTex = makeCrispPatternTexture(256, 28, 2, (ctx) => {
    ctx.fillStyle = '#5a5047';
    ctx.fillRect(0, 0, 256, 256);
    const gravel = ['#484038', '#6b6056', '#796f64', '#3d362f'];
    for (let i = 0; i < 2400; i++) {
      ctx.fillStyle = gravel[i % gravel.length];
      ctx.fillRect((i * 29) % 256, (i * 59) % 256, 3, 2);
    }
  });

  const asphaltBaseMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: asphaltPbr.map ? 0xffffff : 0x383d39,
      map: asphaltPbr.map ?? null,
      bumpMap: asphaltPbr.bumpMap ?? null,
      bumpScale: 0.06,
      roughnessMap: asphaltPbr.roughnessMap ?? null,
      roughness: 0.9,
      metalness: 0.05
    })
  );
  const roadMainMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: roadMainPbr.map ? 0xffffff : 0x363b38,
      map: roadMainPbr.map ?? null,
      bumpMap: roadMainPbr.bumpMap ?? null,
      bumpScale: 0.06,
      roughnessMap: roadMainPbr.roughnessMap ?? null,
      roughness: 0.85,
      metalness: 0.06
    })
  );
  const roadAveMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: roadAvePbr.map ? 0xffffff : 0x363b38,
      map: roadAvePbr.map ?? null,
      bumpMap: roadAvePbr.bumpMap ?? null,
      bumpScale: 0.06,
      roughnessMap: roadAvePbr.roughnessMap ?? null,
      roughness: 0.85,
      metalness: 0.06
    })
  );
  const roadRingMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: roadRingPbr.map ? 0xffffff : 0x363b38,
      map: roadRingPbr.map ?? null,
      bumpMap: roadRingPbr.bumpMap ?? null,
      bumpScale: 0.06,
      roughnessMap: roadRingPbr.roughnessMap ?? null,
      roughness: 0.85,
      metalness: 0.06
    })
  );
  const roadJunctionMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0x353a37,
      roughness: 0.84,
      metalness: 0.06
    })
  );
  const sidewalkMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: sidewalkPbr.map ? 0xffffff : 0x525851,
      map: sidewalkPbr.map ?? null,
      bumpMap: sidewalkPbr.bumpMap ?? null,
      bumpScale: 0.06,
      roughness: 0.86,
      metalness: 0.05
    })
  );
  const plazaTileMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: plazaPbr.map ? 0xffffff : 0x60655d,
      map: plazaPbr.map ?? null,
      bumpMap: plazaPbr.bumpMap ?? null,
      bumpScale: 0.07,
      roughness: 0.84,
      metalness: 0.08
    })
  );
  const plazaAccentMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x454a44, roughness: 0.82 })
  );
  const parkGrassMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: grassPbr.map ? 0xe8ecd9 : 0x445030,
      map: grassPbr.map ?? null,
      bumpMap: grassPbr.bumpMap ?? null,
      bumpScale: 0.09,
      roughness: 0.92,
      metalness: 0.02
    })
  );
  const lineWhiteMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0xc2c8be, roughness: 0.8 })
  );
  const windowGlassMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x17242e, roughness: 0.16, metalness: 0.68 })
  );
  const litWindowMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0xffdf99,
      emissive: 0xe3962e,
      emissiveIntensity: 1.05,
      roughness: 0.28
    })
  );
  const fireWindowMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0xff9436,
      emissive: 0xff4500,
      emissiveIntensity: 1.45,
      roughness: 0.24
    })
  );
  const balconyConcreteMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0xb6b9b4, roughness: 0.86, metalness: 0.04 })
  );

  const dkWallMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: dkWallPbr.map ? 0xffffff : 0xd9ccb4,
      map: dkWallPbr.map ?? null,
      bumpMap: dkWallPbr.bumpMap ?? null,
      bumpScale: 0.05,
      roughness: 0.8
    })
  );
  const dkPlinthMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x76695e, roughness: 0.85 })
  );
  const dkColumnMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0xe8dec9, roughness: 0.76 })
  );
  const dkRoofMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x3b444b, roughness: 0.72, metalness: 0.2 })
  );

  const towerWallMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: towerWallPbr.map ? 0xffffff : 0xcbb38a,
      map: towerWallPbr.map ?? null,
      bumpMap: towerWallPbr.bumpMap ?? null,
      bumpScale: 0.06,
      roughness: 0.82
    })
  );
  const towerTrimMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0xe2d5ba, roughness: 0.76 })
  );
  const towerSpireMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x545d66, roughness: 0.45, metalness: 0.5 })
  );

  const clockTex = createClockFaceTexture();
  if (clockTex) textures.push(clockTex);
  const clockDialMat = trackMat(
    new THREE.MeshBasicMaterial({
      color: clockTex ? 0xffffff : 0xf4e8c6,
      map: clockTex ?? null
    })
  );

  // River, Fountain, Railway & «УРАЛ» Factory Materials
  const riverWaterMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: waterRippleTex ? 0xd9f2f7 : 0x2c5460,
      map: waterRippleTex ?? null,
      roughness: 0.14,
      metalness: 0.56
    })
  );
  const fountainWaterMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0x4ba3c4,
      roughness: 0.1,
      metalness: 0.5
    })
  );
  const ballastMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: ballastTex ? 0xffffff : 0x5a5047,
      map: ballastTex ?? null,
      roughness: 0.94
    })
  );
  const steelMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x676f78, roughness: 0.42, metalness: 0.62 })
  );
  const woodTieMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x4a3829, roughness: 0.92 })
  );
  const boxcarRustMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x854434, roughness: 0.8, metalness: 0.18 })
  );
  const boxcarOliveMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x4b5c3a, roughness: 0.78, metalness: 0.16 })
  );
  const boxcarGrayMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x8a8f94, roughness: 0.74, metalness: 0.22 })
  );
  const factoryWallMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: factoryWallPbr.map ? 0xffffff : 0xbcbab2,
      map: factoryWallPbr.map ?? null,
      bumpMap: factoryWallPbr.bumpMap ?? null,
      bumpScale: 0.05,
      roughness: 0.8,
      metalness: 0.16
    })
  );
  const factoryRoofMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: factoryRoofPbr.map ? 0xffffff : 0x646b72,
      map: factoryRoofPbr.map ?? null,
      bumpMap: factoryRoofPbr.bumpMap ?? null,
      bumpScale: 0.06,
      roughness: 0.68,
      metalness: 0.28
    })
  );
  const factorySkylightMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x7da4b8, roughness: 0.22, metalness: 0.48 })
  );
  const factoryBrickMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: factoryBrickPbr.map ? 0xffffff : 0x99533e,
      map: factoryBrickPbr.map ?? null,
      bumpMap: factoryBrickPbr.bumpMap ?? null,
      bumpScale: 0.06,
      roughness: 0.84
    })
  );
  const craneYellowMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0xd9a226, roughness: 0.55, metalness: 0.3 })
  );
  const orangeTruckMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0xdd6b20, roughness: 0.6, metalness: 0.22 })
  );
  const redAccentMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0xb72c26, roughness: 0.72 })
  );
  const whiteTrimMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0xe6e8e4, roughness: 0.76 })
  );
  const tireDarkMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x1a1c1e, roughness: 0.9 })
  );
  const busStopGlassMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0x86aec2,
      transparent: true,
      opacity: 0.45,
      roughness: 0.14,
      metalness: 0.45
    })
  );
  const signalRedMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0xff3b30, emissive: 0xd50000, emissiveIntensity: 1.4 })
  );
  const signalAmberMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0xffb300, emissive: 0xff8f00, emissiveIntensity: 1.3 })
  );

  const uralSignTex = createSignBannerTexture('УРАЛ  АВТОЗАВОД', '#1c3e68', '#ffffff');
  const miassSignTex = createSignBannerTexture('МИАСС', '#a82924', '#ffffff');
  if (uralSignTex) textures.push(uralSignTex);
  if (miassSignTex) textures.push(miassSignTex);

  const uralSignMat = trackMat(
    new THREE.MeshBasicMaterial({ map: uralSignTex ?? null, color: uralSignTex ? 0xffffff : 0x1c3e68 })
  );
  const miassSignMat = trackMat(
    new THREE.MeshBasicMaterial({ map: miassSignTex ?? null, color: miassSignTex ? 0xffffff : 0xa82924 })
  );

  const tmpObj = new THREE.Object3D();

  // 1. Large Base Asphalt Ground (covers Base x=-548 .. Village .. Expanded Miass City +148)
  const worldHalfBound = 148;
  const worldMinX = -548;
  const groundGeo = trackGeo(new THREE.PlaneGeometry(760, 320));
  groundGeo.rotateX(-Math.PI * 0.5);
  const ground = new THREE.Mesh(groundGeo, asphaltBaseMat);
  ground.position.set(-200, 0, 0);
  ground.receiveShadow = true;
  group.add(ground);

  // 1b. Continuous Seamless Miass Roads & Highway (no repeating square tile seams)
  const addRoadStrip = (
    cx: number,
    cz: number,
    len: number,
    width: number,
    rotY: number,
    mat: THREE.Material
  ): void => {
    const geo = trackGeo(new THREE.PlaneGeometry(len, width));
    geo.rotateX(-Math.PI * 0.5);
    const m = new THREE.Mesh(geo, mat);
    m.position.set(cx, 0.015, cz);
    m.rotation.y = rotY;
    m.receiveShadow = true;
    group.add(m);
  };

  // Main E-W Prospekt Avtozavodtsev + Extended Highway (-548 .. +144)
  addRoadStrip(-202, 1, 692, 17, 0, roadMainMat);

  // City E-W avenues: North River Drive (z = -62), ul. Likhacheva (z = 51), South Ring Road (z = 104)
  for (const zRoad of [-62, 51, 104]) {
    addRoadStrip(2, zRoad, 292, 13.5, 0, roadAveMat);
  }

  // City N-S avenues: ul. Romanenko (x = -61) & ul. 8 Marta (x = +61) extending over bridges to Factory
  for (const xRoad of [-61, 61]) {
    addRoadStrip(xRoad, -4, 256, 13.5, Math.PI * 0.5, roadAveMat);
  }

  // West & East Outer Boulevards (x = -114, +114)
  for (const xRing of [-114, 114]) {
    addRoadStrip(xRing, 24, 180, 12.5, Math.PI * 0.5, roadRingMat);
  }

  // Seamless dark asphalt intersection junction pads so centerlines don't cross intersections
  const junctionCoords: [number, number, number, number][] = [
    [-61, 1, 15.5, 18.5],
    [61, 1, 15.5, 18.5],
    [-114, 1, 14.5, 18.5],
    [114, 1, 14.5, 18.5],
    [-61, -62, 15.5, 15.0],
    [61, -62, 15.5, 15.0],
    [-61, 51, 15.5, 15.0],
    [61, 51, 15.5, 15.0],
    [-114, 51, 14.5, 15.0],
    [114, 51, 14.5, 15.0],
    [-61, 104, 15.5, 15.0],
    [61, 104, 15.5, 15.0],
    [-114, 104, 14.5, 15.0],
    [114, 104, 14.5, 15.0]
  ];
  const junctionGeo = trackGeo(new THREE.PlaneGeometry(1, 1));
  junctionGeo.rotateX(-Math.PI * 0.5);
  const junctionInst = new THREE.InstancedMesh(junctionGeo, roadJunctionMat, junctionCoords.length);
  junctionInst.receiveShadow = true;
  junctionCoords.forEach(([jx, jz, jw, jd], idx) => {
    tmpObj.position.set(jx, 0.02, jz);
    tmpObj.rotation.set(0, 0, 0);
    tmpObj.scale.set(jw, 1, jd);
    tmpObj.updateMatrix();
    junctionInst.setMatrixAt(idx, tmpObj.matrix);
  });
  junctionInst.instanceMatrix.needsUpdate = true;
  group.add(junctionInst);

  // 2. City Block Sidewalk Pads (expanded grid)
  const sidewalkPads = [
    { cx: 0, cz: -33, w: 108, d: 46 },
    { cx: -88, cz: -33, w: 38, d: 46 },
    { cx: 88, cz: -33, w: 38, d: 46 },
    { cx: -134, cz: -33, w: 28, d: 46 },
    { cx: 134, cz: -33, w: 28, d: 46 },
    { cx: 0, cz: 27, w: 108, d: 34 },
    { cx: -88, cz: 27, w: 38, d: 34 },
    { cx: 88, cz: 27, w: 38, d: 34 },
    { cx: -134, cz: 27, w: 28, d: 34 },
    { cx: 134, cz: 27, w: 28, d: 34 },
    { cx: 0, cz: 78, w: 108, d: 38 },
    { cx: -88, cz: 78, w: 38, d: 38 },
    { cx: 88, cz: 78, w: 38, d: 38 },
    { cx: -134, cz: 78, w: 28, d: 38 },
    { cx: 134, cz: 78, w: 28, d: 38 },
    { cx: 0, cz: 128, w: 256, d: 34 }
  ];

  const unitBoxGeo = trackGeo(new THREE.BoxGeometry(1, 1, 1));
  const unitCylGeo = trackGeo(new THREE.CylinderGeometry(1, 1, 1, 16));
  const sidewalkInst = new THREE.InstancedMesh(unitBoxGeo, sidewalkMat, sidewalkPads.length);
  sidewalkInst.receiveShadow = true;
  sidewalkPads.forEach((p, idx) => {
    tmpObj.position.set(p.cx, 0.11, p.cz);
    tmpObj.rotation.set(0, 0, 0);
    tmpObj.scale.set(p.w, 0.22, p.d);
    tmpObj.updateMatrix();
    sidewalkInst.setMatrixAt(idx, tmpObj.matrix);
  });
  sidewalkInst.instanceMatrix.needsUpdate = true;
  group.add(sidewalkInst);

  // Central Square Paved Esplanade + Accent Bands + Circular Fountain
  const plazaBase = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(56, 0.24, 30)), plazaTileMat);
  plazaBase.position.set(0, 0.125, -24);
  plazaBase.receiveShadow = true;
  group.add(plazaBase);

  const plazaBandInst = new THREE.InstancedMesh(unitBoxGeo, plazaAccentMat, 3);
  [-12.5, -21, -30.5].forEach((bz, idx) => {
    tmpObj.position.set(0, 0.13, bz);
    tmpObj.rotation.set(0, 0, 0);
    tmpObj.scale.set(52, 0.26, 2.0);
    tmpObj.updateMatrix();
    plazaBandInst.setMatrixAt(idx, tmpObj.matrix);
  });
  plazaBandInst.instanceMatrix.needsUpdate = true;
  plazaBandInst.receiveShadow = true;
  group.add(plazaBandInst);

  // Circular Fountain at (0, -17.0) matching Miass DK Square photo!
  const fountainOuter = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(3.25, 3.45, 0.52, 24)), dkPlinthMat);
  fountainOuter.position.set(0, 0.44, -17.0);
  fountainOuter.castShadow = true;
  fountainOuter.receiveShadow = true;
  const fountainPool = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(2.75, 2.75, 0.2, 24)), fountainWaterMat);
  fountainPool.position.set(0, 0.62, -17.0);
  const fountainCenter = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.65, 0.95, 1.35, 12)), dkColumnMat);
  fountainCenter.position.set(0, 1.15, -17.0);
  fountainCenter.castShadow = true;
  const fountainBowl = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(1.25, 0.55, 0.35, 16)), dkColumnMat);
  fountainBowl.position.set(0, 1.75, -17.0);
  const fountainSpout = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.16, 0.26, 0.95, 10)), fountainWaterMat);
  fountainSpout.position.set(0, 2.25, -17.0);
  group.add(fountainOuter, fountainPool, fountainCenter, fountainBowl, fountainSpout);

  colliders.push({ minX: -3.5, maxX: 3.5, minZ: -20.5, maxZ: -13.5 });

  // Green Park Lawns across courtyards and plaza
  const lawnSpecs = [
    { x: -16, z: 24, w: 30, d: 22 },
    { x: 22, z: 24, w: 34, d: 22 },
    { x: -38, z: -14, w: 22, d: 7 },
    { x: 38, z: -14, w: 22, d: 7 },
    { x: -88, z: 74, w: 26, d: 18 },
    { x: 88, z: 74, w: 26, d: 18 }
  ];
  const lawnInst = new THREE.InstancedMesh(unitBoxGeo, parkGrassMat, lawnSpecs.length);
  lawnInst.receiveShadow = true;
  lawnSpecs.forEach((l, idx) => {
    tmpObj.position.set(l.x, 0.14, l.z);
    tmpObj.rotation.set(0, 0, 0);
    tmpObj.scale.set(l.w, 0.24, l.d);
    tmpObj.updateMatrix();
    lawnInst.setMatrixAt(idx, tmpObj.matrix);
  });
  lawnInst.instanceMatrix.needsUpdate = true;
  group.add(lawnInst);

  // 3. Pedestrian Crosswalks (Zebra stripes at intersections)
  const zebraGeo = trackGeo(new THREE.BoxGeometry(1.15, 0.03, 3.6));
  const zebraMatrices: THREE.Matrix4[] = [];
  for (let i = -3; i <= 3; i++) {
    const off = i * 2.1;
    for (const cx of [-53, -12, 12, 53, -106, 106]) {
      tmpObj.position.set(cx, 0.025, 1 + off * 1.15);
      tmpObj.rotation.set(0, Math.PI * 0.5, 0);
      tmpObj.scale.set(1, 1, 1);
      tmpObj.updateMatrix();
      zebraMatrices.push(tmpObj.matrix.clone());
    }
    for (const ax of [-61, 61]) {
      for (const cz of [-10, 12, 42, 60, 95]) {
        tmpObj.position.set(ax + off * 0.9, 0.025, cz);
        tmpObj.rotation.set(0, 0, 0);
        tmpObj.scale.set(1, 1, 1);
        tmpObj.updateMatrix();
        zebraMatrices.push(tmpObj.matrix.clone());
      }
    }
  }
  const zebraInst = new THREE.InstancedMesh(zebraGeo, lineWhiteMat, zebraMatrices.length);
  zebraMatrices.forEach((m, idx) => zebraInst.setMatrixAt(idx, m));
  zebraInst.instanceMatrix.needsUpdate = true;
  group.add(zebraInst);

  const winPaneGeo = trackGeo(new THREE.BoxGeometry(1.25, 1.55, 0.14));
  const windowMatrices: THREE.Matrix4[] = [];

  // =========================================================================
  // 4. ICONIC MIASS LANDMARK 1: ДК АВТОМОБИЛЕСТРОИТЕЛЕЙ (пр. Автозаводцев, 21)
  // =========================================================================
  const dkWallInst = new THREE.InstancedMesh(unitBoxGeo, dkWallMat, 5);
  dkWallInst.castShadow = true;
  dkWallInst.receiveShadow = true;
  const dkWallBoxes: [number, number, number, number, number, number][] = [
    [0, 7.47, -50, 33, 11.5, 19.5],
    [0, 9.97, -56.2, 18, 16.5, 9.5],
    [0, 14.77, -37.9, 21.4, 1.1, 5.2],
    [0, 15.87, -37.9, 14.5, 1.1, 4.8],
    [0, 13.62, -50, 34.2, 0.9, 20.6]
  ];
  dkWallBoxes.forEach(([x, y, z, w, h, d], idx) => {
    tmpObj.position.set(x, y, z);
    tmpObj.rotation.set(0, 0, 0);
    tmpObj.scale.set(w, h, d);
    tmpObj.updateMatrix();
    dkWallInst.setMatrixAt(idx, tmpObj.matrix);
  });
  dkWallInst.instanceMatrix.needsUpdate = true;
  group.add(dkWallInst);

  const dkPlinthInst = new THREE.InstancedMesh(unitBoxGeo, dkPlinthMat, 14);
  dkPlinthInst.receiveShadow = true;
  const dkPlinthBoxes: [number, number, number, number, number, number][] = [
    [0, 0.97, -50, 36, 1.5, 22],
    [0, 0.97, -37.8, 22.5, 1.5, 6.5]
  ];
  for (let s = 0; s < 4; s++) {
    dkPlinthBoxes.push([0, 1.52 - s * 0.35, -34.4 + s * 0.85, 17.5 + s * 1.1, 0.36, 1.1]);
  }
  for (let c = 0; c < 8; c++) {
    dkPlinthBoxes.push([-9.45 + c * 2.7, 1.92, -36.2, 1.3, 0.55, 1.3]);
  }
  dkPlinthBoxes.forEach(([x, y, z, w, h, d], idx) => {
    tmpObj.position.set(x, y, z);
    tmpObj.rotation.set(0, 0, 0);
    tmpObj.scale.set(w, h, d);
    tmpObj.updateMatrix();
    dkPlinthInst.setMatrixAt(idx, tmpObj.matrix);
  });
  dkPlinthInst.instanceMatrix.needsUpdate = true;
  group.add(dkPlinthInst);

  const colShaftGeo = trackGeo(new THREE.CylinderGeometry(0.46, 0.54, 10.6, 10));
  const dkColsInst = new THREE.InstancedMesh(colShaftGeo, dkColumnMat, 8);
  dkColsInst.castShadow = true;
  const dkCapsInst = new THREE.InstancedMesh(unitBoxGeo, dkColumnMat, 9);
  for (let c = 0; c < 8; c++) {
    const cx = -9.45 + c * 2.7;
    tmpObj.position.set(cx, 7.02, -36.2);
    tmpObj.rotation.set(0, 0, 0);
    tmpObj.scale.set(1, 1, 1);
    tmpObj.updateMatrix();
    dkColsInst.setMatrixAt(c, tmpObj.matrix);

    tmpObj.position.set(cx, 12.42, -36.2);
    tmpObj.scale.set(1.3, 0.55, 1.3);
    tmpObj.updateMatrix();
    dkCapsInst.setMatrixAt(c, tmpObj.matrix);
  }
  tmpObj.position.set(0, 13.42, -37.9);
  tmpObj.scale.set(22.4, 1.6, 6.6);
  tmpObj.updateMatrix();
  dkCapsInst.setMatrixAt(8, tmpObj.matrix);
  dkColsInst.instanceMatrix.needsUpdate = true;
  dkCapsInst.instanceMatrix.needsUpdate = true;
  group.add(dkColsInst, dkCapsInst);

  const dkRoofInst = new THREE.InstancedMesh(unitBoxGeo, dkRoofMat, 2);
  tmpObj.position.set(0, 18.42, -56.2);
  tmpObj.scale.set(18.8, 0.8, 10.3);
  tmpObj.updateMatrix();
  dkRoofInst.setMatrixAt(0, tmpObj.matrix);
  tmpObj.position.set(0, 16.87, -37.9);
  tmpObj.scale.set(7.2, 1.0, 4.4);
  tmpObj.updateMatrix();
  dkRoofInst.setMatrixAt(1, tmpObj.matrix);
  dkRoofInst.instanceMatrix.needsUpdate = true;
  group.add(dkRoofInst);

  for (const wx of [-13.5, -10.5, 10.5, 13.5]) {
    tmpObj.position.set(wx, 7.82, -40.2);
    tmpObj.rotation.set(0, 0, 0);
    tmpObj.scale.set(1.25, 2.9, 1.2);
    tmpObj.updateMatrix();
    windowMatrices.push(tmpObj.matrix.clone());
  }
  for (const dx of [-3.5, 0, 3.5]) {
    tmpObj.position.set(dx, 3.82, -40.2);
    tmpObj.rotation.set(0, 0, 0);
    tmpObj.scale.set(1.65, 2.5, 1.2);
    tmpObj.updateMatrix();
    windowMatrices.push(tmpObj.matrix.clone());
  }

  colliders.push({
    minX: -18.2,
    maxX: 18.2,
    minZ: -61.5,
    maxZ: -34.2
  });

  // =========================================================================
  // 5. ICONIC MIASS LANDMARK 2: ДВЕ БАШНИ С ЧАСАМИ (пр. Автозаводцев, 19 и 23)
  // =========================================================================
  const twinX = [-36, 36];
  const twinZ = -28;

  const towerTopGroups: THREE.Group[] = [];
  const lanternGeo = trackGeo(new THREE.CylinderGeometry(2.1, 2.5, 2.8, 8));
  const domeGeo = trackGeo(new THREE.ConeGeometry(2.4, 3.2, 8));
  const spireGeo = trackGeo(new THREE.CylinderGeometry(0.12, 0.34, 6.2, 6));
  const clockFaceGeo = trackGeo(new THREE.CylinderGeometry(1.55, 1.55, 0.28, 16));
  const towerTierGeo = trackGeo(new THREE.BoxGeometry(7.6, 7.2, 7.6));
  const towerBeltGeo = trackGeo(new THREE.BoxGeometry(8.2, 0.65, 8.2));
  const clockChamberGeo = trackGeo(new THREE.BoxGeometry(6.4, 5.2, 6.4));

  twinX.forEach((cx, ti) => {
    const topGroup = new THREE.Group();
    topGroup.position.set(cx, 15.6, twinZ);

    const tier1 = new THREE.Mesh(towerTierGeo, towerWallMat);
    tier1.position.set(0, 3.6, 0);
    tier1.castShadow = true;

    const belt = new THREE.Mesh(towerBeltGeo, towerTrimMat);
    belt.position.set(0, 7.4, 0);

    const chamber = new THREE.Mesh(clockChamberGeo, towerTrimMat);
    chamber.position.set(0, 10.2, 0);

    const lantern = new THREE.Mesh(lanternGeo, towerWallMat);
    lantern.position.set(0, 14.2, 0);

    const dome = new THREE.Mesh(domeGeo, dkRoofMat);
    dome.position.set(0, 17.1, 0);

    const spire = new THREE.Mesh(spireGeo, towerSpireMat);
    spire.position.set(0, 21.5, 0);

    topGroup.add(tier1, belt, chamber, lantern, dome, spire);

    const dialOffsets = [
      { x: 0, z: 3.25, rx: Math.PI * 0.5, rz: 0 },
      { x: 0, z: -3.25, rx: Math.PI * 0.5, rz: 0 },
      { x: 3.25, z: 0, rx: Math.PI * 0.5, rz: Math.PI * 0.5 },
      { x: -3.25, z: 0, rx: Math.PI * 0.5, rz: Math.PI * 0.5 }
    ];
    for (const d of dialOffsets) {
      const dial = new THREE.Mesh(clockFaceGeo, clockDialMat);
      dial.position.set(d.x, 10.2, d.z);
      dial.rotation.set(d.rx, 0, d.rz);
      topGroup.add(dial);
    }

    towerTopGroups[ti] = topGroup;
    group.add(topGroup);
  });

  // =========================================================================
  // 5b. RIVER CANAL + 2 BRIDGES + RAILWAY CORRIDOR + «УРАЛ» FACTORY COMPLEX
  // Matching Reference Image 3 (1797427108806_42ef4f59.jpg)
  // =========================================================================
  const industrialBatch = new StaticBatchCollector();

  // River Canal at z = -73 (spans x = -148 .. +148)
  industrialBatch.add(unitBoxGeo, riverWaterMat, 0, 0.04, -73, 296, 0.08, 10.6);
  // Concrete seawall embankments (open at bridges x = -61 and x = +61)
  for (const [segX, segW] of [
    [-108, 78],
    [0, 106],
    [108, 78]
  ] as [number, number][]) {
    industrialBatch.add(unitBoxGeo, sidewalkMat, segX, 0.35, -67.6, segW, 0.7, 1.0);
    industrialBatch.add(unitBoxGeo, sidewalkMat, segX, 0.35, -78.4, segW, 0.7, 1.0);
    colliders.push({
      minX: segX - segW * 0.5,
      maxX: segX + segW * 0.5,
      minZ: -78.8,
      maxZ: -67.2
    });
  }

  // Two Road Bridges across River Canal (ul. Romanenko x=-61 & ul. 8 Marta x=+61)
  for (const bx of [-61, 61]) {
    industrialBatch.add(unitBoxGeo, dkPlinthMat, bx, 0.24, -73, 15.2, 0.52, 12.2, 0, 0, 0, true);
    industrialBatch.add(unitBoxGeo, steelMat, bx - 7.3, 0.85, -73, 0.45, 0.9, 12.2);
    industrialBatch.add(unitBoxGeo, steelMat, bx + 7.3, 0.85, -73, 0.45, 0.9, 12.2);
    colliders.push({ minX: bx - 7.6, maxX: bx - 7.0, minZ: -79.1, maxZ: -66.9 });
    colliders.push({ minX: bx + 7.0, maxX: bx + 7.6, minZ: -79.1, maxZ: -66.9 });
  }

  // Parallel Railway Corridor at z = -86 (ballast, ties, steel rails)
  industrialBatch.add(unitBoxGeo, ballastMat, 0, 0.05, -86, 296, 0.1, 6.2);
  industrialBatch.add(unitBoxGeo, steelMat, 0, 0.16, -87.1, 296, 0.1, 0.14);
  industrialBatch.add(unitBoxGeo, steelMat, 0, 0.16, -84.9, 296, 0.1, 0.14);
  for (let tx = -144; tx <= 144; tx += 3.2) {
    if (Math.abs(tx + 61) < 8 || Math.abs(tx - 61) < 8) continue;
    industrialBatch.add(unitBoxGeo, woodTieMat, tx, 0.11, -86, 0.35, 0.08, 3.2);
  }

  // Parked Freight Train Cars on tracks (west of Romanenko & between bridges, clear of crossings)
  const addTrainBoxcar = (x: number, z: number, bodyMat: THREE.Material): void => {
    industrialBatch.add(unitBoxGeo, steelMat, x, 0.55, z, 11.4, 0.4, 2.7);
    industrialBatch.add(unitBoxGeo, bodyMat, x, 2.15, z, 11.0, 2.8, 2.65, 0, 0, 0, true);
    industrialBatch.add(unitBoxGeo, factoryRoofMat, x, 3.65, z, 11.2, 0.25, 2.8);
    colliders.push({ minX: x - 5.6, maxX: x + 5.6, minZ: z - 1.5, maxZ: z + 1.5 });
  };
  addTrainBoxcar(-124, -86, boxcarRustMat);
  addTrainBoxcar(-111, -86, boxcarOliveMat);
  addTrainBoxcar(-98, -86, boxcarRustMat);
  addTrainBoxcar(-36, -86, boxcarRustMat);
  addTrainBoxcar(-23, -86, boxcarOliveMat);
  addTrainBoxcar(-10, -86, boxcarGrayMat);
  addTrainBoxcar(3, -86, boxcarRustMat);
  addTrainBoxcar(16, -86, boxcarGrayMat);
  addTrainBoxcar(88, -86, boxcarOliveMat);
  addTrainBoxcar(101, -86, boxcarRustMat);
  addTrainBoxcar(114, -86, boxcarGrayMat);

  // «УРАЛ» Factory Complex Perimeter Wall & Arch Gate at z = -93
  for (const [fx, fw] of [
    [-108, 76],
    [0, 102],
    [108, 76]
  ] as [number, number][]) {
    industrialBatch.add(unitBoxGeo, factoryWallMat, fx, 1.35, -93, fw, 2.7, 0.75, 0, 0, 0, true);
    colliders.push({ minX: fx - fw * 0.5, maxX: fx + fw * 0.5, minZ: -93.5, maxZ: -92.5 });
  }
  // Main «УРАЛ» Arch Entrance over ul. Romanenko (x = -61, z = -93)
  industrialBatch.add(unitBoxGeo, dkPlinthMat, -69.5, 2.8, -93, 2.4, 5.6, 2.4, 0, 0, 0, true);
  industrialBatch.add(unitBoxGeo, dkPlinthMat, -52.5, 2.8, -93, 2.4, 5.6, 2.4, 0, 0, 0, true);
  industrialBatch.add(unitBoxGeo, factoryWallMat, -61, 6.2, -93, 19.8, 1.9, 2.8, 0, 0, 0, true);
  industrialBatch.add(unitBoxGeo, uralSignMat, -61, 6.2, -91.55, 14.5, 1.5, 0.14);

  // 5-Story «МИАСС» Factory Administration Building (x = -24, z = -112)
  industrialBatch.add(unitBoxGeo, factoryWallMat, -24, 6.5, -112, 26, 13.0, 11.0, 0, 0, 0, true);
  industrialBatch.add(unitBoxGeo, factoryRoofMat, -24, 13.3, -112, 26.8, 0.6, 11.8);
  industrialBatch.add(unitBoxGeo, miassSignMat, -24, 14.6, -106.8, 12.0, 1.8, 0.35);
  for (let row = 0; row < 4; row++) {
    for (let col = -10; col <= 10; col += 3.3) {
      tmpObj.position.set(-24 + col, 2.8 + row * 2.5, -106.4);
      tmpObj.rotation.set(0, 0, 0);
      tmpObj.scale.set(1.6, 1.0, 0.9);
      tmpObj.updateMatrix();
      windowMatrices.push(tmpObj.matrix.clone());
    }
  }
  colliders.push({ minX: -37.2, maxX: -10.8, minZ: -117.8, maxZ: -106.2 });

  // Sawtooth-Skylight Assembly Halls (Central & East Factory Yard)
  const addAssemblyHall = (cx: number, cz: number, w: number, h: number, d: number): void => {
    industrialBatch.add(unitBoxGeo, factoryWallMat, cx, h * 0.5, cz, w, h, d, 0, 0, 0, true);
    industrialBatch.add(unitBoxGeo, factoryRoofMat, cx, h + 0.35, cz, w + 0.8, 0.7, d + 0.8);
    // Sawtooth monitor skylights along roof
    for (let sx = -w * 0.36; sx <= w * 0.36; sx += w * 0.24) {
      industrialBatch.add(unitBoxGeo, factoryRoofMat, cx + sx, h + 1.4, cz, 4.6, 1.4, d * 0.86, 0, 0, 0, true);
      industrialBatch.add(unitBoxGeo, factorySkylightMat, cx + sx + 2.35, h + 1.4, cz, 0.2, 1.1, d * 0.84);
    }
    colliders.push({ minX: cx - w * 0.5, maxX: cx + w * 0.5, minZ: cz - d * 0.5, maxZ: cz + d * 0.5 });
  };
  addAssemblyHall(18, -118, 34, 8.2, 18);
  addAssemblyHall(82, -118, 32, 8.5, 18);
  addAssemblyHall(-96, -116, 30, 7.6, 16);

  // Twin Red-White Tall Smokestacks + Water Towers behind Assembly Halls
  const factorySmokeSpots: { x: number; y: number; z: number; scale: number }[] = [];
  for (const chX of [10, 90]) {
    for (let seg = 0; seg < 6; seg++) {
      const r = 1.65 - seg * 0.14;
      industrialBatch.add(
        unitCylGeo,
        seg >= 4 ? (seg % 2 === 0 ? redAccentMat : whiteTrimMat) : factoryBrickMat,
        chX,
        2.5 + seg * 5.0,
        -135,
        r,
        5.0,
        r,
        0,
        0,
        0,
        true
      );
    }
    factorySmokeSpots.push({ x: chX, y: 30.2, z: -135, scale: 1.4 });
    colliders.push({ minX: chX - 2.0, maxX: chX + 2.0, minZ: -137.0, maxZ: -133.0 });
  }
  for (const wtX of [24, 78]) {
    industrialBatch.add(unitCylGeo, steelMat, wtX, 7.5, -136, 1.0, 15.0, 1.0, 0, 0, 0, true);
    industrialBatch.add(unitCylGeo, factoryWallMat, wtX, 16.5, -136, 2.5, 3.8, 2.5, 0, 0, 0, true);
    industrialBatch.add(unitBoxGeo, dkRoofMat, wtX, 18.8, -136, 5.2, 0.7, 5.2);
  }

  // Yellow Overhead Gantry Cranes & Parked Ural / Municipal Trucks inside Factory Courtyard
  for (const gcX of [-42, 40, 114]) {
    industrialBatch.add(unitBoxGeo, craneYellowMat, gcX - 5.2, 5.2, -101, 0.7, 10.4, 0.7, 0, 0, 0, true);
    industrialBatch.add(unitBoxGeo, craneYellowMat, gcX + 5.2, 5.2, -101, 0.7, 10.4, 0.7, 0, 0, 0, true);
    industrialBatch.add(unitBoxGeo, craneYellowMat, gcX, 10.4, -101, 13.0, 1.0, 1.1, 0, 0, 0, true);
    industrialBatch.add(unitBoxGeo, dkRoofMat, gcX, 9.6, -101, 2.4, 0.9, 1.4);
  }
  // Parked military Ural & orange municipal trucks along factory lot (z = -99.5)
  for (let i = 0; i < 6; i++) {
    const tx = -8 + i * 7.2;
    const isOrange = i % 2 === 1;
    industrialBatch.add(unitBoxGeo, isOrange ? orangeTruckMat : boxcarOliveMat, tx, 1.25, -99.5, 2.3, 1.6, 5.4, 0, 0, 0, true);
    industrialBatch.add(unitBoxGeo, tireDarkMat, tx, 0.45, -99.5, 2.4, 0.7, 4.8);
  }

  // 5c. Miass Street Furniture: Bus Stops, Benches, Planters, Kiosks & Traffic Lights
  for (const [bx, bz, flipZ] of [
    [-46, -11.4, 1],
    [46, -11.4, 1],
    [-46, 12.6, -1],
    [46, 12.6, -1]
  ] as [number, number, number][]) {
    industrialBatch.add(unitBoxGeo, steelMat, bx - 2.3, 1.3, bz, 0.14, 2.6, 0.14);
    industrialBatch.add(unitBoxGeo, steelMat, bx + 2.3, 1.3, bz, 0.14, 2.6, 0.14);
    industrialBatch.add(unitBoxGeo, dkRoofMat, bx, 2.65, bz + flipZ * 0.5, 5.2, 0.18, 2.2, 0, 0, 0, true);
    industrialBatch.add(unitBoxGeo, busStopGlassMat, bx, 1.35, bz - flipZ * 0.45, 4.6, 2.2, 0.08);
    industrialBatch.add(unitBoxGeo, woodTieMat, bx, 0.52, bz + flipZ * 0.15, 3.6, 0.14, 0.65);
    colliders.push({ minX: bx - 2.6, maxX: bx + 2.6, minZ: bz - 0.9, maxZ: bz + 0.9 });
  }

  // Park benches & concrete flower planters around Central Square Fountain & Skver
  for (const [px, pz] of [
    [-7.5, -17.0],
    [7.5, -17.0],
    [0, -23.2],
    [-21, 18.0],
    [21, 18.0],
    [-10, 29.0],
    [16, 29.0]
  ] as [number, number][]) {
    industrialBatch.add(unitBoxGeo, woodTieMat, px, 0.55, pz, 2.2, 0.14, 0.65);
    industrialBatch.add(unitBoxGeo, steelMat, px - 0.9, 0.35, pz, 0.12, 0.55, 0.6);
    industrialBatch.add(unitBoxGeo, steelMat, px + 0.9, 0.35, pz, 0.12, 0.55, 0.6);
    industrialBatch.add(unitBoxGeo, dkPlinthMat, px + 1.8, 0.42, pz, 1.1, 0.6, 1.1);
    industrialBatch.add(unitBoxGeo, parkGrassMat, px + 1.8, 0.72, pz, 0.85, 0.16, 0.85);
  }

  // Three Soviet Street Kiosks («ПРОДУКТЫ» / «ПРЕССА»)
  for (const [kx, kz, kw, kd] of [
    [-54, 15.5, 4.2, 2.8],
    [54, -15.5, 4.2, 2.8],
    [-54, 62.5, 4.0, 2.8]
  ] as [number, number, number, number][]) {
    industrialBatch.add(unitBoxGeo, factoryWallMat, kx, 1.45, kz, kw, 2.9, kd, 0, 0, 0, true);
    industrialBatch.add(unitBoxGeo, miassSignMat, kx, 2.45, kz + kd * 0.5 + 0.05, kw * 0.8, 0.55, 0.08);
    industrialBatch.add(unitBoxGeo, litWindowMat, kx, 1.45, kz + kd * 0.5 + 0.04, kw * 0.65, 1.0, 0.08);
    industrialBatch.add(unitBoxGeo, dkRoofMat, kx, 3.0, kz, kw + 0.5, 0.25, kd + 0.5);
    colliders.push({ minX: kx - kw * 0.5, maxX: kx + kw * 0.5, minZ: kz - kd * 0.5, maxZ: kz + kd * 0.5 });
  }

  // Intersection Traffic-Light Gantries at Prospekt & Romanenko (x=-61) / 8 Marta (x=+61)
  for (const tx of [-52, 52]) {
    industrialBatch.add(unitBoxGeo, steelMat, tx, 2.75, -10.5, 0.26, 5.5, 0.26);
    industrialBatch.add(unitBoxGeo, steelMat, tx + (tx < 0 ? -4.5 : 4.5), 5.3, -10.5, 9.2, 0.22, 0.22);
    industrialBatch.add(unitBoxGeo, tireDarkMat, tx + (tx < 0 ? -6.5 : 6.5), 4.75, -10.5, 0.45, 1.05, 0.45);
    industrialBatch.add(unitBoxGeo, signalRedMat, tx + (tx < 0 ? -6.5 : 6.5), 5.0, -10.22, 0.24, 0.24, 0.1);
    industrialBatch.add(unitBoxGeo, signalAmberMat, tx + (tx < 0 ? -6.5 : 6.5), 4.65, -10.22, 0.24, 0.24, 0.1);
  }

  // Warm Interior Window Glow Accents on DK & Factory Courtyard
  for (const [lx, ly, lz] of [
    [-13.5, 7.82, -40.1],
    [13.5, 7.82, -40.1],
    [0, 3.82, -40.1],
    [-27.3, 5.3, -106.3],
    [-20.7, 7.8, -106.3],
    [-17.4, 2.8, -106.3]
  ] as [number, number, number][]) {
    industrialBatch.add(unitBoxGeo, litWindowMat, lx, ly, lz, 1.35, 1.5, 0.12);
  }

  industrialBatch.flushInto(group, trackGeo, true);

  // =========================================================================
  // 6. СКВЕР 250-ЛЕТИЯ МИАССА (Low Stone Plinth; Stele & Street Clock are physical props!)
  // =========================================================================
  const steleBase = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(5.2, 0.7, 5.2)), dkPlinthMat);
  steleBase.position.set(-16, 0.55, 24);
  group.add(steleBase);

  // =========================================================================
  // 7. EXPANDED TEARDOWN-STYLE VOXEL DESTRUCTIBLE MIASS BUILDINGS (30 BUILDINGS)
  // =========================================================================
  const colStalinSand = 0xc2ab82;
  const colStalinOchre = 0xb59568;
  const colBrickWarm = 0x875c4b;
  const colPanelGray = 0x7b8289;
  const colDarkSlate = 0x62686e;

  const voxelBuildingSpecs: VoxelBuildingSpec[] = [
    {
      id: 'twin_tower_west',
      x: -36,
      z: -28,
      w: 23.2,
      d: 14.2,
      h: 15.4,
      color: 0xc8b187,
      onStructuralCollapse: () => {
        const top = towerTopGroups[0];
        if (top) {
          top.position.set(-34.5, 1.8, -26.5);
          top.rotation.set(0.32, 0.25, -1.28);
        }
      }
    },
    {
      id: 'twin_tower_east',
      x: 36,
      z: -28,
      w: 23.2,
      d: 14.2,
      h: 15.4,
      color: 0xc8b187,
      onStructuralCollapse: () => {
        const top = towerTopGroups[1];
        if (top) {
          top.position.set(34.5, 1.8, -26.5);
          top.rotation.set(0.28, -0.22, 1.28);
        }
      }
    },
    { id: 'bldg_0', x: -38, z: 24, w: 18, d: 13, h: 14, color: colStalinSand },
    { id: 'bldg_1', x: -12, z: 36, w: 16, d: 10, h: 11, color: colStalinOchre },
    { id: 'bldg_2', x: 42, z: 24, w: 14, d: 13, h: 9.5, color: colStalinSand, damaged: true },

    // West residential courtyard (Romanenko .. West Ring)
    { id: 'bldg_3', x: -84, z: -20, w: 18, d: 14, h: 16, color: colStalinSand },
    { id: 'bldg_4', x: -84, z: -48, w: 20, d: 15, h: 18, color: colBrickWarm },
    { id: 'bldg_5', x: -102, z: -34, w: 12, d: 22, h: 21, color: colPanelGray, damaged: true },
    { id: 'bldg_6', x: -84, z: 24, w: 18, d: 14, h: 15, color: colStalinOchre },
    { id: 'bldg_7', x: -102, z: 28, w: 12, d: 16, h: 18, color: colBrickWarm },

    // Outer West residential quarter (x = -134)
    { id: 'bldg_13', x: -134, z: -24, w: 18, d: 16, h: 16, color: colBrickWarm },
    { id: 'bldg_14', x: -134, z: 26, w: 18, d: 16, h: 15, color: colStalinSand },
    { id: 'bldg_15', x: -134, z: 76, w: 18, d: 16, h: 17, color: colPanelGray },

    // East residential courtyard (8 Marta .. East Ring)
    { id: 'bldg_8', x: 84, z: -20, w: 18, d: 14, h: 15, color: colStalinSand },
    { id: 'bldg_9', x: 84, z: -48, w: 20, d: 15, h: 19, color: colPanelGray },
    { id: 'bldg_10', x: 102, z: -34, w: 12, d: 22, h: 22, color: colBrickWarm, damaged: true },
    { id: 'bldg_11', x: 84, z: 24, w: 18, d: 14, h: 14, color: colStalinOchre },
    { id: 'bldg_12', x: 102, z: 28, w: 12, d: 16, h: 17, color: colDarkSlate },

    // Outer East residential quarter (x = +134)
    { id: 'bldg_16', x: 134, z: -24, w: 18, d: 16, h: 18, color: colPanelGray },
    { id: 'bldg_17', x: 134, z: 26, w: 18, d: 16, h: 16, color: colBrickWarm, damaged: true },
    { id: 'bldg_23', x: 134, z: 76, w: 18, d: 16, h: 18, color: colStalinOchre },

    // South Miass districts (ul. Likhacheva -> South Ring)
    { id: 'bldg_18', x: -34, z: 74, w: 22, d: 14, h: 17, color: colBrickWarm },
    { id: 'bldg_19', x: 0, z: 78, w: 22, d: 15, h: 15, color: colPanelGray, damaged: true },
    { id: 'bldg_20', x: 34, z: 74, w: 22, d: 14, h: 16, color: colStalinOchre },
    { id: 'bldg_21', x: -86, z: 86, w: 20, d: 14, h: 20, color: colDarkSlate },
    { id: 'bldg_22', x: 86, z: 86, w: 20, d: 14, h: 19, color: colBrickWarm },
    { id: 'bldg_24', x: -34, z: 126, w: 22, d: 14, h: 18, color: colStalinSand },
    { id: 'bldg_25', x: 0, z: 126, w: 22, d: 14, h: 19, color: colPanelGray },
    { id: 'bldg_26', x: 34, z: 126, w: 22, d: 14, h: 17, color: colBrickWarm },
    { id: 'bldg_27', x: 88, z: 126, w: 20, d: 14, h: 18, color: colDarkSlate }
  ];

  // Evacuation courtyard marker pad in front of «МИАСС» Factory Administration (-24, -101)
  const evacPad = new THREE.Mesh(
    trackGeo(new THREE.BoxGeometry(10.5, 0.04, 7.5)),
    dkPlinthMat
  );
  evacPad.position.set(-24, 0.03, -101);
  evacPad.receiveShadow = true;
  const evacCanopy = new THREE.Mesh(
    trackGeo(new THREE.BoxGeometry(6.8, 0.28, 3.2)),
    factoryRoofMat
  );
  evacCanopy.position.set(-24, 3.25, -105.2);
  evacCanopy.castShadow = true;
  group.add(evacPad, evacCanopy);

  // =========================================================================
  // 7b. RUSSIAN APARTMENT FACADES: BALCONIES, WINDOWS, LIT ROOMS & FIRES
  // =========================================================================
  const facadeConcreteMatrices: THREE.Matrix4[] = [];
  const facadeDarkWinMatrices: THREE.Matrix4[] = [];
  const facadeLitWinMatrices: THREE.Matrix4[] = [];
  const facadeFireWinMatrices: THREE.Matrix4[] = [];
  const buildingFacadeRanges: Array<{
    cStart: number;
    cEnd: number;
    dStart: number;
    dEnd: number;
    lStart: number;
    lEnd: number;
    fStart: number;
    fEnd: number;
  }> = [];
  const windowFireSpots: { x: number; y: number; z: number; scale: number }[] = [];

  const pushBoxMat = (
    arr: THREE.Matrix4[],
    x: number,
    y: number,
    z: number,
    ry: number,
    sx: number,
    sy: number,
    sz: number
  ): void => {
    tmpObj.position.set(x, y, z);
    tmpObj.rotation.set(0, ry, 0);
    tmpObj.scale.set(sx, sy, sz);
    tmpObj.updateMatrix();
    arr.push(tmpObj.matrix.clone());
  };

  voxelBuildingSpecs.forEach((bSpec, bIdx) => {
    const cStart = facadeConcreteMatrices.length;
    const dStart = facadeDarkWinMatrices.length;
    const lStart = facadeLitWinMatrices.length;
    const fStart = facadeFireWinMatrices.length;

    const baseY = 0.22;
    const floorH = 3.0;
    const maxFloors = Math.floor((bSpec.h - 1.4) / floorH);
    const isTwin = bSpec.id.startsWith('twin_tower');

    // Horizontal concrete belt molding above ground plinth + roof cornice on all buildings
    pushBoxMat(
      facadeConcreteMatrices,
      bSpec.x,
      baseY + 2.85,
      bSpec.z,
      0,
      bSpec.w + 0.3,
      0.24,
      bSpec.d + 0.3
    );
    pushBoxMat(
      facadeConcreteMatrices,
      bSpec.x,
      baseY + bSpec.h - 0.16,
      bSpec.z,
      0,
      bSpec.w + 0.48,
      0.34,
      bSpec.d + 0.48
    );

    const bayStep = 3.25;
    const addFacadeWall = (
      wallLen: number,
      ry: number,
      cx: number,
      cz: number,
      outX: number,
      outZ: number,
      alongX: number,
      alongZ: number,
      allowBalconies: boolean
    ): void => {
      const bayCount = Math.max(1, Math.floor((wallLen - 2.4) / bayStep));
      const startOff = -((bayCount - 1) * bayStep) * 0.5;
      for (let fl = 1; fl <= maxFloors; fl++) {
        const wy = baseY + (fl - 0.5) * floorH + 1.05;
        if (wy + 1.0 > baseY + bSpec.h - 0.6) continue;
        for (let bi = 0; bi < bayCount; bi++) {
          const offset = startOff + bi * bayStep;
          const wx = cx + alongX * offset + outX * 0.06;
          const wz = cz + alongZ * offset + outZ * 0.06;

          // Skip damaged corner notch on pre-damaged buildings
          if (
            bSpec.damaged &&
            fl >= maxFloors - 1 &&
            wx < bSpec.x - bSpec.w * 0.18 &&
            wz > bSpec.z + bSpec.d * 0.15
          ) {
            continue;
          }

          const hash = Math.abs((bIdx * 41 + fl * 17 + bi * 29 + Math.round(ry * 10)) % 100);
          const isFireWin =
            !isTwin &&
            windowFireSpots.length < 14 &&
            fl >= 2 &&
            fl <= maxFloors &&
            hash === 17 + (bIdx % 7) * 5;
          const isLitWin = !isFireWin && hash % 5 === 1;

          // Window frame surround & sill
          pushBoxMat(facadeConcreteMatrices, wx, wy, wz, ry, 1.56, 1.66, 0.14);
          pushBoxMat(
            facadeConcreteMatrices,
            wx + outX * 0.08,
            wy - 0.84,
            wz + outZ * 0.08,
            ry,
            1.72,
            0.14,
            0.26
          );

          // Window pane: blazing fire, warm interior light, or dark glass
          const gxPos = wx + outX * 0.05;
          const gzPos = wz + outZ * 0.05;
          if (isFireWin) {
            pushBoxMat(facadeFireWinMatrices, gxPos, wy, gzPos, ry, 1.24, 1.38, 0.16);
            windowFireSpots.push({
              x: wx + outX * 0.55,
              y: wy - 0.55,
              z: wz + outZ * 0.55,
              scale: 0.92
            });
          } else if (isLitWin) {
            pushBoxMat(facadeLitWinMatrices, gxPos, wy, gzPos, ry, 1.24, 1.38, 0.16);
          } else {
            pushBoxMat(facadeDarkWinMatrices, gxPos, wy, gzPos, ry, 1.24, 1.38, 0.16);
          }

          // Classic Soviet concrete balconies with front & side parapets on alternating residential bays
          if (allowBalconies && !isTwin && fl >= 2 && (bi + bIdx) % 2 === 0 && hash % 4 !== 0) {
            const bOut = 0.62;
            const bx = cx + alongX * offset + outX * bOut;
            const bz = cz + alongZ * offset + outZ * bOut;
            // Balcony floor slab
            pushBoxMat(facadeConcreteMatrices, bx, wy - 0.92, bz, ry, 2.35, 0.16, 1.15);
            // Front parapet panel
            pushBoxMat(
              facadeConcreteMatrices,
              bx + outX * 0.5,
              wy - 0.42,
              bz + outZ * 0.5,
              ry,
              2.35,
              0.84,
              0.12
            );
            // Side parapet railings
            pushBoxMat(
              facadeConcreteMatrices,
              bx - alongX * 1.12,
              wy - 0.42,
              bz - alongZ * 1.12,
              ry,
              0.12,
              0.84,
              1.12
            );
            pushBoxMat(
              facadeConcreteMatrices,
              bx + alongX * 1.12,
              wy - 0.42,
              bz + alongZ * 1.12,
              ry,
              0.12,
              0.84,
              1.12
            );
          }
        }
      }
    };

    // North (-Z), South (+Z), West (-X), East (+X) walls
    addFacadeWall(bSpec.w, Math.PI, bSpec.x, bSpec.z - bSpec.d * 0.5, 0, -1, 1, 0, true);
    addFacadeWall(bSpec.w, 0, bSpec.x, bSpec.z + bSpec.d * 0.5, 0, 1, 1, 0, true);
    addFacadeWall(bSpec.d, -Math.PI * 0.5, bSpec.x - bSpec.w * 0.5, bSpec.z, -1, 0, 0, 1, bSpec.d >= 16);
    addFacadeWall(bSpec.d, Math.PI * 0.5, bSpec.x + bSpec.w * 0.5, bSpec.z, 1, 0, 0, 1, bSpec.d >= 16);

    const range = {
      cStart,
      cEnd: facadeConcreteMatrices.length,
      dStart,
      dEnd: facadeDarkWinMatrices.length,
      lStart,
      lEnd: facadeLitWinMatrices.length,
      fStart,
      fEnd: facadeFireWinMatrices.length
    };
    buildingFacadeRanges.push(range);
  });

  const makeFacadeInst = (
    matrices: THREE.Matrix4[],
    mat: THREE.Material,
    castShadow: boolean
  ): THREE.InstancedMesh => {
    const inst = new THREE.InstancedMesh(unitBoxGeo, mat, Math.max(1, matrices.length));
    inst.castShadow = castShadow;
    inst.receiveShadow = true;
    matrices.forEach((m, idx) => inst.setMatrixAt(idx, m));
    if (matrices.length === 0) {
      inst.setMatrixAt(0, new THREE.Matrix4().makeScale(0, 0, 0));
    }
    inst.instanceMatrix.needsUpdate = true;
    group.add(inst);
    return inst;
  };

  const facadeConcreteInst = makeFacadeInst(facadeConcreteMatrices, balconyConcreteMat, true);
  const facadeDarkWinInst = makeFacadeInst(facadeDarkWinMatrices, windowGlassMat, false);
  const facadeLitWinInst = makeFacadeInst(facadeLitWinMatrices, litWindowMat, false);
  const facadeFireWinInst = makeFacadeInst(facadeFireWinMatrices, fireWindowMat, false);
  const zeroFacadeMat = new THREE.Matrix4().makeScale(0, 0, 0);

  const hideBuildingFacade = (bIdx: number): void => {
    const r = buildingFacadeRanges[bIdx];
    if (!r) return;
    for (let i = r.cStart; i < r.cEnd; i++) facadeConcreteInst.setMatrixAt(i, zeroFacadeMat);
    for (let i = r.dStart; i < r.dEnd; i++) facadeDarkWinInst.setMatrixAt(i, zeroFacadeMat);
    for (let i = r.lStart; i < r.lEnd; i++) facadeLitWinInst.setMatrixAt(i, zeroFacadeMat);
    for (let i = r.fStart; i < r.fEnd; i++) facadeFireWinInst.setMatrixAt(i, zeroFacadeMat);
    facadeConcreteInst.instanceMatrix.needsUpdate = true;
    facadeDarkWinInst.instanceMatrix.needsUpdate = true;
    facadeLitWinInst.instanceMatrix.needsUpdate = true;
    facadeFireWinInst.instanceMatrix.needsUpdate = true;
  };

  const restoreAllBuildingFacades = (): void => {
    facadeConcreteMatrices.forEach((m, idx) => facadeConcreteInst.setMatrixAt(idx, m));
    facadeDarkWinMatrices.forEach((m, idx) => facadeDarkWinInst.setMatrixAt(idx, m));
    facadeLitWinMatrices.forEach((m, idx) => facadeLitWinInst.setMatrixAt(idx, m));
    facadeFireWinMatrices.forEach((m, idx) => facadeFireWinInst.setMatrixAt(idx, m));
    facadeConcreteInst.instanceMatrix.needsUpdate = true;
    facadeDarkWinInst.instanceMatrix.needsUpdate = true;
    facadeLitWinInst.instanceMatrix.needsUpdate = true;
    facadeFireWinInst.instanceMatrix.needsUpdate = true;
  };

  voxelBuildingSpecs.forEach((bSpec, bIdx) => {
    const prevCollapse = bSpec.onStructuralCollapse;
    bSpec.onStructuralCollapse = (center: THREE.Vector3) => {
      prevCollapse?.(center);
      hideBuildingFacade(bIdx);
    };
  });

  const windowsInst = new THREE.InstancedMesh(
    winPaneGeo,
    windowGlassMat,
    Math.max(1, windowMatrices.length)
  );
  windowMatrices.forEach((m, idx) => windowsInst.setMatrixAt(idx, m));
  windowsInst.instanceMatrix.needsUpdate = true;
  group.add(windowsInst);

  // =========================================================================
  // 8. LUSH MULTI-SPECIES WIND TREES (MIASS + RIVERBANKS + HIGHWAY + VILLAGE)
  // =========================================================================
  const treeSpots: TreeSpotSpec[] = [
    // Miass Central Plaza & Skver
    { x: -24, z: -13, kind: 'conifer', scale: 1.08 },
    { x: -24, z: -22, kind: 'conifer', scale: 1.15 },
    { x: -24, z: -31, kind: 'conifer', scale: 1.02 },
    { x: 24, z: -13, kind: 'conifer', scale: 1.1 },
    { x: 24, z: -22, kind: 'conifer', scale: 1.14 },
    { x: 24, z: -31, kind: 'conifer', scale: 1.05 },
    { x: -26, z: 16, kind: 'birch', scale: 1.05 },
    { x: -8, z: 16, kind: 'birch', scale: 0.96 },
    { x: -26, z: 31, kind: 'poplar', scale: 1.08 },
    { x: 10, z: 31, kind: 'birch', scale: 1.02 },
    { x: 28, z: 31, kind: 'poplar', scale: 1.1 },
    { x: 32, z: 16, kind: 'conifer', scale: 0.98 },
    { x: -3, z: 24, kind: 'birch', scale: 0.95 },
    { x: 18, z: 22, kind: 'poplar', scale: 1.06 },
    // Miass Prospekt & Residential Avenues
    { x: -46, z: 15, kind: 'poplar', scale: 1.05 },
    { x: 48, z: -14, kind: 'birch', scale: 1.0 },
    { x: -74, z: -14, kind: 'poplar', scale: 1.04 },
    { x: 74, z: -14, kind: 'birch', scale: 0.98 },
    { x: -74, z: 14, kind: 'birch', scale: 1.06 },
    { x: 74, z: 14, kind: 'poplar', scale: 1.08 },
    { x: -88, z: 68, kind: 'birch', scale: 1.02 },
    { x: 88, z: 68, kind: 'conifer', scale: 1.05 },
    { x: -96, z: 76, kind: 'poplar', scale: 1.04 },
    { x: 96, z: 76, kind: 'birch', scale: 0.96 },
    { x: -122, z: -14, kind: 'scorched', scale: 0.92 },
    { x: 122, z: -14, kind: 'poplar', scale: 1.05 },
    { x: -122, z: 14, kind: 'birch', scale: 0.98 },
    { x: 122, z: 14, kind: 'scorched', scale: 0.95 },
    // Miass Riverbanks (north & south canal promenade)
    { x: -42, z: -64, kind: 'birch', scale: 1.08 },
    { x: 42, z: -64, kind: 'poplar', scale: 1.1 },
    { x: -88, z: -64, kind: 'birch', scale: 1.02 },
    { x: 88, z: -64, kind: 'birch', scale: 1.04 },
    { x: -128, z: -64, kind: 'conifer', scale: 1.0 },
    { x: 128, z: -64, kind: 'poplar', scale: 1.06 },
    { x: -16, z: -64, kind: 'poplar', scale: 1.04 },
    { x: 16, z: -64, kind: 'birch', scale: 0.98 },
    // Highway Forest Line (Stretch 1: Base -> Village, Stretch 2: Village -> Miass)
    { x: -454, z: -17, kind: 'conifer', scale: 1.18 },
    { x: -432, z: 18, kind: 'birch', scale: 1.06 },
    { x: -414, z: -19, kind: 'conifer', scale: 1.14 },
    { x: -396, z: 17, kind: 'poplar', scale: 1.08 },
    { x: -380, z: -18, kind: 'birch', scale: 1.02 },
    { x: -368, z: 19, kind: 'conifer', scale: 1.15 },
    { x: -194, z: -18, kind: 'birch', scale: 1.04 },
    { x: -182, z: 17, kind: 'conifer', scale: 1.12 },
    { x: -166, z: -16, kind: 'scorched', scale: 0.94 },
    { x: -154, z: 18, kind: 'poplar', scale: 1.1 },
    { x: -138, z: -19, kind: 'conifer', scale: 1.08 }
  ];

  // =========================================================================
  // 9. PHYSICAL & DESTRUCTIBLE MAP PROPS
  // =========================================================================
  const propSpecs: PhysicalPropSpec[] = [];

  propSpecs.push(
    { id: 'skver_stele', kind: 'stele_pillar', x: -16, z: 24, yaw: 0 },
    { id: 'skver_clock', kind: 'street_clock', x: 16, z: 16, yaw: 0 }
  );

  const lampPlacements = [
    { x: -46, z: -9.5, rotY: -Math.PI * 0.5 },
    { x: -24, z: -9.5, rotY: -Math.PI * 0.5 },
    { x: 24, z: -9.5, rotY: -Math.PI * 0.5 },
    { x: 46, z: -9.5, rotY: -Math.PI * 0.5 },
    { x: -46, z: 11.5, rotY: Math.PI * 0.5 },
    { x: -20, z: 11.5, rotY: Math.PI * 0.5 },
    { x: 20, z: 11.5, rotY: Math.PI * 0.5 },
    { x: 46, z: 11.5, rotY: Math.PI * 0.5 },
    { x: -53, z: -34, rotY: Math.PI },
    { x: 53, z: -34, rotY: 0 },
    { x: -53, z: 36, rotY: Math.PI },
    { x: 53, z: 36, rotY: 0 },
    { x: -28, z: 43, rotY: -Math.PI * 0.5 },
    { x: 28, z: 43, rotY: -Math.PI * 0.5 },
    { x: -28, z: 96, rotY: -Math.PI * 0.5 },
    { x: 28, z: 96, rotY: -Math.PI * 0.5 }
  ];
  lampPlacements.forEach((lp, idx) => {
    propSpecs.push({
      id: `lamp_${idx}`,
      kind: 'lamp',
      x: lp.x,
      z: lp.z,
      yaw: lp.rotY
    });
  });

  const barrierPositions = [
    { x: -15.5, z: 6.2, yaw: 0.25 },
    { x: 16.5, z: -6.5, yaw: -0.2 },
    { x: -55, z: -4, yaw: 1.48 },
    { x: 55, z: 4, yaw: 1.56 },
    { x: 0, z: 46, yaw: 0.12 },
    { x: -48, z: -62, yaw: 0.4 },
    { x: 48, z: 100, yaw: 0.1 }
  ];
  barrierPositions.forEach((bp, idx) => {
    propSpecs.push({
      id: `barrier_${idx}`,
      kind: 'barrier',
      x: bp.x,
      z: bp.z,
      yaw: bp.yaw
    });
  });

  const rubbleClusters = [
    { x: -16, z: -10 },
    { x: 17, z: -10 },
    { x: 46, z: 14 },
    { x: -46, z: -14 },
    { x: -72, z: -60 },
    { x: 72, z: 62 }
  ];
  let rIdx = 0;
  for (const rc of rubbleClusters) {
    for (let k = 0; k < 6; k++) {
      const angle = k * 1.05;
      const dist = 0.6 + (k % 3) * 0.75;
      propSpecs.push({
        id: `rubble_${rIdx++}`,
        kind: 'rubble',
        x: rc.x + Math.cos(angle) * dist,
        z: rc.z + Math.sin(angle) * dist,
        yaw: k * 1.1,
        scaleX: 1.1 + (k % 2) * 0.6,
        scaleY: 0.55 + (k % 3) * 0.3,
        scaleZ: 0.9 + (k % 2) * 0.5
      });
    }
  }

  const barrelSpots = [
    { x: -8.5, z: -14.5 },
    { x: 8.5, z: -14.5 },
    { x: -24.5, z: -3.0 },
    { x: 25.0, z: 3.5 },
    { x: -42.0, z: -7.2 },
    { x: 42.0, z: -1.5 },
    { x: -58.5, z: -14.0 },
    { x: 58.5, z: -14.0 },
    { x: -58.5, z: 22.0 },
    { x: 58.5, z: 22.0 },
    { x: -18.0, z: 48.0 },
    { x: 20.0, z: 54.0 },
    { x: -28.0, z: -62.0 },
    { x: 28.0, z: -62.0 },
    { x: -20.0, z: 102.0 },
    { x: 20.0, z: 102.0 }
  ];
  barrelSpots.forEach((spot, idx) => {
    propSpecs.push({ id: `barrel_${idx}`, kind: 'barrel', x: spot.x, z: spot.z });
  });

  const crateSpots = [
    { x: -9.5, z: -16.5, yaw: 0.2 },
    { x: 9.5, z: -16.5, yaw: -0.35 },
    { x: -29.0, z: 6.5, yaw: 0.5 },
    { x: 30.0, z: -5.0, yaw: -0.2 },
    { x: -55.0, z: 6.0, yaw: 0.3 },
    { x: 55.0, z: -6.0, yaw: -0.4 },
    { x: -10.0, z: 45.0, yaw: 0.15 },
    { x: 14.0, z: 45.0, yaw: -0.5 },
    { x: -64.0, z: -42.0, yaw: 0.7 },
    { x: 64.0, z: -42.0, yaw: -0.25 }
  ];
  crateSpots.forEach((spot, idx) => {
    propSpecs.push({ id: `crate_${idx}`, kind: 'crate', x: spot.x, z: spot.z, yaw: spot.yaw });
  });

  const weakBarricades = [
    { x: 0.0, z: -10.0, yaw: 0.04 },
    { x: -22.0, z: -6.0, yaw: 1.48 },
    { x: 22.5, z: 1.2, yaw: 1.62 },
    { x: -61.0, z: -11.0, yaw: 0.08 },
    { x: 61.0, z: -11.0, yaw: -0.06 },
    { x: 0.0, z: 54.0, yaw: 0.05 }
  ];
  weakBarricades.forEach((spot, idx) => {
    propSpecs.push({
      id: `weak_barricade_${idx}`,
      kind: 'weak_barricade',
      x: spot.x,
      z: spot.z,
      yaw: spot.yaw
    });
  });

  // =========================================================================
  // 10. PHYSICAL DEFORMABLE ABANDONED VEHICLES ON MIASS AVENUES
  // =========================================================================
  const carTaxiColor = 0xa88d3a;

  const carPlacements: WreckCarSpec[] = [
    { x: -22, z: -2.8, yaw: 1.48, color: 0xe2b73b, variant: 'sedan', accentColor: 0xf4cf4e, burning: false },
    { x: 23, z: 5.5, yaw: 1.65, color: 0x3b76c2, variant: 'suv', flipped: true },
    { x: -34, z: 5.2, yaw: 1.35, color: 0x9b4b38, variant: 'gazelle', burning: true },
    { x: 35, z: -3.2, yaw: 1.75, color: 0xdedede, variant: 'sedan', accentColor: 0xe66524 },
    { x: -62, z: -24, yaw: 0.18, color: 0x2c4b78, variant: 'bukhanka', accentColor: 0xd9dde2, flipped: true },
    { x: 60, z: -18, yaw: -0.22, color: 0xaa302a, variant: 'suv', burning: true },
    { x: -61, z: 32, yaw: 0.3, color: 0xd8b44c, variant: 'paz_bus', accentColor: 0xe8ddc2 },
    { x: 62, z: 26, yaw: -0.15, color: 0xdadce0, variant: 'suv' },
    { x: -16, z: 52, yaw: 1.52, color: 0x2a2c30, variant: 'sedan', burning: true },
    { x: 24, z: 49, yaw: 1.68, color: 0x4b5c3b, variant: 'kamaz', accentColor: 0x6f5436 },
    { x: -14, z: -61, yaw: 1.44, color: 0xb7b8af, variant: 'bukhanka', accentColor: 0xd0d0c6, burning: true },
    { x: 32, z: -62, yaw: 1.72, color: carTaxiColor, variant: 'sedan', accentColor: 0xf4cf4e },
    { x: -112, z: 4.5, yaw: 0.25, color: 0xd8b44c, variant: 'paz_bus', accentColor: 0xe8ddc2, burning: true },
    { x: 112, z: -4.2, yaw: -0.3, color: 0x9b4b38, variant: 'gazelle', burning: true },
    // Additional smashed & burning Russian vehicles across Miass intersections & Factory approach
    { x: -49, z: 5.5, yaw: 1.12, color: 0xc2c6c9, variant: 'sedan', flipped: true },
    { x: 48, z: -4.5, yaw: -1.38, color: 0x8d342d, variant: 'bukhanka', accentColor: 0xd9dde2, burning: true },
    { x: -78, z: 5.2, yaw: 1.62, color: 0x3b4d34, variant: 'kamaz', burning: true },
    { x: 82, z: 4.8, yaw: 1.44, color: 0xe2b73b, variant: 'sedan', accentColor: 0x212428, flipped: true },
    { x: -64, z: -56, yaw: 0.42, color: 0x94483a, variant: 'gazelle', burning: true },
    { x: 64, z: -52, yaw: -0.35, color: 0x456384, variant: 'suv', flipped: true },
    { x: -64, z: 68, yaw: 0.28, color: 0xcfcac2, variant: 'sedan', burning: true },
    { x: 62, z: 74, yaw: -0.45, color: 0x4b5c3b, variant: 'bukhanka', flipped: true },
    { x: -56, z: -102, yaw: 1.25, color: 0xa8382e, variant: 'sedan', burning: true },
    { x: 48, z: -101, yaw: 1.72, color: 0xd8b44c, variant: 'gazelle', burning: true }
  ];

  propSpecs.push(
    { id: 'city_corpse_0', kind: 'corpse', x: -20, z: -5.2, yaw: 0.7, color: 0x454f44 },
    { id: 'city_corpse_1', kind: 'corpse', x: 16, z: -4.2, yaw: -1.3, color: 0x563f38 },
    { id: 'city_corpse_2', kind: 'corpse', x: -38, z: -1.8, yaw: 2.2, color: 0x384354 },
    { id: 'city_corpse_3', kind: 'corpse', x: 28, z: 1.8, yaw: 0.3, color: 0x4f4a45 },
    { id: 'city_corpse_4', kind: 'corpse', x: -112, z: -12, yaw: 1.1, color: 0x3d4838 },
    { id: 'city_corpse_5', kind: 'corpse', x: 112, z: 12, yaw: -1.8, color: 0x553b35 },
    { id: 'city_corpse_6', kind: 'corpse', x: -47, z: 4.1, yaw: 0.4, color: 0x4c423c },
    { id: 'city_corpse_7', kind: 'corpse', x: 46, z: -2.9, yaw: -2.1, color: 0x3d4c3b },
    { id: 'city_corpse_8', kind: 'corpse', x: -63, z: -22, yaw: 1.6, color: 0x53453d },
    { id: 'city_corpse_9', kind: 'corpse', x: 58, z: -16, yaw: -0.7, color: 0x454d58 },
    { id: 'city_corpse_10', kind: 'corpse', x: -14, z: 49, yaw: 2.4, color: 0x4f3e3a },
    { id: 'city_corpse_11', kind: 'corpse', x: 18, z: 53, yaw: -1.2, color: 0x3c4a38 },
    { id: 'city_corpse_12', kind: 'corpse', x: -58, z: -64, yaw: 0.9, color: 0x59423a },
    { id: 'city_corpse_13', kind: 'corpse', x: -58, z: -98, yaw: -0.4, color: 0x465143 },
    { id: 'city_corpse_14', kind: 'corpse', x: -14, z: -97, yaw: 1.9, color: 0x4b423b },
    { id: 'city_corpse_15', kind: 'corpse', x: 42, z: -98, yaw: -2.4, color: 0x3b444f }
  );

  // =========================================================================
  // 11. WESTERN MILITARY BASE, 18-HOUSE VILLAGE, HIGHWAY & OUTPOST
  // =========================================================================
  const militaryBaseBuild = buildMilitaryBaseAndOutpost();
  const villageBuild = buildVillageSettlement();
  colliders.push(...militaryBaseBuild.extraColliders, ...villageBuild.extraColliders);
  propSpecs.push(...militaryBaseBuild.highwayProps, ...villageBuild.villageProps);
  carPlacements.push(...militaryBaseBuild.highwayCars, ...villageBuild.villageCars);
  treeSpots.push(...villageBuild.villageTrees);
  group.add(militaryBaseBuild.controller.group, villageBuild.group);

  const allCorpseDecals = [
    ...militaryBaseBuild.corpseDecalSpots,
    ...villageBuild.corpseDecalSpots,
    { x: -20, z: -5.2 },
    { x: 16, z: -4.2 },
    { x: -38, z: -1.8 },
    { x: 28, z: 1.8 },
    { x: -112, z: -12 },
    { x: 112, z: 12 },
    { x: -47, z: 4.1 },
    { x: 46, z: -2.9 },
    { x: -63, z: -22 },
    { x: 58, z: -16 },
    { x: -14, z: 49 },
    { x: 18, z: 53 },
    { x: -58, z: -64 },
    { x: -58, z: -98 },
    { x: -14, z: -97 },
    { x: 42, z: -98 }
  ];

  const worldPhysics = new WorldPhysicsManager({
    buildings: voxelBuildingSpecs,
    cars: carPlacements,
    trees: treeSpots,
    props: propSpecs,
    damageSystem,
    effectsPool
  });
  group.add(worldPhysics.group);

  const stampCorpseDecals = (): void => {
    for (let i = 0; i < allCorpseDecals.length; i++) {
      worldPhysics.groundTrails.stampZombieSplatter(
        allCorpseDecals[i].x,
        allCorpseDecals[i].z,
        1.32,
        i * 0.9
      );
    }
  };
  stampCorpseDecals();

  const burningFireSpots = [
    ...worldPhysics.vehicles.getBurningFireSpots(),
    ...windowFireSpots,
    ...factorySmokeSpots
  ];

  return {
    group,
    colliders,
    worldHalfBound,
    worldMinX,
    worldPhysics,
    militaryBase: militaryBaseBuild.controller,
    burningFireSpots,
    evacuationZone: villageBuild.evacuationZone,
    villageHouseCount: villageBuild.houseCount,
    setWetSurface: (wetness: number) => {
      asphaltBaseMat.roughness = THREE.MathUtils.lerp(0.9, 0.36, wetness);
      asphaltBaseMat.metalness = THREE.MathUtils.lerp(0.06, 0.24, wetness);
      roadMainMat.roughness = THREE.MathUtils.lerp(0.85, 0.32, wetness);
      roadMainMat.metalness = THREE.MathUtils.lerp(0.06, 0.26, wetness);
      roadAveMat.roughness = THREE.MathUtils.lerp(0.85, 0.32, wetness);
      roadAveMat.metalness = THREE.MathUtils.lerp(0.06, 0.26, wetness);
      roadRingMat.roughness = THREE.MathUtils.lerp(0.85, 0.32, wetness);
      roadRingMat.metalness = THREE.MathUtils.lerp(0.06, 0.26, wetness);
      roadJunctionMat.roughness = THREE.MathUtils.lerp(0.84, 0.32, wetness);
      roadJunctionMat.metalness = THREE.MathUtils.lerp(0.06, 0.26, wetness);
      sidewalkMat.roughness = THREE.MathUtils.lerp(0.86, 0.42, wetness);
      plazaTileMat.roughness = THREE.MathUtils.lerp(0.84, 0.38, wetness);
      parkGrassMat.roughness = THREE.MathUtils.lerp(0.92, 0.56, wetness);
      villageBuild.setWetSurface(wetness);
    },
    updateEnvironment: (dt: number, elapsedSec: number, windStrength: number) => {
      if (waterRippleTex) {
        waterRippleTex.offset.x = (elapsedSec * 0.08) % 1;
        waterRippleTex.offset.y = Math.sin(elapsedSec * 0.35) * 0.04;
      }
      militaryBaseBuild.controller.update(dt, elapsedSec, windStrength, effectsPool);
    },
    resetWorld: () => {
      worldPhysics.reset();
      militaryBaseBuild.controller.reset();
      restoreAllBuildingFacades();
      stampCorpseDecals();
      twinX.forEach((cx, ti) => {
        const top = towerTopGroups[ti];
        if (top) {
          top.position.set(cx, 15.6, twinZ);
          top.rotation.set(0, 0, 0);
        }
      });
    },
    dispose: () => {
      worldPhysics.dispose();
      militaryBaseBuild.controller.dispose();
      villageBuild.dispose();
      for (const disposeFn of extraDisposers) disposeFn();
      for (const g of geometries) g.dispose();
      for (const m of materials) m.dispose();
      for (const t of textures) t.dispose();
    }
  };
}
