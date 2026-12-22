import * as THREE from 'three';
import {
  applyAtlasUVs,
  CLASS_VARIANTS,
  createHeadAtlasMaterial,
  createPixelFabricMaterial,
  createPoliceShieldMaterial,
  createTorsoAtlasMaterial,
  VARIANT_SPECS,
  VariantVisualSpec,
  ZombieVariantId
} from './ZombieTextures';
import { ZOMBIE_CLASS_STATS, ZombieClassId, ZombieRig } from './ZombieTypes';

interface VariantMaterialBundle {
  spec: VariantVisualSpec;
  headMat: THREE.MeshLambertMaterial;
  torsoMat: THREE.MeshLambertMaterial;
  sleeveMat: THREE.MeshLambertMaterial;
  pantsMat: THREE.MeshLambertMaterial;
}

export class ZombieAssetLibrary {
  private readonly geometries: THREE.BufferGeometry[] = [];
  private readonly materials: THREE.Material[] = [];
  private readonly textures: THREE.Texture[] = [];
  private readonly variantBundles = new Map<ZombieVariantId, VariantMaterialBundle>();

  // Shared geometries
  public readonly unitBoxGeo: THREE.BoxGeometry;
  public readonly headGeo: THREE.BoxGeometry;
  public readonly torsoGeo: THREE.BoxGeometry;
  public readonly armGeo: THREE.BoxGeometry;
  public readonly legGeo: THREE.BoxGeometry;
  public readonly bruteArmGeo: THREE.BoxGeometry;
  public readonly helmetGeo: THREE.BoxGeometry;
  public readonly visorGeo: THREE.BoxGeometry;
  public readonly vestGeo: THREE.BoxGeometry;
  public readonly pauldronGeo: THREE.BoxGeometry;
  public readonly woundGeo: THREE.BoxGeometry;
  public readonly bootGeo: THREE.BoxGeometry;
  public readonly capBrimGeo: THREE.BoxGeometry;
  public readonly shieldGeo: THREE.BoxGeometry;
  public readonly armShieldGeo: THREE.BoxGeometry;
  public readonly gasCanisterGeo: THREE.CylinderGeometry;
  public readonly lodProxyGeo: THREE.BoxGeometry;

  // Shared materials
  public readonly hitFlashMat: THREE.MeshLambertMaterial;
  public readonly bloodMat: THREE.MeshLambertMaterial;
  public readonly soldierGearMat: THREE.MeshLambertMaterial;
  public readonly policeTrimMat: THREE.MeshLambertMaterial;
  public readonly armoredPlateMat: THREE.MeshLambertMaterial;
  public readonly armoredDarkMat: THREE.MeshLambertMaterial;
  public readonly visorMat: THREE.MeshLambertMaterial;
  public readonly bootDarkMat: THREE.MeshLambertMaterial;
  public readonly hardHatOrangeMat: THREE.MeshLambertMaterial;
  public readonly ghillieLeafMat: THREE.MeshLambertMaterial;
  public readonly goldBadgeMat: THREE.MeshLambertMaterial;
  public readonly gasMaskMat: THREE.MeshLambertMaterial;
  public readonly policeShieldMat: THREE.MeshLambertMaterial;
  public readonly sobrShieldMat: THREE.MeshLambertMaterial;
  public readonly bossMutationMat: THREE.MeshLambertMaterial;
  public readonly bossGlowMat: THREE.MeshBasicMaterial;

