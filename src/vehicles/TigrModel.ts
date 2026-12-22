import * as THREE from 'three';

export type TigrVariant = 'gun_support' | 'commander_comms';

export interface ProceduralTigrModel {
  root: THREE.Group;
  suspensionGroup: THREE.Group;
  turretPivot: THREE.Group | null;
  mgMuzzleTip: THREE.Object3D | null;
  exhaustTip: THREE.Object3D;
  setWheelPhase: (phaseRad: number, steerRad?: number) => void;
  setSuspensionTilt: (pitchRad: number, rollRad: number, heaveY: number) => void;
  setAntennaSway: (elapsedSec: number, speedMps: number, windStrength: number) => void;
  dispose: () => void;
}

/**
 * Generates crisp pixel-digital olive/khaki military camouflage with road grime along lower skirts,
 * matching the GAZ-2330 "Тигр" diorama aesthetic.
 */
function createTigrCamoTexture(): THREE.CanvasTexture | null {
  if (typeof document === 'undefined') return null;
  const canvas = document.createElement('canvas');
  canvas.width = 256;
  canvas.height = 256;
  const ctx = canvas.getContext('2d');
  if (!ctx) return null;

  ctx.fillStyle = '#53603b';
  ctx.fillRect(0, 0, 256, 256);

  const cell = 8;
  const palette = ['#424d2f', '#5d6943', '#313922', '#6a7048', '#4b5535'];
  for (let y = 0; y < 256; y += cell) {
    for (let x = 0; x < 256; x += cell) {
      const h = Math.abs((x * 73 + y * 139 + ((x * y) >> 3)) % 19);
      if (h < 11) {
        ctx.fillStyle = palette[h % palette.length];
        const bw = h % 3 === 0 ? cell * 2 : cell;
        const bh = h % 4 === 0 ? cell * 2 : cell;
        ctx.fillRect(x, y, bw, bh);
      }
    }
  }

  // Subtle metallic micro-grain and edge grime
  for (let i = 0; i < 1600; i++) {
    ctx.fillStyle = i % 2 === 0 ? 'rgba(18, 20, 14, 0.14)' : 'rgba(218, 224, 196, 0.06)';
    ctx.fillRect((i * 53) % 256, (i * 97) % 256, 2, 2);
  }

  const tex = new THREE.CanvasTexture(canvas);
  tex.wrapS = THREE.RepeatWrapping;
  tex.wrapT = THREE.RepeatWrapping;
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

/**
 * High-detail procedural GAZ-2330 "Тигр" 4x4 armored utility vehicle:
 * - Accurate armored hull proportions, sloped louvered hood, vertical-slat grille & silver emblem
 * - Heavy steel front winch bumper, tow shackles & wrap-around tubular brush guard ("кенгурятник")
 * - Right A-pillar snorkel, split windshield with wipers, roof spotlight & rear roof cargo basket
 * - Recessed bolted side/rear windows, side mirrors, rear spare tire & rear-right 20L jerrycan
 * - 'gun_support': open circular roof hatch with twin hinged hatch covers, standing helmeted gunner,
 *   angled gun shield, ammo box + brass belt & 12.7mm "Корд" heavy MG
 * - 'commander_comms': tactical radio command pod + twin tall flexible whip antennas
 */
export function buildProceduralTigrModel(variant: TigrVariant): ProceduralTigrModel {
  const root = new THREE.Group();
  const suspensionGroup = new THREE.Group();
  root.add(suspensionGroup);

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

  const camoTex = createTigrCamoTexture();
  if (camoTex) textures.push(camoTex);

  const armorMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: variant === 'commander_comms' ? 0x566440 : 0x5c6943,
      map: camoTex ?? null,
      roughness: 0.74,
      metalness: 0.16
    })
  );
  const armorTrimMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0x3b442b,
      roughness: 0.78,
      metalness: 0.18
    })
  );
  const darkMetalMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0x1e2224,
      roughness: 0.56,
      metalness: 0.54
    })
  );
  const gunMetalMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0x262b2e,
      roughness: 0.42,
      metalness: 0.7
    })
  );
  const tireMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0x17191a,
      roughness: 0.92,
      metalness: 0.05
    })
  );
  const glassMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0x1d2e38,
      roughness: 0.16,
      metalness: 0.42
    })
  );
  const headlightMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0xfff6d2,
      emissive: 0xffd778,
      emissiveIntensity: 1.0,
      roughness: 0.22
    })
  );
  const amberSignalMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0xf59e0b,
      emissive: 0xd97706,
      emissiveIntensity: 0.65,
      roughness: 0.3
    })
  );
  const tailLightMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0xc62828,
      emissive: 0x991212,
      emissiveIntensity: 0.75
    })
  );
  const silverMetalMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0xcfd5da,
      roughness: 0.34,
      metalness: 0.8
    })
  );
  const plateWhiteMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0xe6e8e4,
      roughness: 0.65,
      metalness: 0.08
    })
  );
  const brassMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0xd4a438,
      roughness: 0.35,
      metalness: 0.75
    })
  );
  const uniformMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0x4b5834,
      map: camoTex ?? null,
      roughness: 0.86,
      metalness: 0.05
    })
  );
  const skinMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0xd5ab88,
      roughness: 0.85,
      metalness: 0.02
    })
  );
  const antennaMat = trackMat(
    new THREE.MeshStandardMaterial({
      color: 0x15181a,
      roughness: 0.44,
      metalness: 0.72
    })
  );
  const markerOrangeMat = trackMat(
    new THREE.MeshBasicMaterial({ color: 0xff9800 })
  );

  // Local forward is -Z
  // =========================================================================
  // 1. STEEL LADDER FRAME, SKID PLATE, AXLES & BUMPERS (on suspensionGroup)
  // =========================================================================
  const frame = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(1.74, 0.24, 4.58)), darkMetalMat);
  frame.position.set(0, 0.56, 0.04);
  frame.castShadow = true;
  suspensionGroup.add(frame);

  // Angled front underbody skid plate & tow shackles
  const frontSkid = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(1.36, 0.14, 0.58)), darkMetalMat);
  frontSkid.position.set(0, 0.54, -2.18);
  frontSkid.rotation.x = 0.46;
  suspensionGroup.add(frontSkid);

  const frontBumper = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(2.14, 0.28, 0.32)), darkMetalMat);
  frontBumper.position.set(0, 0.68, -2.42);
  frontBumper.castShadow = true;
  suspensionGroup.add(frontBumper);

  // Front winch roller & tow recovery shackles
  const winchDrum = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.09, 0.09, 0.46, 8)), gunMetalMat);
  winchDrum.rotation.z = Math.PI * 0.5;
  winchDrum.position.set(0, 0.72, -2.57);
  suspensionGroup.add(winchDrum);

  for (const sx of [-1, 1]) {
    const shackle = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.11, 0.14, 0.16)), gunMetalMat);
    shackle.position.set(sx * 0.56, 0.59, -2.56);
    suspensionGroup.add(shackle);

    const fogLight = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.07, 0.07, 0.08, 8)), headlightMat);
    fogLight.rotation.x = Math.PI * 0.5;
    fogLight.position.set(sx * 0.82, 0.68, -2.58);
    suspensionGroup.add(fogLight);
  }

  // Front white license plate + dark mount
  const plateBack = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.54, 0.15, 0.05)), darkMetalMat);
  plateBack.position.set(0, 0.62, -2.59);
  suspensionGroup.add(plateBack);
  const plateFace = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.48, 0.11, 0.02)), plateWhiteMat);
  plateFace.position.set(0, 0.62, -2.615);
  suspensionGroup.add(plateFace);

  // Tubular Brush Guard ("Кенгурятник") wrapping grille & headlights
  const guardTopBar = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.032, 0.032, 1.98, 8)), darkMetalMat);
  guardTopBar.rotation.z = Math.PI * 0.5;
  guardTopBar.position.set(0, 1.18, -2.54);
  suspensionGroup.add(guardTopBar);

  const guardMidBar = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.028, 0.028, 2.08, 8)), darkMetalMat);
  guardMidBar.rotation.z = Math.PI * 0.5;
  guardMidBar.position.set(0, 0.94, -2.56);
  suspensionGroup.add(guardMidBar);

  for (const gx of [-0.98, -0.46, 0.46, 0.98]) {
    const post = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.032, 0.032, 0.54, 8)), darkMetalMat);
    post.position.set(gx, 0.94, -2.55);
    post.rotation.x = 0.08;
    suspensionGroup.add(post);

    const tie = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.05, 0.05, 0.3)), darkMetalMat);
    tie.position.set(gx, 1.15, -2.38);
    suspensionGroup.add(tie);
  }

  // Rear heavy bumper, tail lights & tow hooks
  const rearBumper = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(2.12, 0.28, 0.26)), darkMetalMat);
  rearBumper.position.set(0, 0.66, 2.34);
  rearBumper.castShadow = true;
  suspensionGroup.add(rearBumper);

  // =========================================================================
  // 2. ARMORED BODY, LOUVERED HOOD, RADIATOR GRILLE & WHEEL ARCHES
  // =========================================================================
  const lowerBody = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(2.16, 0.56, 4.38)), armorMat);
  lowerBody.position.set(0, 0.94, 0.02);
  lowerBody.castShadow = true;
  lowerBody.receiveShadow = true;
  suspensionGroup.add(lowerBody);

  // Armored rear cabin shell (roof + crew compartment)
  const mainCab = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(2.14, 0.92, 3.16)), armorMat);
  mainCab.position.set(0, 1.56, 0.64);
  mainCab.castShadow = true;
  mainCab.receiveShadow = true;
  suspensionGroup.add(mainCab);

  // Slight angled upper roof chamfer trim
  const roofTrim = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(2.04, 0.08, 3.04)), armorTrimMat);
  roofTrim.position.set(0, 2.04, 0.64);
  suspensionGroup.add(roofTrim);

  // Broad muscular sloped engine hood + raised power bulge + louver vents
  const hood = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(2.08, 0.34, 1.46)), armorMat);
  hood.position.set(0, 1.25, -1.5);
  hood.rotation.x = 0.09;
  hood.castShadow = true;
  hood.receiveShadow = true;
  suspensionGroup.add(hood);

  const hoodBulge = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(1.18, 0.11, 1.28)), armorMat);
  hoodBulge.position.set(0, 1.42, -1.48);
  hoodBulge.rotation.x = 0.09;
  hoodBulge.castShadow = true;
  suspensionGroup.add(hoodBulge);

  // Stamped hood ribs & recessed louver grilles
  for (const sx of [-1, 1]) {
    const hoodRib = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.16, 0.05, 1.05)), armorTrimMat);
    hoodRib.position.set(sx * 0.44, 1.47, -1.48);
    hoodRib.rotation.x = 0.09;
    suspensionGroup.add(hoodRib);

    // Side fender intake louvers
    for (let v = 0; v < 4; v++) {
      const vent = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.05, 0.12, 0.07)), darkMetalMat);
      vent.position.set(sx * 1.07, 1.2, -1.86 + v * 0.16);
      suspensionGroup.add(vent);
    }
  }

  // Front armored vertical-slatted radiator grille + centered silver GAZ emblem
  const grilleSurrounding = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(1.36, 0.44, 0.12)), darkMetalMat);
  grilleSurrounding.position.set(0, 1.04, -2.23);
  suspensionGroup.add(grilleSurrounding);

  for (let i = -3; i <= 3; i++) {
    const slat = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.055, 0.36, 0.05)), armorTrimMat);
    slat.position.set(i * 0.17, 1.04, -2.28);
    suspensionGroup.add(slat);
  }

  const badge = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.14, 0.16, 0.06)), silverMetalMat);
  badge.position.set(0, 1.05, -2.29);
  suspensionGroup.add(badge);

  // Twin armored nose headlights + outer amber turn indicators + protective rims
  for (const sx of [-1, 1]) {
    const headHousing = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.28, 0.24, 0.1)), darkMetalMat);
    headHousing.position.set(sx * 0.85, 1.04, -2.23);
    suspensionGroup.add(headHousing);

    const headBulb = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.085, 0.085, 0.06, 10)), headlightMat);
    headBulb.rotation.x = Math.PI * 0.5;
    headBulb.position.set(sx * 0.85, 1.04, -2.27);
    suspensionGroup.add(headBulb);

    const cornerSignal = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.09, 0.11, 0.14)), amberSignalMat);
    cornerSignal.position.set(sx * 1.06, 1.02, -2.14);
    suspensionGroup.add(cornerSignal);

    // Rear bumper tail lights
    const tail = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.24, 0.12, 0.07)), tailLightMat);
    tail.position.set(sx * 0.84, 0.72, 2.45);
    suspensionGroup.add(tail);

    const rearAmber = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.12, 0.12, 0.07)), amberSignalMat);
    rearAmber.position.set(sx * 0.64, 0.72, 2.45);
    suspensionGroup.add(rearAmber);

    // Heavy flared wheel arches + hanging mudflaps
    for (const wz of [-1.42, 1.42]) {
      const archTop = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.24, 0.14, 1.18)), darkMetalMat);
      archTop.position.set(sx * 1.12, 1.13, wz);
      suspensionGroup.add(archTop);

      const archFront = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.22, 0.42, 0.16)), darkMetalMat);
      archFront.position.set(sx * 1.11, 0.9, wz - 0.62);
      archFront.rotation.x = 0.35;
      suspensionGroup.add(archFront);

      const archRear = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.22, 0.42, 0.16)), darkMetalMat);
      archRear.position.set(sx * 1.11, 0.9, wz + 0.62);
      archRear.rotation.x = -0.35;
      suspensionGroup.add(archRear);

      const mudflap = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.32, 0.28, 0.05)), tireMat);
      mudflap.position.set(sx * 1.0, 0.44, wz + 0.68);
      mudflap.rotation.x = 0.12;
      suspensionGroup.add(mudflap);
    }

    // Side-view mirrors on tubular brackets
    const mirrorUpperArm = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.22, 0.04, 0.04)), darkMetalMat);
    mirrorUpperArm.position.set(sx * 1.16, 1.66, -0.82);
    suspensionGroup.add(mirrorUpperArm);
    const mirrorLowerArm = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.22, 0.04, 0.04)), darkMetalMat);
    mirrorLowerArm.position.set(sx * 1.16, 1.4, -0.82);
    suspensionGroup.add(mirrorLowerArm);
    const mirrorHead = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.08, 0.3, 0.16)), darkMetalMat);
    mirrorHead.position.set(sx * 1.27, 1.53, -0.82);
    suspensionGroup.add(mirrorHead);

    // Armored side door handles, hinges, bolt-framed recessed windows & troop ports
    const winPositions: ReadonlyArray<[number, number, number]> = [
      [-0.36, 0.36, 0.58],
      [0.64, 0.34, 0.56],
      [1.58, 0.3, 0.46]
    ];
    for (const [wz, wh, wl] of winPositions) {
      const bezel = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.07, wh + 0.08, wl + 0.08)), darkMetalMat);
      bezel.position.set(sx * 1.06, 1.62, wz);
      suspensionGroup.add(bezel);

      const pane = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.08, wh, wl)), glassMat);
      pane.position.set(sx * 1.065, 1.62, wz);
      suspensionGroup.add(pane);
    }

    // Door seam + grab handles
    const frontHandle = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.06, 0.06, 0.18)), darkMetalMat);
    frontHandle.position.set(sx * 1.09, 1.28, -0.1);
    suspensionGroup.add(frontHandle);

    const doorStep = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.18, 0.07, 0.92)), darkMetalMat);
    doorStep.position.set(sx * 1.12, 0.62, -0.25);
    suspensionGroup.add(doorStep);

    // Neutral silver tactical unit number plaque ('304') on lower front door
    const unitTag = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.03, 0.16, 0.32)), plateWhiteMat);
    unitTag.position.set(sx * 1.085, 1.02, -0.44);
    suspensionGroup.add(unitTag);
  }

  // Coiled tow cable / recovery rope on left rear quarter (matches reference)
  const cableLoop = new THREE.Mesh(trackGeo(new THREE.TorusGeometry(0.24, 0.035, 6, 12)), darkMetalMat);
  cableLoop.rotation.y = Math.PI * 0.5;
  cableLoop.position.set(-1.1, 1.28, 1.56);
  suspensionGroup.add(cableLoop);

  // =========================================================================
  // 3. RIGHT A-PILLAR SNORKEL, SPLIT WINDSHIELD + WIPERS & ROOF SEARCHLIGHT
  // =========================================================================
  // Snorkel rising along right windshield pillar (+X)
  const snorkelBase = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.14, 0.16, 0.24)), darkMetalMat);
  snorkelBase.position.set(1.11, 1.28, -1.04);
  suspensionGroup.add(snorkelBase);

  const snorkelTube = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.055, 0.06, 0.72, 8)), darkMetalMat);
  snorkelTube.position.set(1.12, 1.62, -0.94);
  snorkelTube.rotation.x = -0.32;
  suspensionGroup.add(snorkelTube);

  const snorkelHead = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.14, 0.16, 0.2)), darkMetalMat);
  snorkelHead.position.set(1.12, 1.98, -0.78);
  suspensionGroup.add(snorkelHead);

  // Armored sloped split windshield with perimeter bezel & twin wipers
  const windFrame = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(1.94, 0.48, 0.08)), darkMetalMat);
  windFrame.position.set(0, 1.64, -0.92);
  windFrame.rotation.x = -0.36;
  suspensionGroup.add(windFrame);

  for (const sx of [-1, 1]) {
    const pane = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.82, 0.36, 0.09)), glassMat);
    pane.position.set(sx * 0.48, 1.64, -0.925);
    pane.rotation.x = -0.36;
    suspensionGroup.add(pane);

    const wiper = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.03, 0.34, 0.03)), darkMetalMat);
    wiper.position.set(sx * 0.42, 1.62, -0.975);
    wiper.rotation.set(-0.36, 0, -0.52);
    suspensionGroup.add(wiper);
  }
  const centerPillar = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.11, 0.48, 0.11)), armorMat);
  centerPillar.position.set(0, 1.64, -0.92);
  centerPillar.rotation.x = -0.36;
  suspensionGroup.add(centerPillar);

  // Roof-mounted searchlight above windshield divider
  const lampMount = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.18, 0.1, 0.14)), darkMetalMat);
  lampMount.position.set(0, 2.09, -0.76);
  suspensionGroup.add(lampMount);
  const lampFace = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.15, 0.09, 0.05)), headlightMat);
  lampFace.position.set(0, 2.11, -0.83);
  suspensionGroup.add(lampFace);

  // =========================================================================
  // 4. ROOF CARGO BASKET, REAR DOORS, SPARE TIRE & GREEN JERRYCAN
  // =========================================================================
  // Tubular rear roof rack
  const rackBaseZ = 1.44;
  for (const rz of [1.04, 1.84]) {
    const crossBar = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(1.76, 0.05, 0.05)), darkMetalMat);
    crossBar.position.set(0, 2.14, rz);
    suspensionGroup.add(crossBar);
  }
  for (const rx of [-0.86, 0.86]) {
    const sideBar = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.05, 0.12, 0.84)), darkMetalMat);
    sideBar.position.set(rx, 2.12, rackBaseZ);
    suspensionGroup.add(sideBar);
  }

  // Rear split armored doors & square rear windows
  const rearSeam = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.05, 1.15, 0.06)), darkMetalMat);
  rearSeam.position.set(0, 1.38, 2.22);
  suspensionGroup.add(rearSeam);

  for (const sx of [-1, 1]) {
    const rBezel = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.5, 0.38, 0.06)), darkMetalMat);
    rBezel.position.set(sx * 0.46, 1.68, 2.21);
    suspensionGroup.add(rBezel);
    const rGlass = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.4, 0.28, 0.08)), glassMat);
    rGlass.position.set(sx * 0.46, 1.68, 2.21);
    suspensionGroup.add(rGlass);
  }

  // Full-size rugged spare wheel mounted on back-left door
  const spareGroup = new THREE.Group();
  spareGroup.position.set(-0.34, 1.24, 2.38);
  spareGroup.rotation.x = Math.PI * 0.5;
  const spareTire = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.49, 0.49, 0.32, 16)), tireMat);
  spareTire.castShadow = true;
  spareGroup.add(spareTire);
  const spareRim = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.26, 0.26, 0.34, 12)), armorMat);
  spareGroup.add(spareRim);
  const spareHub = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.11, 0.11, 0.37, 8)), darkMetalMat);
  spareGroup.add(spareHub);
  suspensionGroup.add(spareGroup);

  // Rear-right military 20L steel jerrycan in strap bracket
  const jerrycan = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.22, 0.46, 0.32)), armorTrimMat);
  jerrycan.position.set(0.78, 1.06, 2.32);
  jerrycan.castShadow = true;
  suspensionGroup.add(jerrycan);
  const jerryCap = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.035, 0.035, 0.08, 6)), darkMetalMat);
  jerryCap.position.set(0.78, 1.32, 2.38);
  jerryCap.rotation.x = 0.4;
  suspensionGroup.add(jerryCap);

  // Rear-right diesel exhaust tailpipe + emitter tip
  const exhaustPipe = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.048, 0.055, 0.48, 8)), darkMetalMat);
  exhaustPipe.rotation.x = Math.PI * 0.42;
  exhaustPipe.position.set(0.84, 0.46, 2.18);
  suspensionGroup.add(exhaustPipe);

  const exhaustTip = new THREE.Object3D();
  exhaustTip.position.set(0.84, 0.45, 2.44);
  suspensionGroup.add(exhaustTip);

  // =========================================================================
  // 5. VARIANT ROOF TURRET (HATCH COVERS + GUNNER + KORD 12.7MM) OR COMMS POD
  // =========================================================================
  let turretPivot: THREE.Group | null = null;
  let mgMuzzleTip: THREE.Object3D | null = null;
  const antennaPivots: THREE.Group[] = [];

  if (variant === 'gun_support') {
    const ringBase = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.56, 0.62, 0.14, 16)), armorTrimMat);
    ringBase.position.set(0, 2.08, 0.16);
    ringBase.castShadow = true;
    suspensionGroup.add(ringBase);

    const hatchHole = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.45, 0.45, 0.16, 14)), darkMetalMat);
    hatchHole.position.set(0, 2.09, 0.16);
    suspensionGroup.add(hatchHole);

    turretPivot = new THREE.Group();
    turretPivot.position.set(0, 2.14, 0.16);
    suspensionGroup.add(turretPivot);

    // Twin hinged flip-up armored hatch covers opened upright behind/beside gunner (matches photo!)
    const rearHatch = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.74, 0.07, 0.56)), armorMat);
    rearHatch.position.set(0, 0.34, 0.52);
    rearHatch.rotation.x = -1.12;
    rearHatch.castShadow = true;
    turretPivot.add(rearHatch);

    const sideHatch = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.48, 0.07, 0.62)), armorMat);
    sideHatch.position.set(0.56, 0.28, 0.06);
    sideHatch.rotation.z = 1.15;
    turretPivot.add(sideHatch);

    // Sloped armored front gun shield + angled cheek plates
    const frontShield = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.82, 0.46, 0.06)), armorMat);
    frontShield.position.set(0, 0.24, -0.46);
    frontShield.rotation.x = 0.14;
    frontShield.castShadow = true;
    turretPivot.add(frontShield);

    for (const sx of [-1, 1]) {
      const wing = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.06, 0.42, 0.42)), armorMat);
      wing.position.set(sx * 0.46, 0.22, -0.28);
      wing.rotation.y = sx * -0.34;
      turretPivot.add(wing);
    }

    // Gunner standing in the open turret hatch (camo uniform, vest, 6B47 helmet, arms on grips)
    const gunnerTorso = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.42, 0.38, 0.26)), uniformMat);
    gunnerTorso.position.set(0, 0.17, 0.14);
    turretPivot.add(gunnerTorso);

    const gunnerHead = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.24, 0.24, 0.24)), skinMat);
    gunnerHead.position.set(0, 0.46, 0.1);
    turretPivot.add(gunnerHead);

    const gunnerHelmet = new THREE.Mesh(trackGeo(new THREE.SphereGeometry(0.165, 10, 8)), armorTrimMat);
    gunnerHelmet.scale.set(1.04, 0.85, 1.12);
    gunnerHelmet.position.set(0, 0.53, 0.11);
    turretPivot.add(gunnerHelmet);

    for (const sx of [-1, 1]) {
      const gArm = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.11, 0.11, 0.4)), uniformMat);
      gArm.position.set(sx * 0.22, 0.31, -0.06);
      gArm.rotation.y = sx * 0.26;
      turretPivot.add(gArm);
    }

    // 12.7mm "Корд" / ПКП heavy machine gun with ammo box & brass cartridge belt
    const receiver = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.14, 0.17, 0.68)), gunMetalMat);
    receiver.position.set(0, 0.36, -0.38);
    turretPivot.add(receiver);

    const ammoBox = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.22, 0.18, 0.28)), armorMat);
    ammoBox.position.set(-0.22, 0.33, -0.36);
    turretPivot.add(ammoBox);

    const brassBelt = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.16, 0.05, 0.16)), brassMat);
    brassBelt.position.set(-0.1, 0.41, -0.36);
    brassBelt.rotation.z = 0.25;
    turretPivot.add(brassBelt);

    const barrel = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.025, 0.034, 1.18, 8)), gunMetalMat);
    barrel.rotation.x = Math.PI * 0.5;
    barrel.position.set(0, 0.38, -1.16);
    turretPivot.add(barrel);

    const flashHider = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.042, 0.032, 0.15, 8)), gunMetalMat);
    flashHider.rotation.x = Math.PI * 0.5;
    flashHider.position.set(0, 0.38, -1.78);
    turretPivot.add(flashHider);

    mgMuzzleTip = new THREE.Object3D();
    mgMuzzleTip.position.set(0, 0.38, -1.86);
    turretPivot.add(mgMuzzleTip);

    // Tactical VHF whip antenna on rear-left corner
    const shortBase = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.06, 0.08, 0.12, 8)), darkMetalMat);
    shortBase.position.set(-0.88, 2.08, 1.94);
    suspensionGroup.add(shortBase);
    const shortWhip = new THREE.Group();
    shortWhip.position.set(-0.88, 2.13, 1.94);
    const shortMast = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.012, 0.022, 1.55, 6)), antennaMat);
    shortMast.position.set(0, 0.78, 0);
    shortWhip.add(shortMast);
    suspensionGroup.add(shortWhip);
    antennaPivots.push(shortWhip);
  } else {
    // Commander Comms Pod + Propped Hatch + Twin Tall Flexing Command Whip Antennas
    const hatchRing = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.46, 0.52, 0.12, 12)), armorTrimMat);
    hatchRing.position.set(0, 2.07, 0.16);
    suspensionGroup.add(hatchRing);

    const hatchLid = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.42, 0.42, 0.07, 12)), armorMat);
    hatchLid.position.set(0, 2.15, 0.18);
    hatchLid.rotation.x = -0.14;
    suspensionGroup.add(hatchLid);

    const commsBox = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.9, 0.22, 0.68)), darkMetalMat);
    commsBox.position.set(0, 2.14, 1.38);
    commsBox.castShadow = true;
    suspensionGroup.add(commsBox);

    const beacon = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.065, 0.075, 0.11, 8)), markerOrangeMat);
    beacon.position.set(0, 2.28, 1.38);
    suspensionGroup.add(beacon);

    // Twin tall dual-section whip antennas on rear corners
    const mounts: ReadonlyArray<[number, number, number]> = [
      [-0.88, 2.04, 1.94],
      [0.88, 2.04, 1.94]
    ];
    for (let i = 0; i < mounts.length; i++) {
      const [mx, my, mz] = mounts[i];
      const springMount = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.07, 0.09, 0.18, 8)), darkMetalMat);
      springMount.position.set(mx, my + 0.06, mz);
      suspensionGroup.add(springMount);

      const antPivot = new THREE.Group();
      antPivot.position.set(mx, my + 0.14, mz);

      const lowerMast = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.024, 0.036, 1.48, 6)), antennaMat);
      lowerMast.position.set(0, 0.74, 0);
      antPivot.add(lowerMast);

      const upperWhip = new THREE.Mesh(trackGeo(new THREE.CylinderGeometry(0.008, 0.022, 1.8, 6)), antennaMat);
      upperWhip.position.set(0, 2.34, 0);
      antPivot.add(upperWhip);

      const tipFlag = new THREE.Mesh(trackGeo(new THREE.BoxGeometry(0.16, 0.08, 0.02)), markerOrangeMat);
      tipFlag.position.set(0.08, 3.12, 0);
      antPivot.add(tipFlag);

      suspensionGroup.add(antPivot);
      antennaPivots.push(antPivot);
    }
  }

  // =========================================================================
  // 6. FOUR CHUNKY 4x4 OFF-ROAD TIRES WITH LUG TREAD BLOCKS & MILITARY HUBS
  // =========================================================================
  const wheelRadius = 0.56;
  const wheelWidth = 0.42;
  const wheelGeo = trackGeo(new THREE.CylinderGeometry(wheelRadius, wheelRadius, wheelWidth, 16));
  wheelGeo.rotateZ(Math.PI * 0.5);
  const rimGeo = trackGeo(new THREE.CylinderGeometry(0.28, 0.28, wheelWidth + 0.03, 12));
  rimGeo.rotateZ(Math.PI * 0.5);
  const hubGeo = trackGeo(new THREE.CylinderGeometry(0.12, 0.12, wheelWidth + 0.06, 8));
  hubGeo.rotateZ(Math.PI * 0.5);
  const treadLugGeo = trackGeo(new THREE.BoxGeometry(wheelWidth * 0.86, 0.06, 0.14));

  const frontSteerPivots: THREE.Group[] = [];
  const wheelMeshes: THREE.Group[] = [];

  const wheelDefs: ReadonlyArray<[number, number, boolean]> = [
    [-1.04, -1.42, true],
    [1.04, -1.42, true],
    [-1.04, 1.42, false],
    [1.04, 1.42, false]
  ];

  for (const [wx, wz, isFront] of wheelDefs) {
    const steerGroup = new THREE.Group();
    steerGroup.position.set(wx, wheelRadius, wz);
    root.add(steerGroup);
    if (isFront) frontSteerPivots.push(steerGroup);

    const spinGroup = new THREE.Group();
    steerGroup.add(spinGroup);
    wheelMeshes.push(spinGroup);

    const tire = new THREE.Mesh(wheelGeo, tireMat);
    tire.castShadow = true;
    tire.receiveShadow = true;
    spinGroup.add(tire);

    const rim = new THREE.Mesh(rimGeo, armorMat);
    spinGroup.add(rim);

    const hub = new THREE.Mesh(hubGeo, darkMetalMat);
    spinGroup.add(hub);

    // 10 radial tread blocks around tire circumference so wheel spin & off-road lugs read crisply
    for (let t = 0; t < 10; t++) {
      const ang = (t / 10) * Math.PI * 2;
      const lug = new THREE.Mesh(treadLugGeo, tireMat);
      lug.position.set(0, Math.cos(ang) * wheelRadius, Math.sin(ang) * wheelRadius);
      lug.rotation.x = ang;
      spinGroup.add(lug);
    }
  }

  return {
    root,
    suspensionGroup,
    turretPivot,
    mgMuzzleTip,
    exhaustTip,
    setWheelPhase(phaseRad: number, steerRad = 0) {
      for (const s of frontSteerPivots) {
        s.rotation.y = steerRad;
      }
      for (const w of wheelMeshes) {
        w.rotation.x = phaseRad;
      }
    },
    setSuspensionTilt(pitchRad: number, rollRad: number, heaveY: number) {
      suspensionGroup.rotation.x = pitchRad;
      suspensionGroup.rotation.z = rollRad;
      suspensionGroup.position.y = heaveY;
    },
    setAntennaSway(elapsedSec: number, speedMps: number, windStrength: number) {
      const speedBend = Math.min(0.45, Math.abs(speedMps) * 0.032);
      for (let i = 0; i < antennaPivots.length; i++) {
        const ant = antennaPivots[i];
        const phase = elapsedSec * 5.8 + i * 1.4;
        ant.rotation.x = speedBend + Math.sin(phase) * (0.045 + windStrength * 0.05);
        ant.rotation.z = Math.cos(phase * 0.85) * (0.035 + windStrength * 0.06);
      }
    },
    dispose() {
      for (const g of geometries) g.dispose();
      for (const m of materials) m.dispose();
      for (const t of textures) t.dispose();
    }
  };
}
