import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { TankMeshParts } from './TankModel';

export interface Btr80MeshParts extends TankMeshParts {
  /** Local positions on the upper rear/side hull where desant infantry sit */
  riderSeats: THREE.Vector3[];
  setSteerAngle: (steerRad: number) => void;
}

/**
 * Generates an authentic 3-tone Russian military camo texture matching the BTR-80A photo:
 * warm khaki-sand base (#8c8767), forest olive patches (#505b38), and charcoal accents (#282c24).
 */
function createBtr80aCamoPbr(): {
  map: THREE.CanvasTexture | null;
  bumpMap: THREE.CanvasTexture | null;
} {
  if (typeof document === 'undefined') return { map: null, bumpMap: null };
  const s = 512;
  const canvas = document.createElement('canvas');
  canvas.width = s;
  canvas.height = s;
  const ctx = canvas.getContext('2d');
  const bumpCanvas = document.createElement('canvas');
  bumpCanvas.width = s;
  bumpCanvas.height = s;
  const bCtx = bumpCanvas.getContext('2d');
  if (!ctx || !bCtx) return { map: null, bumpMap: null };

  ctx.fillStyle = '#8b8565';
  ctx.fillRect(0, 0, s, s);

  const drawOrganicPatch = (pts: ReadonlyArray<[number, number]>, color: string) => {
    ctx.fillStyle = color;
    ctx.beginPath();
    ctx.moveTo(pts[0][0] * 2, pts[0][1] * 2);
    for (let i = 1; i < pts.length; i++) {
      ctx.lineTo(pts[i][0] * 2, pts[i][1] * 2);
    }
    ctx.closePath();
    ctx.fill();
  };

  drawOrganicPatch(
    [
      [10, 14],
      [78, 8],
      [104, 52],
      [82, 92],
      [28, 78],
      [4, 42]
    ],
    '#525d3a'
  );
  drawOrganicPatch(
    [
      [138, 20],
      [218, 12],
      [248, 54],
      [230, 112],
      [164, 96],
      [142, 62]
    ],
    '#55603c'
  );
  drawOrganicPatch(
    [
      [20, 142],
      [96, 128],
      [124, 178],
      [94, 232],
      [34, 218],
      [12, 184]
    ],
    '#4c5736'
  );
  drawOrganicPatch(
    [
      [152, 150],
      [234, 138],
      [252, 194],
      [218, 242],
      [158, 224],
      [136, 186]
    ],
    '#525d3a'
  );
  drawOrganicPatch(
    [
      [62, 6],
      [112, 18],
      [136, 76],
      [98, 96],
      [72, 54]
    ],
    '#272b23'
  );
  drawOrganicPatch(
    [
      [182, 76],
      [242, 92],
      [224, 148],
      [172, 136],
      [162, 102]
    ],
    '#292d25'
  );
  drawOrganicPatch(
    [
      [8, 102],
      [68, 98],
      [84, 148],
      [36, 162],
      [4, 136]
    ],
    '#252921'
  );
  drawOrganicPatch(
    [
      [104, 182],
      [166, 174],
      [184, 232],
      [132, 246],
      [98, 214]
    ],
    '#272b23'
  );

  bCtx.fillStyle = '#848484';
  bCtx.fillRect(0, 0, s, s);

  ctx.strokeStyle = 'rgba(20, 22, 16, 0.38)';
  ctx.lineWidth = 2;
  bCtx.strokeStyle = '#323232';
  bCtx.lineWidth = 3;
  for (let p = 0; p < s; p += 128) {
    ctx.beginPath();
    ctx.moveTo(0, p);
    ctx.lineTo(s, p);
    ctx.stroke();
    ctx.beginPath();
    ctx.moveTo(p, 0);
    ctx.lineTo(p, s);
    ctx.stroke();
    bCtx.beginPath();
    bCtx.moveTo(0, p);
    bCtx.lineTo(s, p);
    bCtx.stroke();
    bCtx.beginPath();
    bCtx.moveTo(p, 0);
    bCtx.lineTo(p, s);
    bCtx.stroke();
  }

  for (let i = 0; i < 1600; i++) {
    const px = (i * 139) % s;
    const py = (i * 263) % s;
    ctx.fillStyle = i % 3 === 0 ? 'rgba(218, 212, 188, 0.14)' : 'rgba(24, 26, 20, 0.14)';
    ctx.fillRect(px, py, 2, 2);
    bCtx.fillStyle = i % 2 === 0 ? '#9e9e9e' : '#686868';
    bCtx.fillRect(px, py, 2, 2);
  }

  const map = new THREE.CanvasTexture(canvas);
  map.wrapS = THREE.RepeatWrapping;
  map.wrapT = THREE.RepeatWrapping;
  map.magFilter = THREE.LinearFilter;
  map.minFilter = THREE.LinearMipmapLinearFilter;
  map.colorSpace = THREE.SRGBColorSpace;

  const bumpMap = new THREE.CanvasTexture(bumpCanvas);
  bumpMap.wrapS = THREE.RepeatWrapping;
  bumpMap.wrapT = THREE.RepeatWrapping;
  bumpMap.colorSpace = THREE.NoColorSpace;
  return { map, bumpMap };
}

