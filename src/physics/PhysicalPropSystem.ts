import * as THREE from 'three';
import { DamageableEntity, DamageSystem } from '../combat/DamageSystem';
import { EffectsPool } from '../combat/EffectsPool';
import { TeardownDebrisSystem } from './TeardownDebrisSystem';
import { VoxelBuildingSystem } from './VoxelBuildingSystem';

export type PhysicalPropKind =
  | 'barrel'
  | 'crate'
  | 'weak_barricade'
  | 'barrier'
  | 'rubble'
  | 'lamp'
  | 'street_clock'
  | 'stele_pillar'
  | 'corpse';

export interface PhysicalPropSpec {
  id: string;
  kind: PhysicalPropKind;
  x: number;
  z: number;
  yaw?: number;
  scaleX?: number;
  scaleY?: number;
  scaleZ?: number;
  color?: number;
}

type PropState = 'intact' | 'falling' | 'fallen' | 'shattered';

interface PhysicalProp {
  id: string;
  kind: PhysicalPropKind;
  anchored: boolean;
  explosive: boolean;

  initX: number;
  initY: number;
  initZ: number;
  initYaw: number;

  pos: THREE.Vector3;
  vx: number;
  vy: number;
  vz: number;
  yaw: number;
  angVel: number;

  // Wobble / topple angles
  tiltX: number;
  tiltZ: number;
  tiltVx: number;
  tiltVz: number;
  fallAngle: number;
  fallVel: number;
  fallDirX: number;
  fallDirZ: number;

  sx: number;
  sy: number;
  sz: number;
  radius: number;
  height: number;
  mass: number;
  breakSpeed: number;
  pressureAccum: number;
  pressureLimit: number;
  hp: number;
  maxHp: number;
  primaryColor: number;
  secondaryColor: number;

  state: PropState;
  moving: boolean;
  pinnedLastStep: boolean;
  pushCooldown: number;

  // Instanced slot indices (-1 if unused)
  boxSlotA: number;
  boxSlotB: number;
  boxSlotC: number;
  cylSlotA: number;
  cylSlotB: number;
  cylSlotC: number;
  rubbleSlot: number;
  bulbSlot: number;

  damageTarget: DamageableEntity | null;
}

const MAX_DAMAGE_BARREL_RADIUS = 5.2;
const BARREL_RADIAL_DAMAGE = 85;

/**
 * Unified GPU-instanced physics & destruction system for ALL street props on the map:
 * - Red fuel barrels, wooden crates, weak barricades (also registered with DamageSystem)
 * - Concrete Jersey barriers & loose rubble boulders
 * - Streetlamps, Skver street clock, and Skver 250-letiya stele obelisk
 *
 * Supports gentle pushing/nudging/tilting at low speed AND physical shattering
 * into TeardownDebrisSystem voxel chunks on hard ram or sustained crushing pressure.
 */
export class PhysicalPropSystem {
  public readonly group = new THREE.Group();

  private readonly props: PhysicalProp[] = [];
  private readonly geometries: THREE.BufferGeometry[] = [];
  private readonly materials: THREE.Material[] = [];

  private readonly boxInst: THREE.InstancedMesh | null = null;
  private readonly cylInst: THREE.InstancedMesh | null = null;
  private readonly rubbleInst: THREE.InstancedMesh | null = null;
  private readonly bulbInst: THREE.InstancedMesh | null = null;

  private readonly damageSystem?: DamageSystem;
  private readonly effectsPool?: EffectsPool;

  private boxDirty = false;
  private cylDirty = false;
  private rubbleDirty = false;
  private bulbDirty = false;

  // Zero-GC scratch objects
  private readonly rootScratch = new THREE.Object3D();
  private readonly partScratch = new THREE.Object3D();
  private readonly upVec = new THREE.Vector3(0, 1, 0);
  private readonly axisScratch = new THREE.Vector3();
  private readonly dirScratch = new THREE.Vector3();
  private readonly quatScratch = new THREE.Quaternion();
  private readonly eulerScratch = new THREE.Euler();
  private readonly colorScratch = new THREE.Color();
  private readonly segDirScratch = new THREE.Vector3();
  private readonly closestScratch = new THREE.Vector3();
  private readonly zeroMatrix = new THREE.Matrix4().makeScale(0, 0, 0);