  constructor() {
    const g = <T extends THREE.BufferGeometry>(geo: T): T => {
      this.geometries.push(geo);
      return geo;
    };
    const m = <T extends THREE.Material>(mat: T): T => {
      this.materials.push(mat);
      return mat;
    };

    this.unitBoxGeo = g(new THREE.BoxGeometry(1, 1, 1));
    this.headGeo = g(applyAtlasUVs(new THREE.BoxGeometry(0.4, 0.4, 0.4)));
    this.torsoGeo = g(applyAtlasUVs(new THREE.BoxGeometry(0.52, 0.66, 0.3)));
    this.armGeo = g(new THREE.BoxGeometry(0.17, 0.6, 0.17));
    this.legGeo = g(new THREE.BoxGeometry(0.21, 0.72, 0.22));
    this.bruteArmGeo = g(new THREE.BoxGeometry(0.26, 0.76, 0.26));
    this.helmetGeo = g(new THREE.BoxGeometry(0.45, 0.24, 0.45));
    this.visorGeo = g(new THREE.BoxGeometry(0.4, 0.16, 0.12));
    this.vestGeo = g(new THREE.BoxGeometry(0.56, 0.46, 0.34));
    this.pauldronGeo = g(new THREE.BoxGeometry(0.23, 0.22, 0.24));
    this.woundGeo = g(new THREE.BoxGeometry(0.22, 0.18, 0.04));
    this.bootGeo = g(new THREE.BoxGeometry(0.23, 0.22, 0.27));
    this.capBrimGeo = g(new THREE.BoxGeometry(0.42, 0.05, 0.24));
    this.shieldGeo = g(applyAtlasUVs(new THREE.BoxGeometry(0.56, 1.05, 0.07)));
    this.armShieldGeo = g(applyAtlasUVs(new THREE.BoxGeometry(0.32, 0.62, 0.1)));
    this.gasCanisterGeo = g(new THREE.CylinderGeometry(0.06, 0.06, 0.13, 6));
    this.lodProxyGeo = g(new THREE.BoxGeometry(0.55, 1.55, 0.35));

    this.hitFlashMat = m(
      new THREE.MeshLambertMaterial({
        color: 0xff5252,
        emissive: 0xb71c1c,
        emissiveIntensity: 0.9
      })
    );
    this.bloodMat = m(new THREE.MeshLambertMaterial({ color: 0x6b1818 }));
    this.soldierGearMat = m(new THREE.MeshLambertMaterial({ color: 0x333b29 }));
    this.policeTrimMat = m(new THREE.MeshLambertMaterial({ color: 0x18202c }));
    this.armoredPlateMat = m(new THREE.MeshLambertMaterial({ color: 0x363b42 }));
    this.armoredDarkMat = m(new THREE.MeshLambertMaterial({ color: 0x202328 }));
    this.visorMat = m(new THREE.MeshLambertMaterial({ color: 0x101820 }));
    this.bootDarkMat = m(new THREE.MeshLambertMaterial({ color: 0x181a1c }));
    this.hardHatOrangeMat = m(new THREE.MeshLambertMaterial({ color: 0xd96b1b }));
    this.ghillieLeafMat = m(new THREE.MeshLambertMaterial({ color: 0x455430 }));
    this.goldBadgeMat = m(new THREE.MeshLambertMaterial({ color: 0xd4af37 }));
    this.gasMaskMat = m(new THREE.MeshLambertMaterial({ color: 0x1e2226 }));
    this.policeShieldMat = createPoliceShieldMaterial('ПОЛИЦИЯ', this.materials, this.textures);
    this.sobrShieldMat = createPoliceShieldMaterial('СОБР', this.materials, this.textures);
    this.bossMutationMat = m(
      new THREE.MeshLambertMaterial({
        color: 0x5c1118,
        emissive: 0x3b070d,
        emissiveIntensity: 0.45
      })
    );
    this.bossGlowMat = m(new THREE.MeshBasicMaterial({ color: 0xff1744 }));

    // Pre-build pixel-voxel material bundles for all 22 reference-sheet variants
    const allIds = Object.keys(VARIANT_SPECS) as ZombieVariantId[];
    for (let i = 0; i < allIds.length; i++) {
      const id = allIds[i];
      const spec = VARIANT_SPECS[id];
      const seed = (i + 1) * 37;
      this.variantBundles.set(id, {
        spec,
        headMat: createHeadAtlasMaterial(spec, seed, this.materials, this.textures),
        torsoMat: createTorsoAtlasMaterial(spec, seed, this.materials, this.textures),
        sleeveMat: createPixelFabricMaterial(
          spec.sleeveHex,
          seed + 5,
          spec.bloodIntensity * 0.7,
          this.materials,
          this.textures
        ),
        pantsMat: createPixelFabricMaterial(
          spec.pantsHex,
          seed + 11,
          spec.bloodIntensity * 0.4,
          this.materials,
          this.textures
        )
      });
    }
  }

  public getVariantBundle(classId: ZombieClassId, variantSeed: number): VariantMaterialBundle {
    const options = CLASS_VARIANTS[classId];
    const id = options[Math.abs(variantSeed) % options.length];
    return this.variantBundles.get(id)!;
  }