/**
 * Creates a crisp transparent tactical stencil decal ("300") matching the white bort number on the flank.
 */
function createBortNumberTexture(numberText = '300'): THREE.CanvasTexture | null {
  if (typeof document === 'undefined') return null;
  const canvas = document.createElement('canvas');
  canvas.width = 128;
  canvas.height = 64;
  const ctx = canvas.getContext('2d');
  if (!ctx) return null;

  ctx.clearRect(0, 0, 128, 64);
  ctx.font = 'bold 46px Impact, Arial Narrow, sans-serif';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.lineWidth = 4;
  ctx.strokeStyle = 'rgba(20, 22, 18, 0.72)';
  ctx.strokeText(numberText, 64, 34);
  ctx.fillStyle = '#f3f4ee';
  ctx.fillText(numberText, 64, 34);

  const tex = new THREE.CanvasTexture(canvas);
  tex.magFilter = THREE.LinearFilter;
  tex.minFilter = THREE.LinearMipmapLinearFilter;
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

class BtrBatchCollector {
  private readonly buckets = new Map<THREE.Material, THREE.BufferGeometry[]>();
  private readonly tmpMatrix = new THREE.Matrix4();
  private readonly tmpQuat = new THREE.Quaternion();
  private readonly tmpEuler = new THREE.Euler();
  private readonly tmpPos = new THREE.Vector3();
  private readonly tmpScale = new THREE.Vector3(1, 1, 1);

  public add(
    geo: THREE.BufferGeometry,
    mat: THREE.Material,
    px: number,
    py: number,
    pz: number,
    rx = 0,
    ry = 0,
    rz = 0
  ): void {
    const g = geo.index ? geo.toNonIndexed() : geo.clone();
    this.tmpPos.set(px, py, pz);
    this.tmpEuler.set(rx, ry, rz);
    this.tmpQuat.setFromEuler(this.tmpEuler);
    this.tmpMatrix.compose(this.tmpPos, this.tmpQuat, this.tmpScale);
    g.applyMatrix4(this.tmpMatrix);

    let list = this.buckets.get(mat);
    if (!list) {
      list = [];
      this.buckets.set(mat, list);
    }
    list.push(g);
  }

  public flushInto(
    parent: THREE.Group,
    trackGeo: <T extends THREE.BufferGeometry>(g: T) => T,
    castShadowMats?: Set<THREE.Material>,
    receiveShadowMats?: Set<THREE.Material>
  ): void {
    for (const [mat, parts] of this.buckets.entries()) {
      const merged = mergeGeometries(parts, false);
      for (const p of parts) p.dispose();
      if (!merged) continue;
      trackGeo(merged);
      const mesh = new THREE.Mesh(merged, mat);
      if (castShadowMats?.has(mat)) mesh.castShadow = true;
      if (receiveShadowMats?.has(mat)) mesh.receiveShadow = true;
      parent.add(mesh);
    }
    this.buckets.clear();
  }
}

/**
 * Builds a high-detail Russian BTR-80A 8x8 IFV matching the user's reference photo:
 * - Boat-shaped faceted amphibious bow with trim vane, tow cable & brush-guarded headlights
 * - Sloped multi-faceted hull flanks with twin troop doors, firing ports, muffler & white "300" bort number
 * - Angular BPPU-1 overhead turret with long 30mm 2A72 autocannon, barrel brace, perforated muzzle brake,
 *   coaxial 7.62mm PKT, IR searchlight, rear ammo bustle, grab rail, and 6 Tucha smoke launchers
 * - 8x8 heavy lugged off-road tires (front 4 steerable, all 8 rotating)
 */
export function buildProceduralBtr80Model(): Btr80MeshParts {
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

  const { map: camoTex, bumpMap: camoBump } = createBtr80aCamoPbr();
  if (camoTex) textures.push(camoTex);
  if (camoBump) textures.push(camoBump);
  const bortTex = createBortNumberTexture('300');
  if (bortTex) textures.push(bortTex);

  const armorCamoMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: camoTex ? 0xffffff : 0x747656,
      map: camoTex ?? null,
      bumpMap: camoBump ?? null,
      bumpScale: 0.014,
      roughness: 0.66,
      metalness: 0.22
    })
  );
  const armorOliveMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0x525d3a,
      bumpMap: camoBump ?? null,
      bumpScale: 0.01,
      roughness: 0.68,
      metalness: 0.2
    })
  );
  const armorDarkMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x2c3224, roughness: 0.66, metalness: 0.26 })
  );
  const seamDarkMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x1b1e18, roughness: 0.74, metalness: 0.28 })
  );
  const gunMetalMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x202427, roughness: 0.36, metalness: 0.72 })
  );
  const tireMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x181a1c, roughness: 0.9, metalness: 0.05 })
  );
  const treadLugMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x232629, roughness: 0.92, metalness: 0.05 })
  );
  const woodToolMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x6a5036, roughness: 0.85, metalness: 0.04 })
  );
  const glassVisorMat = trackMat(
    new THREE.MeshStandardMaterial({ color: 0x162934, roughness: 0.18, metalness: 0.7 })
  );

  const headlightMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0xfff5c0,
      emissive: 0xffd54f,
      emissiveIntensity: 1.05,
      roughness: 0.2
    })
  );
  const taillightMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0xef5350,
      emissive: 0xc62828,
      emissiveIntensity: 0.9,
      roughness: 0.3
    })
  );
  const bortMat = trackMat(
    new THREE.MeshBasicMaterial({
      map: bortTex ?? null,
      transparent: true,
      depthWrite: false
    })
  );

  const shadowCastMats = new Set<THREE.Material>([
    armorCamoMat,
    armorOliveMat,
    armorDarkMat,
    gunMetalMat
  ]);
  const shadowRecvMats = new Set<THREE.Material>([armorCamoMat, armorOliveMat, armorDarkMat]);

  const root = new THREE.Group();
  const suspensionGroup = new THREE.Group();
  root.add(suspensionGroup);
  const hullGroup = new THREE.Group();
  suspensionGroup.add(hullGroup);

  const hullBatch = new BtrBatchCollector();
  const tmpGeos: THREE.BufferGeometry[] = [];
  const tempGeo = <T extends THREE.BufferGeometry>(g: T): T => {
    tmpGeos.push(g);
    return g;
  };

  // 1. Extruded faceted side-profile boat hull (gives true pointed amphibious bow & tapered stern!)
  const hullProfile = new THREE.Shape();
  // Coordinates in (x = forward -Z->+Z in shape before rotation, y = vertical height)
  // Shape X maps along Z after rotateY(Math.PI * 0.5)
  hullProfile.moveTo(-3.34, 1.02); // Sharp amphibious prow tip
  hullProfile.lineTo(-1.88, 1.56); // Upper nose glacis to cockpit brow
  hullProfile.lineTo(-1.35, 1.66); // Turret deck collar
  hullProfile.lineTo(2.42, 1.66); // Flat roof deck to engine bay
  hullProfile.lineTo(3.04, 1.38); // Sloped stern top
  hullProfile.lineTo(3.08, 0.88); // Vertical waterjet transom
  hullProfile.lineTo(2.48, 0.54); // Rear belly step
  hullProfile.lineTo(-2.32, 0.54); // Flat bottom keel
  hullProfile.closePath();

  const coreHullGeo = tempGeo(
    new THREE.ExtrudeGeometry(hullProfile, {
      depth: 2.16,
      bevelEnabled: true,
      bevelSegments: 1,
      bevelSize: 0.08,
      bevelThickness: 0.08
    })
  );
  // Center extrusion in Z before rotating into -Z..+Z vehicle space
  coreHullGeo.translate(0, 0, -1.08);
  coreHullGeo.rotateY(-Math.PI * 0.5);
  hullBatch.add(coreHullGeo, armorCamoMat, 0, 0, 0);

  // Sloped upper cheek armor & wide side sponsons above the 4x2 wheels
  const cheekGeo = tempGeo(new THREE.BoxGeometry(0.36, 0.52, 4.75));
  hullBatch.add(cheekGeo, armorCamoMat, -1.16, 1.38, 0.28, 0, 0, -0.44);
  hullBatch.add(cheekGeo, armorCamoMat, 1.16, 1.38, 0.28, 0, 0, 0.44);

  // Lower sloped hull flank plates curving inward toward belly
  const lowerFlankGeo = tempGeo(new THREE.BoxGeometry(0.3, 0.44, 4.8));
  hullBatch.add(lowerFlankGeo, armorOliveMat, -1.14, 0.96, 0.26, 0, 0, 0.34);
  hullBatch.add(lowerFlankGeo, armorOliveMat, 1.14, 0.96, 0.26, 0, 0, -0.34);

  // Horizontal fender ledge & 4 wheel-arch brow shields on each side
  const fenderBarGeo = tempGeo(new THREE.BoxGeometry(0.34, 0.09, 5.15));
  hullBatch.add(fenderBarGeo, armorDarkMat, -1.24, 1.1, 0.1);
  hullBatch.add(fenderBarGeo, armorDarkMat, 1.24, 1.1, 0.1);

  const archBrowGeo = tempGeo(new THREE.BoxGeometry(0.36, 0.12, 0.96));
  const archZ = [-2.05, -0.82, 0.72, 1.98];
  for (const sx of [-1.25, 1.25]) {
    for (const az of archZ) {
      hullBatch.add(archBrowGeo, armorOliveMat, sx, 1.07, az);
    }
  }

  // Front wave-deflector trim vane + twin bow bumper blocks + tow shackles
  hullBatch.add(tempGeo(new THREE.BoxGeometry(2.04, 0.1, 0.46)), armorOliveMat, 0, 1.14, -3.12, 0.28);
  const bumperPadGeo = tempGeo(new THREE.BoxGeometry(0.18, 0.24, 0.22));
  for (const sx of [-0.66, 0.66]) {
    hullBatch.add(bumperPadGeo, armorDarkMat, sx, 1.04, -3.32);
  }

  // Driver & Commander armored windshield visors + wipers + center hatch
  const visorFrameGeo = tempGeo(new THREE.BoxGeometry(0.62, 0.28, 0.12));
  const visorGlassGeo = tempGeo(new THREE.BoxGeometry(0.46, 0.11, 0.06));
  for (const sx of [-0.56, 0.56]) {
    hullBatch.add(visorFrameGeo, armorOliveMat, sx, 1.51, -1.94, -0.32);
    hullBatch.add(visorGlassGeo, glassVisorMat, sx, 1.52, -1.99, -0.32);
  }

  // Brush-guarded headlights + right-hand folded rearview mirror on tubular arm (prominent in BTR-80A photo)
  const hlPodGeo = tempGeo(new THREE.BoxGeometry(0.22, 0.2, 0.22));
  const hlLensGeo = tempGeo(new THREE.CylinderGeometry(0.085, 0.085, 0.06, 10));
  hlLensGeo.rotateX(Math.PI * 0.5);
  const hlGuardTop = tempGeo(new THREE.BoxGeometry(0.26, 0.03, 0.26));
  const hlGuardSide = tempGeo(new THREE.BoxGeometry(0.03, 0.24, 0.24));
  for (const sx of [-1.02, 1.02]) {
    hullBatch.add(hlPodGeo, armorDarkMat, sx, 1.24, -2.72);
    hullBatch.add(hlLensGeo, headlightMat, sx, 1.24, -2.84);
    hullBatch.add(hlGuardTop, gunMetalMat, sx, 1.36, -2.76);
    hullBatch.add(hlGuardSide, gunMetalMat, sx - 0.12, 1.24, -2.76);
    hullBatch.add(hlGuardSide, gunMetalMat, sx + 0.12, 1.24, -2.76);
  }
  // Tall right-side wing mirror (as seen in BTR-80A photo!)
  hullBatch.add(tempGeo(new THREE.CylinderGeometry(0.02, 0.02, 0.52, 6)), gunMetalMat, 1.18, 1.66, -2.28);
  hullBatch.add(tempGeo(new THREE.BoxGeometry(0.14, 0.24, 0.07)), armorDarkMat, 1.24, 1.88, -2.28, 0, -0.22);

  // Side tow cable pinned along flank (visible on BTR-80A photo) + firing ports + twin split troop doors
  const cableGeo = tempGeo(new THREE.CylinderGeometry(0.026, 0.026, 2.35, 6));
  cableGeo.rotateX(Math.PI * 0.5);
  const loopGeo = tempGeo(new THREE.TorusGeometry(0.09, 0.022, 6, 10));
  loopGeo.rotateY(Math.PI * 0.5);
  const doorGeo = tempGeo(new THREE.BoxGeometry(0.08, 0.44, 0.62));
  const doorUpperGeo = tempGeo(new THREE.BoxGeometry(0.09, 0.34, 0.52));
  const portGeo = tempGeo(new THREE.BoxGeometry(0.1, 0.15, 0.24));
  const stowageBoxGeo = tempGeo(new THREE.BoxGeometry(0.22, 0.3, 0.64));

  for (const sx of [-1.29, 1.29]) {
    const sign = Math.sign(sx);
    // Tow cable + eye loop
    hullBatch.add(cableGeo, gunMetalMat, sx + sign * 0.05, 1.18, -1.05);
    hullBatch.add(loopGeo, gunMetalMat, sx + sign * 0.06, 1.18, -2.22);
    // Split troop side door between axles 2 and 3
    hullBatch.add(doorGeo, armorOliveMat, sx, 1.14, -0.06);
    hullBatch.add(doorUpperGeo, armorCamoMat, sx - sign * 0.08, 1.46, -0.06, 0, 0, sign * 0.38);
    // Firing ports along sloped flank
    for (const pz of [-1.18, 0.56, 1.28]) {
      hullBatch.add(portGeo, seamDarkMat, sx - sign * 0.08, 1.44, pz, 0, 0, sign * 0.4);
    }
    // Rear flank stowage box (ahead of bort number "300")
    hullBatch.add(stowageBoxGeo, armorOliveMat, sx + sign * 0.04, 1.38, 2.18);
  }

  // Long armored exhaust muffler pipe on right flank + unditching timber beam
  const mufflerGeo = tempGeo(new THREE.CylinderGeometry(0.085, 0.085, 1.68, 8));
  mufflerGeo.rotateX(Math.PI * 0.5);
  hullBatch.add(mufflerGeo, armorDarkMat, 1.22, 1.56, 1.82);
  const beamGeo = tempGeo(new THREE.CylinderGeometry(0.11, 0.11, 1.72, 8));
  beamGeo.rotateX(Math.PI * 0.5);
  hullBatch.add(beamGeo, woodToolMat, -1.14, 1.68, 1.72);

  // Engine deck intake grilles, louvers, rear waterjet shroud & taillights
  const louverGeo = tempGeo(new THREE.BoxGeometry(1.64, 0.06, 0.15));
  for (let i = 0; i < 6; i++) {
    hullBatch.add(louverGeo, seamDarkMat, 0, 1.7, 0.92 + i * 0.25);
  }
  hullBatch.add(tempGeo(new THREE.BoxGeometry(0.92, 0.38, 0.2)), armorDarkMat, 0, 0.96, 3.05);
  const tailGeo = tempGeo(new THREE.BoxGeometry(0.22, 0.12, 0.08));
  for (const sx of [-0.92, 0.92]) {
    hullBatch.add(tailGeo, taillightMat, sx, 1.22, 3.06);
  }

  // Tall whip radio antenna on left rear hull deck (matching photo)
  hullBatch.add(tempGeo(new THREE.CylinderGeometry(0.055, 0.075, 0.16, 6)), gunMetalMat, -0.86, 1.74, 0.52);
  hullBatch.add(tempGeo(new THREE.CylinderGeometry(0.015, 0.025, 2.05, 5)), gunMetalMat, -0.86, 2.8, 0.52);

  hullBatch.flushInto(hullGroup, trackGeo, shadowCastMats, shadowRecvMats);

  // White tactical bort number "300" planes on left & right hull flanks
  const bortGeo = trackGeo(new THREE.PlaneGeometry(0.88, 0.44));
  const bortLeft = new THREE.Mesh(bortGeo, bortMat);
  bortLeft.position.set(-1.35, 1.32, 1.48);
  bortLeft.rotation.y = -Math.PI * 0.5;
  bortLeft.rotation.x = 0.08;
  const bortRight = new THREE.Mesh(bortGeo, bortMat);
  bortRight.position.set(1.35, 1.32, 1.48);
  bortRight.rotation.y = Math.PI * 0.5;
  bortRight.rotation.x = 0.08;
  hullGroup.add(bortLeft, bortRight);

  // 2. 8x8 Instanced Knobby Off-Road Tires + Deep Lugged Tread Rings + Olive CTIS Hubs
  const wheelGeo = trackGeo(new THREE.CylinderGeometry(0.51, 0.51, 0.38, 16));
  wheelGeo.rotateZ(Math.PI * 0.5);
  const rimGeo = trackGeo(new THREE.CylinderGeometry(0.28, 0.28, 0.41, 10));
  rimGeo.rotateZ(Math.PI * 0.5);
  const hubCapGeo = trackGeo(new THREE.CylinderGeometry(0.11, 0.13, 0.45, 8));
  hubCapGeo.rotateZ(Math.PI * 0.5);

  interface BtrWheelMeta {
    x: number;
    y: number;
    z: number;
    steerable: boolean;
  }
  const wheelMetas: BtrWheelMeta[] = [];
  for (const sideX of [-1.25, 1.25]) {
    archZ.forEach((wz, idx) => {
      wheelMetas.push({ x: sideX, y: 0.51, z: wz, steerable: idx < 2 });
    });
  }

  // Merge tread lugs around a single wheel geometry so lugs visibly spin with wheels
  const lugParts: THREE.BufferGeometry[] = [];
  const baseLug = tempGeo(new THREE.BoxGeometry(0.4, 0.075, 0.1));
  const lugM = new THREE.Matrix4();
  const lugQ = new THREE.Quaternion();
  const lugE = new THREE.Euler();
  const lugP = new THREE.Vector3();
  const lugS = new THREE.Vector3(1, 1, 1);
  const lugCount = 14;
  for (let l = 0; l < lugCount; l++) {
    const a = (l / lugCount) * Math.PI * 2;
    const lg = baseLug.clone();
    lugP.set(0, Math.cos(a) * 0.505, Math.sin(a) * 0.505);
    lugE.set(a, 0, 0);
    lugQ.setFromEuler(lugE);
    lugM.compose(lugP, lugQ, lugS);
    lg.applyMatrix4(lugM);
    lugParts.push(lg);
  }
  const mergedLugGeo = trackGeo(mergeGeometries(lugParts, false) ?? wheelGeo.clone());
  for (const lp of lugParts) lp.dispose();

  const wheelInst = new THREE.InstancedMesh(wheelGeo, tireMat, wheelMetas.length);
  const lugInst = new THREE.InstancedMesh(mergedLugGeo, treadLugMat, wheelMetas.length);
  const rimInst = new THREE.InstancedMesh(rimGeo, armorOliveMat, wheelMetas.length);
  const hubInst = new THREE.InstancedMesh(hubCapGeo, armorDarkMat, wheelMetas.length);
  for (const im of [wheelInst, lugInst, rimInst, hubInst]) {
    im.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    im.frustumCulled = false;
    im.castShadow = true;
    im.receiveShadow = true;
  }
  hullGroup.add(wheelInst, lugInst, rimInst, hubInst);

  let currentSteerAngle = 0;
  let lastWheelPhase = 0;
  const wheelObj = new THREE.Object3D();

  const applyWheelTransforms = (spinPhase: number, steerRad: number): void => {
    for (let i = 0; i < wheelMetas.length; i++) {
      const wm = wheelMetas[i];
      const yaw = wm.steerable ? steerRad : 0;
      wheelObj.position.set(wm.x, wm.y, wm.z);
      wheelObj.rotation.set(-spinPhase * 2.1, yaw, 0, 'YXZ');
      wheelObj.scale.set(1, 1, 1);
      wheelObj.updateMatrix();
      wheelInst.setMatrixAt(i, wheelObj.matrix);
      lugInst.setMatrixAt(i, wheelObj.matrix);
      rimInst.setMatrixAt(i, wheelObj.matrix);
      hubInst.setMatrixAt(i, wheelObj.matrix);
    }
    wheelInst.instanceMatrix.needsUpdate = true;
    lugInst.instanceMatrix.needsUpdate = true;
    rimInst.instanceMatrix.needsUpdate = true;
    hubInst.instanceMatrix.needsUpdate = true;
  };
  applyWheelTransforms(0, 0);

  const updateTracks = (leftPhase: number, rightPhase: number): void => {
    lastWheelPhase = (leftPhase + rightPhase) * 0.5;
    applyWheelTransforms(lastWheelPhase, currentSteerAngle);
  };

  const setSteerAngle = (steerRad: number): void => {
    const clamped = THREE.MathUtils.clamp(steerRad, -0.36, 0.36);
    if (Math.abs(clamped - currentSteerAngle) > 0.004) {
      currentSteerAngle = clamped;
      applyWheelTransforms(lastWheelPhase, currentSteerAngle);
    }
  };

  // 3. Authentic BPPU-1 Overhead Angular Turret (BTR-80A signature from reference!)
  const turretPivot = new THREE.Group();
  turretPivot.position.set(0, 1.66, -0.78);
  suspensionGroup.add(turretPivot);

  const turretBatch = new BtrBatchCollector();
  // Base turret ring & low chamfered conical pedestal
  turretBatch.add(tempGeo(new THREE.CylinderGeometry(0.68, 0.78, 0.14, 14)), seamDarkMat, 0, 0.06, 0);
  turretBatch.add(tempGeo(new THREE.CylinderGeometry(0.52, 0.73, 0.34, 10)), armorCamoMat, 0, 0.28, 0);
  // Overhead central gun-mount spine
  turretBatch.add(tempGeo(new THREE.BoxGeometry(0.52, 0.28, 0.76)), armorOliveMat, 0, 0.52, -0.02);
  // Angular rear 30mm ammunition bustle / feed magazine jutting back (exact silhouette from photo)
  turretBatch.add(tempGeo(new THREE.BoxGeometry(0.58, 0.34, 0.56)), armorCamoMat, 0, 0.58, 0.54, 0.14);
  turretBatch.add(tempGeo(new THREE.BoxGeometry(0.5, 0.18, 0.26)), armorDarkMat, 0, 0.54, 0.84, -0.25);

  // Prominent cylindrical OU-3GA2 IR searchlight on upper-left mount & periscope sight on front-right
  const searchlightBody = tempGeo(new THREE.CylinderGeometry(0.14, 0.14, 0.22, 12));
  searchlightBody.rotateX(Math.PI * 0.5);
  turretBatch.add(searchlightBody, armorDarkMat, -0.24, 0.72, -0.26, 0.1);
  const searchlightLens = tempGeo(new THREE.CylinderGeometry(0.11, 0.11, 0.04, 12));
  searchlightLens.rotateX(Math.PI * 0.5);
  turretBatch.add(searchlightLens, glassVisorMat, -0.24, 0.73, -0.37, 0.1);

  turretBatch.add(tempGeo(new THREE.BoxGeometry(0.24, 0.22, 0.3)), armorOliveMat, 0.38, 0.48, -0.24);
  turretBatch.add(tempGeo(new THREE.BoxGeometry(0.16, 0.1, 0.06)), glassVisorMat, 0.38, 0.48, -0.39);

  // Tubular black grab-rail loop behind turret (distinctive feature in BTR-80A photo!)
  const railSide = tempGeo(new THREE.CylinderGeometry(0.022, 0.022, 0.46, 6));
  const railTop = tempGeo(new THREE.CylinderGeometry(0.022, 0.022, 0.96, 6));
  railTop.rotateZ(Math.PI * 0.5);
  turretBatch.add(railSide, gunMetalMat, -0.48, 0.36, 0.62, 0.2);
  turretBatch.add(railSide, gunMetalMat, 0.48, 0.36, 0.62, 0.2);
  turretBatch.add(railTop, gunMetalMat, 0, 0.56, 0.7);

  // 3x2 Tucha 81mm smoke grenade launchers on left/right turret cheeks
  const smokeTubeGeo = tempGeo(new THREE.CylinderGeometry(0.042, 0.042, 0.26, 6));
  for (const sx of [-0.56, 0.56]) {
    for (let k = 0; k < 3; k++) {
      turretBatch.add(
        smokeTubeGeo,
        gunMetalMat,
        sx,
        0.28 + k * 0.045,
        0.12 + k * 0.11,
        Math.PI * 0.34,
        0,
        Math.sign(sx) * -0.42
      );
    }
  }
  turretBatch.flushInto(turretPivot, trackGeo, shadowCastMats, shadowRecvMats);

  // 4. Long 30mm 2A72 Autocannon + Barrel Brace + Perforated Muzzle Brake + Coaxial 7.62mm PKT
  const barrelPivot = new THREE.Group();
  barrelPivot.position.set(0, 0.54, -0.38);
  turretPivot.add(barrelPivot);

  const barrelBatch = new BtrBatchCollector();
  // Forward armored gun cradle / receiver housing
  barrelBatch.add(tempGeo(new THREE.BoxGeometry(0.32, 0.24, 0.48)), armorDarkMat, 0, 0, -0.14);

  // Long slim 30mm 2A72 barrel (~2.45m ahead of cradle, reaching well past prow)
  const barrelJacket = tempGeo(new THREE.CylinderGeometry(0.058, 0.068, 0.65, 10));
  barrelJacket.rotateX(Math.PI * 0.5);
  barrelBatch.add(barrelJacket, gunMetalMat, -0.04, 0.02, -0.62);

  const barrelTube = tempGeo(new THREE.CylinderGeometry(0.032, 0.04, 1.98, 10));
  barrelTube.rotateX(Math.PI * 0.5);
  barrelBatch.add(barrelTube, gunMetalMat, -0.04, 0.02, -1.78);

  // Characteristic BTR-80A barrel stiffening brace / return guide rod underneath 30mm barrel
  const guideRod = tempGeo(new THREE.CylinderGeometry(0.018, 0.018, 1.12, 6));
  guideRod.rotateX(Math.PI * 0.5);
  barrelBatch.add(guideRod, gunMetalMat, -0.04, -0.065, -0.96);
  const clampCollar = tempGeo(new THREE.BoxGeometry(0.09, 0.14, 0.08));
  barrelBatch.add(clampCollar, gunMetalMat, -0.04, -0.02, -1.48);

  // Dual-baffle / perforated 30mm muzzle brake
  const muzzleBrake = tempGeo(new THREE.BoxGeometry(0.095, 0.095, 0.22));
  barrelBatch.add(muzzleBrake, gunMetalMat, -0.04, 0.02, -2.84);

  // Coaxial 7.62mm PKT barrel right next to 2A72
  const pktBarrel = tempGeo(new THREE.CylinderGeometry(0.02, 0.024, 0.78, 6));
  pktBarrel.rotateX(Math.PI * 0.5);
  barrelBatch.add(pktBarrel, gunMetalMat, 0.12, -0.02, -0.68);

  barrelBatch.flushInto(barrelPivot, trackGeo, shadowCastMats);

  for (const g of tmpGeos) g.dispose();

  const muzzleTip = new THREE.Object3D();
  muzzleTip.position.set(-0.04, 0.02, -3.0);
  barrelPivot.add(muzzleTip);

  const mgMuzzleTip = new THREE.Object3D();
  mgMuzzleTip.position.set(0.12, 0.52, -1.55);
  turretPivot.add(mgMuzzleTip);

  // 4 armor-top desant rider seats along rear roof deck edges
  const riderSeats = [
    new THREE.Vector3(-0.76, 1.74, 0.42),
    new THREE.Vector3(0.76, 1.74, 0.42),
    new THREE.Vector3(-0.76, 1.74, 1.48),
    new THREE.Vector3(0.76, 1.74, 1.48)
  ];

  return {
    root,
    suspensionGroup,
    hullGroup,
    turretPivot,
    barrelPivot,
    muzzleTip,
    mgMuzzleTip,
    leftWheels: [],
    rightWheels: [],
    riderSeats,
    setSteerAngle,
    updateTracks,
    setDamageFlash: (flashing: boolean) => {
      armorCamoMat.emissive.setHex(flashing ? 0x7f1d1d : 0x000000);
      armorOliveMat.emissive.setHex(flashing ? 0x5f1212 : 0x000000);
    },
    setWetSurface: (wetness: number) => {
      const r = THREE.MathUtils.lerp(0.66, 0.3, wetness);
      armorCamoMat.roughness = r;
      armorOliveMat.roughness = r + 0.02;
      armorDarkMat.roughness = r + 0.03;
      tireMat.roughness = THREE.MathUtils.lerp(0.9, 0.46, wetness);
    },
    disposables: { geometries, materials, textures }
  };
}