  constructor(
    specs: readonly PhysicalPropSpec[],
    damageSystem?: DamageSystem,
    effectsPool?: EffectsPool
  ) {
    this.damageSystem = damageSystem;
    this.effectsPool = effectsPool;
    this.rootScratch.add(this.partScratch);

    let boxCount = 0;
    let cylCount = 0;
    let rubbleCount = 0;
    let bulbCount = 0;

    for (let i = 0; i < specs.length; i++) {
      const s = specs[i];
      const prop = this.createPropRecord(s);

      switch (s.kind) {
        case 'barrel':
          prop.cylSlotA = cylCount++;
          prop.cylSlotB = cylCount++;
          prop.cylSlotC = cylCount++;
          break;
        case 'crate':
          prop.boxSlotA = boxCount++;
          prop.boxSlotB = boxCount++;
          prop.boxSlotC = boxCount++;
          break;
        case 'weak_barricade':
        case 'barrier':
          prop.boxSlotA = boxCount++;
          break;
        case 'rubble':
          prop.rubbleSlot = rubbleCount++;
          break;
        case 'lamp':
          prop.cylSlotA = cylCount++;
          prop.boxSlotA = boxCount++;
          prop.bulbSlot = bulbCount++;
          break;
        case 'street_clock':
          prop.cylSlotA = cylCount++;
          prop.boxSlotA = boxCount++;
          break;
        case 'stele_pillar':
          prop.boxSlotA = boxCount++;
          prop.boxSlotB = boxCount++;
          break;
        case 'corpse':
          prop.boxSlotA = boxCount++;
          prop.boxSlotB = boxCount++;
          prop.boxSlotC = boxCount++;
          break;
      }

      this.props.push(prop);
    }

    if (boxCount > 0) {
      const boxGeo = new THREE.BoxGeometry(1, 1, 1);
      const boxMat = new THREE.MeshLambertMaterial({ color: 0xffffff });
      this.geometries.push(boxGeo);
      this.materials.push(boxMat);

      this.boxInst = new THREE.InstancedMesh(boxGeo, boxMat, boxCount);
      this.boxInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
      this.boxInst.frustumCulled = false;
      this.group.add(this.boxInst);
    }

    if (cylCount > 0) {
      const cylGeo = new THREE.CylinderGeometry(1, 1, 1, 8);
      const cylMat = new THREE.MeshLambertMaterial({ color: 0xffffff });
      this.geometries.push(cylGeo);
      this.materials.push(cylMat);

      this.cylInst = new THREE.InstancedMesh(cylGeo, cylMat, cylCount);
      this.cylInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
      this.cylInst.frustumCulled = false;
      this.group.add(this.cylInst);
    }

    if (rubbleCount > 0) {
      const rubbleGeo = new THREE.DodecahedronGeometry(0.65, 0);
      const rubbleMat = new THREE.MeshLambertMaterial({ color: 0xffffff });
      this.geometries.push(rubbleGeo);
      this.materials.push(rubbleMat);

      this.rubbleInst = new THREE.InstancedMesh(rubbleGeo, rubbleMat, rubbleCount);
      this.rubbleInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
      this.rubbleInst.frustumCulled = false;
      this.group.add(this.rubbleInst);
    }

    if (bulbCount > 0) {
      const bulbGeo = new THREE.BoxGeometry(0.55, 0.16, 0.32);
      const bulbMat = new THREE.MeshBasicMaterial({ color: 0xffe082 });
      this.geometries.push(bulbGeo);
      this.materials.push(bulbMat);

      this.bulbInst = new THREE.InstancedMesh(bulbGeo, bulbMat, bulbCount);
      this.bulbInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
      this.bulbInst.frustumCulled = false;
      this.group.add(this.bulbInst);
    }

    this.initColorsAndRegisterDamage();
    this.syncAll();
  }

  private createPropRecord(s: PhysicalPropSpec): PhysicalProp {
    const yaw = s.yaw ?? 0;
    const sx = s.scaleX ?? 1;
    const sy = s.scaleY ?? 1;
    const sz = s.scaleZ ?? 1;

    let anchored = false;
    let explosive = false;
    let initY = 0;
    let radius = 0.8;
    let height = 1.2;
    let mass = 1.4;
    let breakSpeed = 6.0;
    let pressureLimit = 0.45;
    let maxHp = 50;
    let primaryColor = s.color ?? 0x808080;
    let secondaryColor = 0x26292c;

    switch (s.kind) {
      case 'barrel':
        initY = 0.0;
        radius = 0.62;
        height = 1.24;
        mass = 0.9;
        breakSpeed = 5.4;
        pressureLimit = 0.35;
        maxHp = 35;
        explosive = true;
        primaryColor = s.color ?? 0xc62828;
        secondaryColor = 0x26292c;
        break;
      case 'crate':
        initY = 0.0;
        radius = 0.88;
        height = 1.25;
        mass = 1.15;
        breakSpeed = 5.6;
        pressureLimit = 0.42;
        maxHp = 55;
        primaryColor = s.color ?? 0x99784e;
        secondaryColor = 0x5c462b;
        break;
      case 'weak_barricade':
        initY = 0.0;
        radius = 1.25;
        height = 0.95;
        mass = 1.75;
        breakSpeed = 6.2;
        pressureLimit = 0.48;
        maxHp = 85;
        primaryColor = s.color ?? 0x827a6b;
        secondaryColor = 0x575248;
        break;
      case 'barrier':
        initY = 0.0;
        radius = 1.45;
        height = 0.95;
        mass = 3.4;
        breakSpeed = 8.4;
        pressureLimit = 0.72;
        maxHp = 120;
        primaryColor = s.color ?? 0x6b7075;
        secondaryColor = 0x4f5357;
        break;
      case 'rubble':
        initY = 0.0;
        radius = 0.72 * Math.max(sx, sz);
        height = 0.9 * sy;
        mass = 1.35;
        breakSpeed = 6.5;
        pressureLimit = 0.42;
        maxHp = 45;
        primaryColor = s.color ?? 0x4e5052;
        secondaryColor = 0x3b3d3f;
        break;
      case 'lamp':
        anchored = true;
        initY = 0.22;
        radius = 0.48;
        height = 6.2;
        mass = 2.2;
        breakSpeed = 5.0;
        pressureLimit = 0.36;
        maxHp = 45;
        primaryColor = s.color ?? 0x454c54;
        secondaryColor = 0xffe082;
        break;
      case 'street_clock':
        anchored = true;
        initY = 0.2;
        radius = 0.68;
        height = 4.9;
        mass = 2.8;
        breakSpeed = 5.8;
        pressureLimit = 0.44;
        maxHp = 75;
        primaryColor = s.color ?? 0x454c54;
        secondaryColor = 0x545d66;
        break;
      case 'stele_pillar':
        anchored = true;
        initY = 0.9;
        radius = 1.05;
        height = 4.9;
        mass = 4.6;
        breakSpeed = 7.8;
        pressureLimit = 0.65;
        maxHp = 135;
        primaryColor = s.color ?? 0xe2d5ba;
        secondaryColor = 0x545d66;
        break;
      case 'corpse':
        initY = 0.02;
        radius = 0.65;
        height = 0.28;
        mass = 0.7;
        breakSpeed = 4.2;
        pressureLimit = 0.18;
        maxHp = 20;
        primaryColor = s.color ?? 0x4b5842;
        secondaryColor = 0x6f1d1d;
        break;
    }

    return {
      id: s.id,
      kind: s.kind,
      anchored,
      explosive,
      initX: s.x,
      initY,
      initZ: s.z,
      initYaw: yaw,
      pos: new THREE.Vector3(s.x, initY, s.z),
      vx: 0,
      vy: 0,
      vz: 0,
      yaw,
      angVel: 0,
      tiltX: 0,
      tiltZ: 0,
      tiltVx: 0,
      tiltVz: 0,
      fallAngle: 0,
      fallVel: 0,
      fallDirX: 1,
      fallDirZ: 0,
      sx,
      sy,
      sz,
      radius,
      height,
      mass,
      breakSpeed,
      pressureAccum: 0,
      pressureLimit,
      hp: maxHp,
      maxHp,
      primaryColor,
      secondaryColor,
      state: 'intact',
      moving: false,
      pinnedLastStep: false,
      pushCooldown: 0,
      boxSlotA: -1,
      boxSlotB: -1,
      boxSlotC: -1,
      cylSlotA: -1,
      cylSlotB: -1,
      cylSlotC: -1,
      rubbleSlot: -1,
      bulbSlot: -1,
      damageTarget: null
    };
  }