  public dispose(): void {
    for (const geo of this.geometries) geo.dispose();
    for (const mat of this.materials) mat.dispose();
    for (const tex of this.textures) tex.dispose();
    this.variantBundles.clear();
  }
}

export function buildZombieModel(
  classId: ZombieClassId,
  lib: ZombieAssetLibrary,
  variantSeed = 0
): ZombieRig {
  const stats = ZOMBIE_CLASS_STATS[classId];
  const bundle = lib.getVariantBundle(classId, variantSeed);
  const spec = bundle.spec;

  const root = new THREE.Group();
  root.scale.setScalar(stats.modelScale);

  const lodProxyMesh: THREE.Mesh<THREE.BoxGeometry, THREE.Material> = new THREE.Mesh<
    THREE.BoxGeometry,
    THREE.Material
  >(lib.lodProxyGeo, bundle.torsoMat);
  lodProxyMesh.position.set(0, 0.78, 0);
  lodProxyMesh.visible = false;
  root.add(lodProxyMesh);

  const pelvisPivot = new THREE.Group();
  pelvisPivot.position.set(0, 0.72, 0);
  root.add(pelvisPivot);

  const torsoPivot = new THREE.Group();
  torsoPivot.position.set(0, 0.04, 0);
  pelvisPivot.add(torsoPivot);

  const headPivot = new THREE.Group();
  headPivot.position.set(0, 0.66, 0);
  torsoPivot.add(headPivot);

  const leftArmPivot = new THREE.Group();
  leftArmPivot.position.set(-0.35, 0.58, 0);
  torsoPivot.add(leftArmPivot);

  const rightArmPivot = new THREE.Group();
  rightArmPivot.position.set(0.35, 0.58, 0);
  torsoPivot.add(rightArmPivot);

  const leftLegPivot = new THREE.Group();
  leftLegPivot.position.set(-0.15, 0, 0);
  pelvisPivot.add(leftLegPivot);

  const rightLegPivot = new THREE.Group();
  rightLegPivot.position.set(0.15, 0, 0);
  pelvisPivot.add(rightLegPivot);

  const detailObjects: THREE.Object3D[] = [];

  // Torso mesh (pixel-voxel UV atlas)
  const torsoMesh: THREE.Mesh<THREE.BoxGeometry, THREE.Material> = new THREE.Mesh<
    THREE.BoxGeometry,
    THREE.Material
  >(lib.torsoGeo, bundle.torsoMat);
  torsoMesh.position.set(0, 0.33, 0);
  torsoPivot.add(torsoMesh);

  // Head mesh (pixel-voxel UV atlas with glowing amber eyes & bloodied jaw)
  const headMesh = new THREE.Mesh(lib.headGeo, bundle.headMat);
  headMesh.position.set(0, 0.2, 0);
  headPivot.add(headMesh);

  // Arms (special one-armed torn infected variant on Row 1 + thick Brute arms)
  const isOneArm = spec.id === 'run_one_arm';
  const leftArmMesh = new THREE.Mesh(
    classId === 'BRUTE' ? lib.bruteArmGeo : lib.armGeo,
    isOneArm ? lib.bloodMat : bundle.sleeveMat
  );
  if (isOneArm) {
    leftArmMesh.scale.set(0.85, 0.45, 0.85);
    leftArmMesh.position.set(0, -0.14, 0);
  } else {
    leftArmMesh.position.set(0, classId === 'BRUTE' ? -0.32 : -0.26, 0);
  }
  leftArmPivot.add(leftArmMesh);

  const rightArmMesh = new THREE.Mesh(
    classId === 'BRUTE' ? lib.bruteArmGeo : lib.armGeo,
    bundle.sleeveMat
  );
  rightArmMesh.position.set(0, classId === 'BRUTE' ? -0.34 : -0.26, 0);
  if (classId === 'BRUTE') {
    rightArmMesh.scale.set(1.22, 1.12, 1.22);
  }
  rightArmPivot.add(rightArmMesh);

  // Legs
  const leftLegMesh = new THREE.Mesh(lib.legGeo, bundle.pantsMat);
  leftLegMesh.position.set(0, -0.36, 0);
  leftLegPivot.add(leftLegMesh);

  const rightLegMesh = new THREE.Mesh(lib.legGeo, bundle.pantsMat);
  rightLegMesh.position.set(0, -0.36, 0);
  rightLegPivot.add(rightLegMesh);

  // Helper for optional 3D gear, hats, shields & silhouettes
  const addDetail = (
    parent: THREE.Object3D,
    geo: THREE.BufferGeometry,
    mat: THREE.Material,
    x: number,
    y: number,
    z: number,
    sx = 1,
    sy = 1,
    sz = 1,
    rx = 0,
    ry = 0,
    rz = 0
  ): THREE.Mesh => {
    const mesh = new THREE.Mesh(geo, mat);
    mesh.position.set(x, y, z);
    mesh.scale.set(sx, sy, sz);
    mesh.rotation.set(rx, ry, rz);
    parent.add(mesh);
    detailObjects.push(mesh);
    return mesh;
  };

  // Headgear & hair 3D accents matching the 24-character reference sheet
  if (spec.headStyle === 'long_hair') {
    addDetail(headPivot, lib.unitBoxGeo, bundle.pantsMat, -0.21, 0.16, 0.04, 0.06, 0.38, 0.34);
    addDetail(headPivot, lib.unitBoxGeo, bundle.pantsMat, 0.21, 0.16, 0.04, 0.06, 0.38, 0.34);
  } else if (spec.headStyle === 'hardhat') {
    addDetail(headPivot, lib.helmetGeo, lib.hardHatOrangeMat, 0, 0.33, 0, 1.04, 0.9, 1.04);
    addDetail(headPivot, lib.capBrimGeo, lib.hardHatOrangeMat, 0, 0.25, -0.21);
  } else if (spec.headStyle === 'hood' || spec.headStyle === 'hazmat_hood') {
    const cowlMat = bundle.torsoMat;
    addDetail(headPivot, lib.helmetGeo, cowlMat, 0, 0.3, 0.02, 1.06, 0.9, 1.08);
    if (spec.headStyle === 'hazmat_hood') {
      addDetail(headPivot, lib.visorGeo, lib.visorMat, 0, 0.22, -0.21, 0.85, 1.15, 0.7);
    }
  } else if (spec.headStyle === 'helmet_camo') {
    addDetail(headPivot, lib.helmetGeo, lib.soldierGearMat, 0, 0.31, 0);
  } else if (spec.headStyle === 'officer_cap') {
    addDetail(headPivot, lib.helmetGeo, lib.soldierGearMat, 0, 0.31, 0, 1.02, 0.65, 1.02);
    addDetail(headPivot, lib.capBrimGeo, lib.bootDarkMat, 0, 0.25, -0.2);
    addDetail(headPivot, lib.unitBoxGeo, lib.goldBadgeMat, 0, 0.31, -0.23, 0.08, 0.08, 0.03);
  } else if (spec.headStyle === 'police_cap') {
    addDetail(headPivot, lib.helmetGeo, lib.policeTrimMat, 0, 0.31, 0, 1.0, 0.62, 1.0);
    addDetail(headPivot, lib.capBrimGeo, lib.bootDarkMat, 0, 0.25, -0.2);
    addDetail(headPivot, lib.unitBoxGeo, lib.goldBadgeMat, 0, 0.3, -0.23, 0.08, 0.08, 0.03);
  } else if (spec.headStyle === 'riot_visor') {
    addDetail(headPivot, lib.helmetGeo, lib.armoredPlateMat, 0, 0.28, 0, 1.1, 1.18, 1.1);
    addDetail(headPivot, lib.visorGeo, lib.visorMat, 0, 0.21, -0.22, 1.02, 1.1, 1.0);
  } else if (spec.headStyle === 'balaclava') {
    addDetail(headPivot, lib.helmetGeo, lib.armoredDarkMat, 0, 0.3, 0, 1.06, 0.98, 1.06);
  } else if (spec.headStyle === 'gasmask') {
    addDetail(headPivot, lib.helmetGeo, lib.soldierGearMat, 0, 0.31, 0);
    addDetail(headPivot, lib.gasCanisterGeo, lib.gasMaskMat, -0.1, 0.12, -0.24, 1, 1, 1, Math.PI * 0.5, 0, 0);
    addDetail(headPivot, lib.gasCanisterGeo, lib.gasMaskMat, 0.1, 0.12, -0.24, 1, 1, 1, Math.PI * 0.5, 0, 0);
  } else if (spec.headStyle === 'ghillie') {
    addDetail(headPivot, lib.helmetGeo, lib.ghillieLeafMat, 0, 0.27, 0.02, 1.15, 1.25, 1.15);
    addDetail(torsoPivot, lib.pauldronGeo, lib.ghillieLeafMat, -0.34, 0.54, 0, 1.15, 1.25, 1.25);
    addDetail(torsoPivot, lib.pauldronGeo, lib.ghillieLeafMat, 0.34, 0.54, 0, 1.15, 1.25, 1.25);
  }

  // Class & variant specific 3D armor, skirt, tactical shields & boots
  if (spec.id === 'civ_skirt') {
    addDetail(pelvisPivot, lib.unitBoxGeo, bundle.pantsMat, 0, -0.09, 0, 0.48, 0.28, 0.28);
  }

  if (classId === 'SOLDIER') {
    addDetail(torsoPivot, lib.vestGeo, lib.soldierGearMat, 0, 0.34, 0, 0.98, 0.92, 0.98);
    addDetail(leftArmPivot, lib.pauldronGeo, lib.soldierGearMat, -0.02, -0.04, 0);
    addDetail(rightArmPivot, lib.pauldronGeo, lib.soldierGearMat, 0.02, -0.04, 0);
    addDetail(leftLegPivot, lib.bootGeo, lib.bootDarkMat, 0, -0.62, -0.02);
    addDetail(rightLegPivot, lib.bootGeo, lib.bootDarkMat, 0, -0.62, -0.02);
  } else if (classId === 'POLICE') {
    if (spec.id === 'pol_riot') {
      // Heavy OMON riot zombie with large "ПОЛИЦИЯ" tactical shield on left arm!
      addDetail(torsoPivot, lib.vestGeo, lib.armoredDarkMat, 0, 0.35, 0, 1.06, 1.02, 1.08);
      addDetail(
        leftArmPivot,
        lib.shieldGeo,
        lib.policeShieldMat,
        -0.14,
        -0.25,
        -0.24,
        1,
        1,
        1,
        0.1,
        0.22,
        0
      );
    } else if (spec.id === 'pol_sobr') {
      addDetail(torsoPivot, lib.vestGeo, lib.armoredDarkMat, 0, 0.35, 0, 1.06, 0.98, 1.06);
      addDetail(leftArmPivot, lib.pauldronGeo, lib.armoredDarkMat, -0.02, -0.04, 0);
      addDetail(rightArmPivot, lib.pauldronGeo, lib.armoredDarkMat, 0.02, -0.04, 0);
    } else {
      addDetail(torsoPivot, lib.unitBoxGeo, lib.policeTrimMat, 0, 0.07, 0, 0.56, 0.12, 0.34);
    }
    addDetail(leftLegPivot, lib.bootGeo, lib.bootDarkMat, 0, -0.62, -0.02);
    addDetail(rightLegPivot, lib.bootGeo, lib.bootDarkMat, 0, -0.62, -0.02);
  } else if (classId === 'RUNNER') {
    addDetail(torsoPivot, lib.woundGeo, lib.bloodMat, 0, 0.36, -0.16, 1.25, 1.35, 1.1);
  } else if (classId === 'ARMORED') {
    addDetail(torsoPivot, lib.vestGeo, lib.armoredDarkMat, 0, 0.35, 0, 1.16, 1.12, 1.22);
    addDetail(leftArmPivot, lib.pauldronGeo, lib.armoredPlateMat, -0.04, -0.05, 0, 1.28, 1.25, 1.28);
    addDetail(rightArmPivot, lib.pauldronGeo, lib.armoredPlateMat, 0.04, -0.05, 0, 1.28, 1.25, 1.28);
    if (spec.id === 'arm_sobr_jug') {
      // Heavy ballistic forearm shield matching SOBR juggernaut on Row 3
      addDetail(
        leftArmPivot,
        lib.armShieldGeo,
        lib.sobrShieldMat,
        -0.14,
        -0.32,
        -0.18,
        1,
        1,
        1,
        0,
        0.35,
        0
      );
    }
    addDetail(leftLegPivot, lib.bootGeo, lib.armoredPlateMat, 0, -0.52, -0.02, 1.12, 1.5, 1.12);
    addDetail(rightLegPivot, lib.bootGeo, lib.armoredPlateMat, 0, -0.52, -0.02, 1.12, 1.5, 1.12);
  } else if (classId === 'BRUTE') {
    addDetail(torsoPivot, lib.pauldronGeo, bundle.torsoMat, 0.24, 0.56, 0, 1.65, 1.5, 1.5, 0, 0, -0.18);
    addDetail(torsoPivot, lib.pauldronGeo, lib.bloodMat, -0.16, 0.5, -0.04, 1.1, 1.0, 1.1);
    addDetail(torsoPivot, lib.vestGeo, bundle.pantsMat, 0, 0.09, 0, 1.08, 0.42, 1.1);
    addDetail(headPivot, lib.unitBoxGeo, bundle.headMat, 0, 0.14, -0.1, 0.42, 0.16, 0.26);
  }

  let bossGroup: THREE.Group | null = null;
  if (classId === 'BRUTE') {
    bossGroup = new THREE.Group();
    bossGroup.visible = false;
    const spikeGeo = lib.unitBoxGeo;
    for (let s = 0; s < 4; s++) {
      const spike = new THREE.Mesh(spikeGeo, lib.bossMutationMat);
      spike.position.set(s % 2 === 0 ? -0.14 : 0.14, 0.22 + s * 0.12, 0.21);
      spike.rotation.x = 0.45;
      spike.scale.set(0.14, 0.36, 0.14);
      bossGroup.add(spike);
    }
    const leftEye = new THREE.Mesh(spikeGeo, lib.bossGlowMat);
    leftEye.position.set(-0.1, 0.86, -0.22);
    leftEye.scale.set(0.08, 0.06, 0.04);
    const rightEye = new THREE.Mesh(spikeGeo, lib.bossGlowMat);
    rightEye.position.set(0.1, 0.86, -0.22);
    rightEye.scale.set(0.08, 0.06, 0.04);
    const crest = new THREE.Mesh(spikeGeo, lib.bossGlowMat);
    crest.position.set(0, 0.54, 0.18);
    crest.scale.set(0.28, 0.22, 0.12);
    bossGroup.add(leftEye, rightEye, crest);
    torsoPivot.add(bossGroup);
  }

  let currentTorsoMat: THREE.Material = bundle.torsoMat;

  return {
    skinId: spec.id,
    root,
    pelvisPivot,
    torsoPivot,
    headPivot,
    leftArmPivot,
    rightArmPivot,
    leftLegPivot,
    rightLegPivot,
    torsoMesh,
    baseTorsoMaterial: bundle.torsoMat,
    detailObjects,
    setDetailVisible: (visible: boolean) => {
      for (let i = 0; i < detailObjects.length; i++) {
        detailObjects[i].visible = visible;
      }
    },
    setCastShadow: (enabled: boolean) => {
      torsoMesh.castShadow = enabled;
    },
    setHitFlash: (flashing: boolean, flashMaterial: THREE.Material) => {
      const targetMat = flashing ? flashMaterial : bundle.torsoMat;
      if (currentTorsoMat !== targetMat) {
        torsoMesh.material = targetMat;
        lodProxyMesh.material = targetMat;
        currentTorsoMat = targetMat;
      }
    },
    setBossVisual: (isBoss: boolean) => {
      if (bossGroup) {
        bossGroup.visible = isBoss;
      }
    },
    setProxyMode: (useProxy: boolean) => {
      pelvisPivot.visible = !useProxy;
      lodProxyMesh.visible = useProxy;
    },
    resetPose: () => {
      pelvisPivot.visible = true;
      lodProxyMesh.visible = false;
      pelvisPivot.position.set(0, 0.72, 0);
      pelvisPivot.rotation.set(0, 0, 0);
      torsoPivot.rotation.set(0, 0, 0);
      headPivot.rotation.set(0, 0, 0);
      leftArmPivot.rotation.set(0, 0, 0);
      rightArmPivot.rotation.set(0, 0, 0);
      leftLegPivot.rotation.set(0, 0, 0);
      rightLegPivot.rotation.set(0, 0, 0);
      if (bossGroup) {
        bossGroup.visible = false;
      }
      if (currentTorsoMat !== bundle.torsoMat) {
        torsoMesh.material = bundle.torsoMat;
        lodProxyMesh.material = bundle.torsoMat;
        currentTorsoMat = bundle.torsoMat;
      }
    }
  };
}