  private initColorsAndRegisterDamage(): void {
    for (let i = 0; i < this.props.length; i++) {
      const p = this.props[i];

      if (this.boxInst) {
        if (p.boxSlotA !== -1) {
          this.boxInst.setColorAt(p.boxSlotA, this.colorScratch.setHex(p.primaryColor));
        }
        if (p.boxSlotB !== -1) {
          this.boxInst.setColorAt(p.boxSlotB, this.colorScratch.setHex(p.secondaryColor));
        }
        if (p.boxSlotC !== -1) {
          this.boxInst.setColorAt(p.boxSlotC, this.colorScratch.setHex(p.secondaryColor));
        }
      }

      if (this.cylInst) {
        if (p.cylSlotA !== -1) {
          this.cylInst.setColorAt(p.cylSlotA, this.colorScratch.setHex(p.primaryColor));
        }
        if (p.cylSlotB !== -1) {
          this.cylInst.setColorAt(p.cylSlotB, this.colorScratch.setHex(p.secondaryColor));
        }
        if (p.cylSlotC !== -1) {
          this.cylInst.setColorAt(p.cylSlotC, this.colorScratch.setHex(p.secondaryColor));
        }
      }

      if (this.rubbleInst && p.rubbleSlot !== -1) {
        const shade = i % 2 === 0 ? p.primaryColor : p.secondaryColor;
        this.rubbleInst.setColorAt(p.rubbleSlot, this.colorScratch.setHex(shade));
      }

      if (this.damageSystem && (p.kind === 'barrel' || p.kind === 'crate' || p.kind === 'weak_barricade')) {
        const target: DamageableEntity = {
          id: p.id,
          kind: p.kind === 'barrel' ? 'barrel' : 'obstacle',
          position: p.pos,
          radius: p.radius + 0.12,
          height: p.height + 0.1,
          hp: p.maxHp,
          maxHp: p.maxHp,
          alive: true,
          onDamaged: (amount, hitPoint) => {
            if (p.state === 'shattered') return;
            p.hp = target.hp;
            const dx = p.pos.x - hitPoint.x;
            const dz = p.pos.z - hitPoint.z;
            const d = Math.hypot(dx, dz) || 1;
            const kick = Math.min(4.5, amount * 0.12);
            p.vx += (dx / d) * kick;
            p.vz += (dz / d) * kick;
            p.tiltVx += (dz / d) * 2.4;
            p.tiltVz -= (dx / d) * 2.4;
            p.moving = true;
          },
          onDestroyed: () => {
            if (p.state !== 'shattered') {
              this.shatterProp(p, p.vx, p.vz, undefined, this.effectsPool, false);
            }
          }
        };
        p.damageTarget = target;
        this.damageSystem.registerTarget(target);
      }
    }

    if (this.boxInst?.instanceColor) this.boxInst.instanceColor.needsUpdate = true;
    if (this.cylInst?.instanceColor) this.cylInst.instanceColor.needsUpdate = true;
    if (this.rubbleInst?.instanceColor) this.rubbleInst.instanceColor.needsUpdate = true;
  }

  private syncAll(): void {
    for (let i = 0; i < this.props.length; i++) {
      this.syncProp(this.props[i]);
    }
    this.flushMatrices();
  }

  private flushMatrices(): void {
    if (this.boxDirty && this.boxInst) {
      this.boxInst.instanceMatrix.needsUpdate = true;
      this.boxDirty = false;
    }
    if (this.cylDirty && this.cylInst) {
      this.cylInst.instanceMatrix.needsUpdate = true;
      this.cylDirty = false;
    }
    if (this.rubbleDirty && this.rubbleInst) {
      this.rubbleInst.instanceMatrix.needsUpdate = true;
      this.rubbleDirty = false;
    }
    if (this.bulbDirty && this.bulbInst) {
      this.bulbInst.instanceMatrix.needsUpdate = true;
      this.bulbDirty = false;
    }
  }

  private syncProp(p: PhysicalProp): void {
    if (p.state === 'shattered') {
      if (this.boxInst) {
        if (p.boxSlotA !== -1) { this.boxInst.setMatrixAt(p.boxSlotA, this.zeroMatrix); this.boxDirty = true; }
        if (p.boxSlotB !== -1) { this.boxInst.setMatrixAt(p.boxSlotB, this.zeroMatrix); this.boxDirty = true; }
        if (p.boxSlotC !== -1) { this.boxInst.setMatrixAt(p.boxSlotC, this.zeroMatrix); this.boxDirty = true; }
      }
      if (this.cylInst) {
        if (p.cylSlotA !== -1) { this.cylInst.setMatrixAt(p.cylSlotA, this.zeroMatrix); this.cylDirty = true; }
        if (p.cylSlotB !== -1) { this.cylInst.setMatrixAt(p.cylSlotB, this.zeroMatrix); this.cylDirty = true; }
        if (p.cylSlotC !== -1) { this.cylInst.setMatrixAt(p.cylSlotC, this.zeroMatrix); this.cylDirty = true; }
      }
      if (this.rubbleInst && p.rubbleSlot !== -1) {
        this.rubbleInst.setMatrixAt(p.rubbleSlot, this.zeroMatrix);
        this.rubbleDirty = true;
      }
      if (this.bulbInst && p.bulbSlot !== -1) {
        this.bulbInst.setMatrixAt(p.bulbSlot, this.zeroMatrix);
        this.bulbDirty = true;
      }
      return;
    }

    this.rootScratch.position.copy(p.pos);
    if (p.anchored && p.fallAngle > 0.001) {
      this.dirScratch.set(p.fallDirX, 0, p.fallDirZ).normalize();
      this.axisScratch.crossVectors(this.upVec, this.dirScratch).normalize();
      this.quatScratch.setFromAxisAngle(this.axisScratch, p.fallAngle);
      this.rootScratch.quaternion.copy(this.quatScratch);
      this.rootScratch.rotateY(p.yaw);
    } else {
      this.eulerScratch.set(p.tiltX, p.yaw, p.tiltZ);
      this.rootScratch.quaternion.setFromEuler(this.eulerScratch);
    }
    this.rootScratch.updateMatrixWorld(true);

    switch (p.kind) {
      case 'barrel': {
        this.setPart(this.cylInst, p.cylSlotA, 0, 0.62, 0, 0, 0, 0, 0.46, 1.24, 0.46);
        this.setPart(this.cylInst, p.cylSlotB, 0, 0.34, 0, 0, 0, 0, 0.48, 0.1, 0.48);
        this.setPart(this.cylInst, p.cylSlotC, 0, 0.9, 0, 0, 0, 0, 0.48, 0.1, 0.48);
        this.cylDirty = true;
        break;
      }
      case 'crate': {
        this.setPart(this.boxInst, p.boxSlotA, 0, 0.625, 0, 0, 0, 0, 1.35, 1.25, 1.35);
        this.setPart(this.boxInst, p.boxSlotB, 0, 1.15, 0, 0, 0, 0, 1.42, 0.18, 1.42);
        this.setPart(this.boxInst, p.boxSlotC, 0, 0.12, 0, 0, 0, 0, 1.42, 0.18, 1.42);
        this.boxDirty = true;
        break;
      }
      case 'weak_barricade': {
        this.setPart(this.boxInst, p.boxSlotA, 0, 0.48, 0, 0, 0, 0, 2.5, 0.95, 0.78);
        this.boxDirty = true;
        break;
      }
      case 'barrier': {
        this.setPart(this.boxInst, p.boxSlotA, 0, 0.48, 0, 0, 0, 0, 3.2, 0.95, 0.72);
        this.boxDirty = true;
        break;
      }
      case 'rubble': {
        this.setPart(this.rubbleInst, p.rubbleSlot, 0, 0.32, 0, p.sx * 0.15, 0, p.sz * 0.1, p.sx, p.sy, p.sz);
        this.rubbleDirty = true;
        break;
      }
      case 'lamp': {
        this.setPart(this.cylInst, p.cylSlotA, 0, 3.1, 0, 0, 0, 0, 0.14, 6.2, 0.14);
        this.setPart(this.boxInst, p.boxSlotA, 0.85, 6.1, 0, 0, 0, 0, 1.8, 0.12, 0.12);
        this.setPart(this.bulbInst, p.bulbSlot, 1.55, 5.98, 0, 0, 0, 0, 1, 1, 1);
        this.cylDirty = true;
        this.boxDirty = true;
        this.bulbDirty = true;
        break;
      }
      case 'street_clock': {
        this.setPart(this.cylInst, p.cylSlotA, 0, 1.9, 0, 0, 0, 0, 0.27, 3.8, 0.27);
        this.setPart(this.boxInst, p.boxSlotA, 0, 4.1, 0, 0, 0, 0, 1.25, 1.25, 1.25);
        this.cylDirty = true;
        this.boxDirty = true;
        break;
      }
      case 'stele_pillar': {
        this.setPart(this.boxInst, p.boxSlotA, 0, 2.2, 0, 0, 0, 0, 1.3, 4.4, 1.3);
        this.setPart(this.boxInst, p.boxSlotB, 0, 4.6, 0, 0, 0, 0, 1.7, 0.5, 1.7);
        this.boxDirty = true;
        break;
      }
      case 'corpse': {
        // Lie-flat torso + sprawled legs + head
        this.setPart(this.boxInst, p.boxSlotA, 0, 0.11, 0, 0, 0, 0, 0.52, 0.22, 0.78);
        this.setPart(this.boxInst, p.boxSlotB, 0.06, 0.09, 0.66, 0, 0.16, 0, 0.36, 0.17, 0.68);
        this.setPart(this.boxInst, p.boxSlotC, -0.04, 0.13, -0.52, 0, 0.2, 0, 0.28, 0.24, 0.28);
        this.boxDirty = true;
        break;
      }
    }
  }

  private setPart(
    inst: THREE.InstancedMesh | null,
    slot: number,
    lx: number,
    ly: number,
    lz: number,
    rx: number,
    ry: number,
    rz: number,
    sx: number,
    sy: number,
    sz: number
  ): void {
    if (!inst || slot < 0) return;
    this.partScratch.position.set(lx, ly, lz);
    this.partScratch.rotation.set(rx, ry, rz);
    this.partScratch.scale.set(sx, sy, sz);
    this.partScratch.updateMatrixWorld(true);
    inst.setMatrixAt(slot, this.partScratch.matrixWorld);
  }

  /**
   * Resolves projectile segment hits against physical props that aren't already in DamageSystem,
   * OR all props when queried directly. Supports impulse + damage + shattering from .50 cal tracers!
   */
  public findSegmentHit(
    start: THREE.Vector3,
    end: THREE.Vector3,
    shellRadius: number,
    outHit: THREE.Vector3,
    applyHitImpulse = false,
    hitDamage = 18,
    debris?: TeardownDebrisSystem,
    effectsPool?: EffectsPool
  ): boolean {
    this.segDirScratch.subVectors(end, start);
    if (this.segDirScratch.lengthSq() < 0.000001) return false;
    const lenXZSq =
      this.segDirScratch.x * this.segDirScratch.x + this.segDirScratch.z * this.segDirScratch.z;

    let bestProp: PhysicalProp | null = null;
    let bestT = 2.0;

    for (let i = 0; i < this.props.length; i++) {
      const p = this.props[i];
      if (p.state === 'shattered' || p.state === 'fallen') continue;

      const dx = p.pos.x - start.x;
      const dz = p.pos.z - start.z;
      const dot = dx * this.segDirScratch.x + dz * this.segDirScratch.z;
      const t = lenXZSq > 0.00001 ? Math.max(0, Math.min(1, dot / lenXZSq)) : 0;

      this.closestScratch.copy(start).addScaledVector(this.segDirScratch, t);

      if (this.closestScratch.y > p.pos.y + p.height + shellRadius) continue;
      if (this.closestScratch.y < p.pos.y - shellRadius) continue;

      const distX = this.closestScratch.x - p.pos.x;
      const distZ = this.closestScratch.z - p.pos.z;
      const hitRad = p.radius + shellRadius;
      if (distX * distX + distZ * distZ <= hitRad * hitRad && t < bestT) {
        bestT = t;
        bestProp = p;
        outHit.copy(this.closestScratch);
      }
    }

    if (!bestProp) return false;

    if (applyHitImpulse) {
      const dirLen = this.segDirScratch.length() || 1;
      const hitNx = this.segDirScratch.x / dirLen;
      const hitNz = this.segDirScratch.z / dirLen;

      if (bestProp.damageTarget && this.damageSystem && bestProp.damageTarget.alive) {
        this.damageSystem.applyPointDamage(bestProp.damageTarget, hitDamage, outHit);
      } else {
        bestProp.hp -= hitDamage;
        if (!bestProp.anchored) {
          const kick = Math.max(1.2, 4.8 / bestProp.mass);
          bestProp.vx += hitNx * kick;
          bestProp.vz += hitNz * kick;
          bestProp.vy = Math.max(bestProp.vy, 0.8);
          bestProp.angVel += (Math.random() - 0.5) * 3.5;
          bestProp.moving = true;
        } else {
          bestProp.tiltVx += hitNz * 1.4;
          bestProp.tiltVz -= hitNx * 1.4;
          bestProp.moving = true;
        }

        if (bestProp.hp <= 0) {
          if (bestProp.anchored && bestProp.state === 'intact') {
            this.triggerAnchorTopple(bestProp, hitNx, hitNz, 4.4, debris, effectsPool);
          } else {
            this.shatterProp(bestProp, hitNx * 7, hitNz * 7, debris, effectsPool, true);
          }
        }
      }
    }

    return true;
  }

  public isPointBlockedByHeavyProp(x: number, z: number, radius: number): boolean {
    for (let i = 0; i < this.props.length; i++) {
      const p = this.props[i];
      if (p.state === 'shattered' || p.state === 'fallen') continue;
      if (
        p.kind !== 'barrier' &&
        p.kind !== 'stele_pillar' &&
        p.kind !== 'street_clock' &&
        p.kind !== 'weak_barricade'
      ) {
        continue;
      }
      const dx = x - p.pos.x;
      const dz = z - p.pos.z;
      const minD = radius + p.radius;
      if (dx * dx + dz * dz < minD * minD) {
        return true;
      }
    }
    return false;
  }

  /**
   * Tank vs all map props:
   * - Gentle contact: pushes crates/barrels/barriers/rubble along impact normal or bends poles.
   * - High-speed ram OR sustained pressure: shatters props into Teardown voxel debris!
   */
  public interactWithTank(
    tankPos: THREE.Vector3,
    tankRadius: number,
    tankVx: number,
    tankVz: number,
    tankSpeed: number,
    dt: number,
    debris: TeardownDebrisSystem,
    effectsPool: EffectsPool,
    onCrushBump: (intensity: number) => void
  ): number {
    let speedMult = 1.0;
    const absSpeed = Math.abs(tankSpeed);
    const velLen = Math.hypot(tankVx, tankVz);
    const stepDt = Math.min(0.05, Math.max(0.001, dt));

    for (let i = 0; i < this.props.length; i++) {
      const p = this.props[i];
      if (p.state === 'shattered') continue;
      if (p.pushCooldown > 0) {
        p.pushCooldown = Math.max(0, p.pushCooldown - stepDt);
      }

      if (p.state === 'falling') continue;

      if (p.state === 'fallen') {
        // Driving over a fallen lamp/clock/stele crushes it into splinters/chunks
        const midX = p.pos.x + p.fallDirX * (p.height * 0.45);
        const midZ = p.pos.z + p.fallDirZ * (p.height * 0.45);
        const dx = midX - tankPos.x;
        const dz = midZ - tankPos.z;
        const r = tankRadius + 1.1;
        if (dx * dx + dz * dz < r * r && absSpeed > 3.5) {
          this.shatterProp(p, tankVx, tankVz, debris, effectsPool, true);
          onCrushBump(0.24);
          speedMult = Math.min(speedMult, 0.95);
        }
        continue;
      }

      const dx = p.pos.x - tankPos.x;
      const dz = p.pos.z - tankPos.z;
      const hitR = tankRadius + p.radius;
      const distSq = dx * dx + dz * dz;

      if (distSq >= hitR * hitR) {
        p.pressureAccum = Math.max(0, p.pressureAccum - stepDt * 1.4);
        continue;
      }

      const dist = Math.max(0.1, Math.sqrt(distSq));
      let nx = dx / dist;
      let nz = dz / dist;
      if (velLen > 0.6) {
        const vxNorm = tankVx / velLen;
        const vzNorm = tankVz / velLen;
        // Blend radial separation with tank travel vector for crisp forward pushing
        nx = nx * 0.68 + vxNorm * 0.32;
        nz = nz * 0.68 + vzNorm * 0.32;
        const nLen = Math.hypot(nx, nz) || 1;
        nx /= nLen;
        nz /= nLen;
      }

      const overlap = hitR - dist;
      const crushMultiplier = p.pinnedLastStep ? 2.6 : 1.0;
      p.pressureAccum += stepDt * (1.2 + absSpeed * 0.48 + overlap * 2.2) * crushMultiplier;

      const strongRam = absSpeed >= p.breakSpeed;
      const sustainedCrush = p.pressureAccum >= p.pressureLimit && (absSpeed > 1.1 || overlap > 0.14);
      const rolledUnder = !p.anchored && dist < tankRadius * 0.72 && absSpeed > 3.6;

      if (strongRam || sustainedCrush || rolledUnder) {
        if (p.anchored) {
          if (absSpeed >= p.breakSpeed * 1.65) {
            this.shatterProp(p, tankVx, tankVz, debris, effectsPool, true);
            onCrushBump(0.45);
            speedMult = Math.min(speedMult, 0.91);
          } else {
            this.triggerAnchorTopple(
              p,
              nx,
              nz,
              3.4 + Math.min(4.2, absSpeed * 0.38),
              debris,
              effectsPool
            );
            onCrushBump(0.32);
            speedMult = Math.min(speedMult, 0.93);
          }
        } else {
          this.shatterProp(p, tankVx, tankVz, debris, effectsPool, true);
          onCrushBump(p.explosive ? 0.56 : Math.min(0.45, 0.18 + p.mass * 0.08));
          speedMult = Math.min(speedMult, p.mass > 2.5 ? 0.89 : 0.95);
        }
        continue;
      }

      // Gentle push / tilt interaction
      if (p.anchored) {
        // Elastic flex + sparks/dust warning before snapping
        p.tiltVx += (nz * (1.8 + absSpeed * 0.35) - p.tiltX * 18) * stepDt * 6;
        p.tiltVz += (-nx * (1.8 + absSpeed * 0.35) - p.tiltZ * 18) * stepDt * 6;
        p.moving = true;

        // Tank feels firm resistance until post yields
        const pushBack = Math.min(0.35, overlap * 0.55);
        tankPos.x -= nx * pushBack;
        tankPos.z -= nz * pushBack;
        speedMult = Math.min(speedMult, 0.86);
      } else {
        // Movable rigid prop: slide forward cleanly out of tank tracks!
        const pushFactor = Math.min(1.15, 0.82 / Math.max(0.65, Math.sqrt(p.mass)));
        const slideDist = overlap * (0.9 + pushFactor * 0.35);
        p.pos.x += nx * slideDist;
        p.pos.z += nz * slideDist;

        const targetVx = nx * Math.max(absSpeed * 1.15, 3.2) * pushFactor;
        const targetVz = nz * Math.max(absSpeed * 1.15, 3.2) * pushFactor;
        p.vx = p.vx * 0.35 + targetVx * 0.65;
        p.vz = p.vz * 0.35 + targetVz * 0.65;
        p.vy = Math.max(p.vy, 0.35 + absSpeed * 0.14);

        const cross = dx * tankVz - dz * tankVx;
        p.angVel += THREE.MathUtils.clamp(cross * 0.45 / p.mass, -6, 6);
        p.tiltVx += nz * (0.9 + absSpeed * 0.25);
        p.tiltVz -= nx * (0.9 + absSpeed * 0.25);
        p.moving = true;

        if (p.pushCooldown <= 0 && absSpeed > 1.8) {
          p.pushCooldown = 0.25;
          onCrushBump(Math.min(0.14, p.mass * 0.04));
        }

        // Slight tank pushback / slowdown weighted by object mass
        const tankResist = Math.min(0.22, overlap * 0.15 * p.mass * 0.25);
        tankPos.x -= nx * tankResist;
        tankPos.z -= nz * tankResist;
        speedMult = Math.min(speedMult, Math.max(0.84, 1.0 - p.mass * 0.032));

        this.syncProp(p);
      }
    }

    this.flushMatrices();
    return speedMult;
  }

  private triggerAnchorTopple(
    p: PhysicalProp,
    dirX: number,
    dirZ: number,
    fallVel: number,
    debris?: TeardownDebrisSystem,
    effectsPool?: EffectsPool
  ): void {
    p.state = 'falling';
    p.fallDirX = dirX;
    p.fallDirZ = dirZ;
    p.fallVel = fallVel;
    p.moving = true;

    if (p.kind === 'lamp' || p.kind === 'street_clock') {
      effectsPool?.spawnTracerSpark(p.pos);
    }
    if (debris) {
      const count = p.kind === 'stele_pillar' ? 8 : 5;
      for (let k = 0; k < count; k++) {
        debris.spawnVoxelChunk(
          p.pos.x + (Math.random() - 0.5) * 0.8,
          0.6 + Math.random() * 1.4,
          p.pos.z + (Math.random() - 0.5) * 0.8,
          dirX * (3 + Math.random() * 4) + (Math.random() - 0.5) * 4,
          2.5 + Math.random() * 4,
          dirZ * (3 + Math.random() * 4) + (Math.random() - 0.5) * 4,
          0.24,
          0.24,
          0.24,
          p.primaryColor,
          12.0
        );
      }
    }
  }

  public shatterProp(
    p: PhysicalProp,
    impactVx: number,
    impactVz: number,
    debris?: TeardownDebrisSystem,
    effectsPool?: EffectsPool,
    notifyDamageSystem = true
  ): void {
    if (p.state === 'shattered') return;
    p.state = 'shattered';
    p.moving = false;
    this.syncProp(p);

    if (notifyDamageSystem && p.damageTarget && p.damageTarget.alive && this.damageSystem) {
      // Marks DamageableEntity destroyed cleanly and updates destroyedTargets count
      this.damageSystem.applyPointDamage(p.damageTarget, p.damageTarget.hp + 100, p.pos);
    } else if (p.damageTarget && p.damageTarget.alive) {
      p.damageTarget.alive = false;
    }

    const chunkCount =
      p.kind === 'barrier' || p.kind === 'stele_pillar'
        ? 12
        : p.kind === 'weak_barricade'
          ? 10
          : p.kind === 'rubble'
            ? 6
            : 8;

    const baseSize = p.kind === 'rubble' ? 0.28 : p.kind === 'lamp' ? 0.2 : 0.36;

    if (debris) {
      for (let i = 0; i < chunkCount; i++) {
        const col = i % 3 === 0 ? p.secondaryColor : p.primaryColor;
        const jitter = (Math.random() - 0.5) * 1.2;
        debris.spawnVoxelChunk(
          p.pos.x + jitter,
          p.pos.y + 0.4 + Math.random() * Math.min(2.2, p.height * 0.7),
          p.pos.z + (Math.random() - 0.5) * 1.2,
          impactVx * 0.55 + (Math.random() - 0.5) * 8.5,
          3.2 + Math.random() * 6.5,
          impactVz * 0.55 + (Math.random() - 0.5) * 8.5,
          baseSize + Math.random() * 0.18,
          baseSize * (0.8 + Math.random() * 0.4),
          baseSize + Math.random() * 0.18,
          col,
          14.0
        );
      }
    }

    if (p.explosive) {
      effectsPool?.spawnExplosion(p.pos, 5.4, 14);
      this.damageSystem?.applyRadialDamage(p.pos, MAX_DAMAGE_BARREL_RADIUS, BARREL_RADIAL_DAMAGE);
    } else if (p.kind === 'lamp' || p.kind === 'street_clock') {
      effectsPool?.spawnTracerSpark(p.pos);
    }
  }

  public applyExplosion(
    center: THREE.Vector3,
    blastRadius: number,
    maxDamage: number,
    debris: TeardownDebrisSystem,
    effectsPool?: EffectsPool
  ): void {
    const r = blastRadius + 1.8;
    const rSq = r * r;

    for (let i = 0; i < this.props.length; i++) {
      const p = this.props[i];
      if (p.state === 'shattered') continue;

      const dx = p.pos.x - center.x;
      const dz = p.pos.z - center.z;
      const distSq = dx * dx + dz * dz;
      if (distSq > rSq) continue;

      const dist = Math.max(0.2, Math.sqrt(distSq));
      const nx = dx / dist;
      const nz = dz / dist;
      const falloff = Math.max(0.2, 1 - dist / r);
      const dmg = maxDamage * falloff;

      if (p.damageTarget && p.damageTarget.alive && this.damageSystem) {
        this.damageSystem.applyPointDamage(p.damageTarget, dmg, center);
      } else {
        p.hp -= dmg;
        if (p.hp <= 0 || dist < blastRadius * 0.52) {
          if (p.anchored && p.state === 'intact' && dist > blastRadius * 0.45) {
            this.triggerAnchorTopple(p, nx, nz, 4.8, debris, effectsPool);
          } else {
            this.shatterProp(p, nx * 12, nz * 12, debris, effectsPool, true);
          }
        } else if (!p.anchored) {
          const impulse = (11.5 * falloff) / Math.sqrt(p.mass);
          p.vx += nx * impulse;
          p.vz += nz * impulse;
          p.vy = Math.max(p.vy, 3.2 * falloff);
          p.angVel += (Math.random() - 0.5) * 7;
          p.moving = true;
        }
      }
    }

    this.flushMatrices();
  }

  public update(
    dt: number,
    worldHalfBound: number,
    buildings: VoxelBuildingSystem,
    worldMinX = -worldHalfBound
  ): void {
    const stepDt = Math.min(0.05, Math.max(0.001, dt));
    const gravity = 22.0;
    const friction = Math.exp(-5.4 * stepDt);
    const angFriction = Math.exp(-4.8 * stepDt);

    for (let i = 0; i < this.props.length; i++) {
      const p = this.props[i];
      if (p.state === 'shattered') continue;

      p.pinnedLastStep = false;

      if (p.anchored) {
        if (p.state === 'falling') {
          const targetAngle = Math.PI * 0.48;
          p.fallVel += (5.8 + Math.sin(p.fallAngle) * 7.8) * stepDt;
          p.fallAngle += p.fallVel * stepDt;

          if (p.fallAngle >= targetAngle) {
            p.fallAngle = targetAngle;
            if (Math.abs(p.fallVel) > 2.6) {
              p.fallVel = -Math.abs(p.fallVel) * 0.24;
            } else {
              p.fallVel = 0;
              p.state = 'fallen';
              p.moving = false;
            }
          }
          this.syncProp(p);
          continue;
        }

        // Elastic tilt wobble decay for standing poles
        if (
          Math.abs(p.tiltX) > 0.002 ||
          Math.abs(p.tiltZ) > 0.002 ||
          Math.abs(p.tiltVx) > 0.01 ||
          Math.abs(p.tiltVz) > 0.01
        ) {
          const k = 32;
          const c = 6.5;
          p.tiltVx += (-p.tiltX * k - p.tiltVx * c) * stepDt;
          p.tiltVz += (-p.tiltZ * k - p.tiltVz * c) * stepDt;
          p.tiltX = THREE.MathUtils.clamp(p.tiltX + p.tiltVx * stepDt, -0.35, 0.35);
          p.tiltZ = THREE.MathUtils.clamp(p.tiltZ + p.tiltVz * stepDt, -0.35, 0.35);
          this.syncProp(p);
        } else if (p.moving) {
          p.tiltX = 0;
          p.tiltZ = 0;
          p.tiltVx = 0;
          p.tiltVz = 0;
          p.moving = false;
          this.syncProp(p);
        }
        continue;
      }

      if (!p.moving) continue;

      const prevX = p.pos.x;
      const prevZ = p.pos.z;

      p.pos.x += p.vx * stepDt;
      p.pos.z += p.vz * stepDt;
      p.yaw += p.angVel * stepDt;

      // Gravity & bounce
      if (p.pos.y > p.initY || p.vy > 0.01) {
        p.vy -= gravity * stepDt;
        p.pos.y += p.vy * stepDt;
        if (p.pos.y <= p.initY) {
          p.pos.y = p.initY;
          if (Math.abs(p.vy) > 2.2) {
            p.vy = Math.abs(p.vy) * 0.26;
          } else {
            p.vy = 0;
          }
        }
      }

      // Tilt spring settle
      p.tiltVx += (-p.tiltX * 26 - p.tiltVx * 7.2) * stepDt;
      p.tiltVz += (-p.tiltZ * 26 - p.tiltVz * 7.2) * stepDt;
      p.tiltX = THREE.MathUtils.clamp(p.tiltX + p.tiltVx * stepDt, -0.45, 0.45);
      p.tiltZ = THREE.MathUtils.clamp(p.tiltZ + p.tiltVz * stepDt, -0.45, 0.45);

      // Keep inside arena bounds
      const minCoordX = worldMinX + 1.2;
      const maxCoord = worldHalfBound - 1.2;
      if (p.pos.x < minCoordX || p.pos.x > maxCoord) {
        p.pos.x = THREE.MathUtils.clamp(p.pos.x, minCoordX, maxCoord);
        p.vx *= -0.35;
        p.pinnedLastStep = true;
      }
      if (p.pos.z < -maxCoord || p.pos.z > maxCoord) {
        p.pos.z = THREE.MathUtils.clamp(p.pos.z, -maxCoord, maxCoord);
        p.vz *= -0.35;
        p.pinnedLastStep = true;
      }

      // Bounce/slide off intact voxel buildings
      if (buildings.isPointBlocked(p.pos.x, p.pos.z, p.radius * 0.9)) {
        p.pos.x = prevX;
        p.pos.z = prevZ;
        p.vx *= -0.28;
        p.vz *= -0.28;
        p.pinnedLastStep = true;
      }

      // Lightweight prop-vs-prop transfer for moving movable props
      for (let j = 0; j < this.props.length; j++) {
        if (i === j) continue;
        const other = this.props[j];
        if (other.state === 'shattered' || other.state === 'fallen') continue;
        const dx = other.pos.x - p.pos.x;
        const dz = other.pos.z - p.pos.z;
        const minDist = p.radius + other.radius;
        const dSq = dx * dx + dz * dz;
        if (dSq < minDist * minDist && dSq > 0.0001) {
          const d = Math.sqrt(dSq);
          const nx = dx / d;
          const nz = dz / d;
          const push = (minDist - d) * 0.5;
          if (!other.anchored) {
            p.pos.x -= nx * push;
            p.pos.z -= nz * push;
            other.pos.x += nx * push;
            other.pos.z += nz * push;
            const transfer = Math.min(0.85, p.mass / Math.max(0.5, other.mass)) * 0.45;
            other.vx += p.vx * transfer + nx * 1.2;
            other.vz += p.vz * transfer + nz * 1.2;
            other.moving = true;
            this.syncProp(other);
          } else {
            p.pos.x -= nx * push * 1.5;
            p.pos.z -= nz * push * 1.5;
            p.vx *= -0.35;
            p.vz *= -0.35;
            p.pinnedLastStep = true;
          }
        }
      }

      p.vx *= friction;
      p.vz *= friction;
      p.angVel *= angFriction;

      const settled =
        p.vx * p.vx + p.vz * p.vz < 0.015 &&
        Math.abs(p.angVel) < 0.04 &&
        p.vy === 0 &&
        Math.abs(p.tiltX) < 0.01 &&
        Math.abs(p.tiltZ) < 0.01;

      if (settled) {
        p.vx = 0;
        p.vz = 0;
        p.angVel = 0;
        p.tiltX = 0;
        p.tiltZ = 0;
        p.tiltVx = 0;
        p.tiltVz = 0;
        p.moving = false;
      }

      this.syncProp(p);
    }

    this.flushMatrices();
  }

  public getProps(): readonly PhysicalProp[] {
    return this.props;
  }

  public reset(): void {
    for (let i = 0; i < this.props.length; i++) {
      const p = this.props[i];
      p.pos.set(p.initX, p.initY, p.initZ);
      p.vx = 0;
      p.vy = 0;
      p.vz = 0;
      p.yaw = p.initYaw;
      p.angVel = 0;
      p.tiltX = 0;
      p.tiltZ = 0;
      p.tiltVx = 0;
      p.tiltVz = 0;
      p.fallAngle = 0;
      p.fallVel = 0;
      p.pressureAccum = 0;
      p.hp = p.maxHp;
      p.state = 'intact';
      p.moving = false;
      p.pinnedLastStep = false;
      p.pushCooldown = 0;

      if (p.damageTarget) {
        p.damageTarget.hp = p.maxHp;
        p.damageTarget.alive = true;
      }
    }
    this.syncAll();
  }

  public dispose(): void {
    for (const g of this.geometries) g.dispose();
    for (const m of this.materials) m.dispose();
  }
}
