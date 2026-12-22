import * as THREE from 'three';
import { EffectsPool } from '../combat/EffectsPool';
import { TeardownDebrisSystem } from './TeardownDebrisSystem';
import { VoxelBuildingSystem } from './VoxelBuildingSystem';

export type WreckVehicleVariant =
  | 'sedan'
  | 'suv'
  | 'bukhanka'
  | 'gazelle'
  | 'paz_bus'
  | 'kamaz';

export interface WreckCarSpec {
  x: number;
  z: number;
  yaw: number;
  color: number;
  variant?: WreckVehicleVariant;
  accentColor?: number;
  flipped?: boolean;
  burning?: boolean;
}

interface VehicleDimensions {
  chassisW: number;
  chassisH: number;
  chassisL: number;
  roofW: number;
  roofH: number;
  roofL: number;
  roofZ: number;
  hasHood: boolean;
  hoodZ: number;
  hoodL: number;
  wheelRadius: number;
  wheelOffsetX: number;
  wheelOffsetZ: number;
  hitHalfW: number;
  hitHalfL: number;
  hitMaxY: number;
}

function getDimensions(variant: WreckVehicleVariant): VehicleDimensions {
  switch (variant) {
    case 'paz_bus':
      return {
        chassisW: 2.48,
        chassisH: 1.25,
        chassisL: 6.9,
        roofW: 2.38,
        roofH: 1.05,
        roofL: 6.75,
        roofZ: 0,
        hasHood: false,
        hoodZ: 0,
        hoodL: 0.4,
        wheelRadius: 0.48,
        wheelOffsetX: 1.16,
        wheelOffsetZ: 2.15,
        hitHalfW: 1.35,
        hitHalfL: 3.55,
        hitMaxY: 2.65
      };
    case 'kamaz':
      return {
        chassisW: 2.38,
        chassisH: 1.0,
        chassisL: 6.3,
        roofW: 2.28,
        roofH: 1.28,
        roofL: 1.85,
        roofZ: -2.05,
        hasHood: false,
        hoodZ: 0,
        hoodL: 0.5,
        wheelRadius: 0.5,
        wheelOffsetX: 1.15,
        wheelOffsetZ: 2.05,
        hitHalfW: 1.32,
        hitHalfL: 3.25,
        hitMaxY: 2.55
      };
    case 'bukhanka':
      return {
        chassisW: 2.06,
        chassisH: 1.05,
        chassisL: 4.55,
        roofW: 1.98,
        roofH: 0.78,
        roofL: 4.35,
        roofZ: 0.05,
        hasHood: false,
        hoodZ: 0,
        hoodL: 0.4,
        wheelRadius: 0.41,
        wheelOffsetX: 0.98,
        wheelOffsetZ: 1.35,
        hitHalfW: 1.18,
        hitHalfL: 2.35,
        hitMaxY: 2.15
      };
    case 'gazelle':
      return {
        chassisW: 2.12,
        chassisH: 1.08,
        chassisL: 5.35,
        roofW: 2.02,
        roofH: 0.92,
        roofL: 3.85,
        roofZ: 0.55,
        hasHood: true,
        hoodZ: -2.02,
        hoodL: 1.15,
        wheelRadius: 0.4,
        wheelOffsetX: 1.02,
        wheelOffsetZ: 1.72,
        hitHalfW: 1.2,
        hitHalfL: 2.75,
        hitMaxY: 2.32
      };
    case 'suv':
      return {
        chassisW: 2.14,
        chassisH: 0.82,
        chassisL: 4.55,
        roofW: 1.86,
        roofH: 0.68,
        roofL: 2.75,
        roofZ: 0.35,
        hasHood: true,
        hoodZ: -1.52,
        hoodL: 1.32,
        wheelRadius: 0.41,
        wheelOffsetX: 1.04,
        wheelOffsetZ: 1.44,
        hitHalfW: 1.2,
        hitHalfL: 2.35,
        hitMaxY: 1.85
      };
    case 'sedan':
    default:
      return {
        chassisW: 2.04,
        chassisH: 0.66,
        chassisL: 4.25,
        roofW: 1.74,
        roofH: 0.56,
        roofL: 2.05,
        roofZ: 0.14,
        hasHood: true,
        hoodZ: -1.42,
        hoodL: 1.32,
        wheelRadius: 0.36,
        wheelOffsetX: 1.0,
        wheelOffsetZ: 1.35,
        hitHalfW: 1.15,
        hitHalfL: 2.2,
        hitMaxY: 1.65
      };
  }
}

interface WreckCarState {
  spec: WreckCarSpec;
  variant: WreckVehicleVariant;
  dims: VehicleDimensions;
  initPitch: number;
  initRoll: number;
  initY: number;
  x: number;
  y: number;
  z: number;
  vx: number;
  vy: number;
  vz: number;
  yaw: number;
  angVel: number;
  pitch: number;
  roll: number;
  pitchVel: number;
  rollVel: number;
  crushLevel: number;
  hasHood: boolean;
  hasFrontBumper: boolean;
  hasLeftDoor: boolean;
  hasRightDoor: boolean;
  wheelsAttached: [boolean, boolean, boolean, boolean];
  activePhysics: boolean;
  impactCooldown: number;
}

/**
 * Physical, ram-able, crushable abandoned Soviet & modern vehicles (PAZ bus, Bukhanka,
 * GAZelle, KamAZ, taxis, SUVs, flipped/burnt wrecks) with detachable modular parts.
 */
export class VehicleWreckSystem {
  public readonly group = new THREE.Group();

  private readonly cars: WreckCarState[] = [];
  private readonly geometries: THREE.BufferGeometry[] = [];
  private readonly materials: THREE.Material[] = [];

  private readonly chassisInst: THREE.InstancedMesh;
  private readonly hoodInst: THREE.InstancedMesh;
  private readonly cabinInst: THREE.InstancedMesh;
  private readonly trimInst: THREE.InstancedMesh;
  private readonly doorInst: THREE.InstancedMesh;
  private readonly wheelInst: THREE.InstancedMesh;

  private readonly parentScratch = new THREE.Object3D();
  private readonly childScratch = new THREE.Object3D();
  private readonly colorScratch = new THREE.Color();
  private readonly trimColorScratch = new THREE.Color();
  private readonly zeroMatrix = new THREE.Matrix4().makeScale(0, 0, 0);

  constructor(specs: readonly WreckCarSpec[]) {
    this.parentScratch.add(this.childScratch);

    const unitBox = new THREE.BoxGeometry(1, 1, 1);
    const wheelGeo = new THREE.CylinderGeometry(0.36, 0.36, 0.28, 8);
    wheelGeo.rotateZ(Math.PI * 0.5);
    this.geometries.push(unitBox, wheelGeo);

    const paintMat = new THREE.MeshLambertMaterial({ color: 0xffffff });
    const glassMat = new THREE.MeshLambertMaterial({ color: 0x16232e });
    const trimMat = new THREE.MeshLambertMaterial({ color: 0xffffff });
    const tireMat = new THREE.MeshLambertMaterial({ color: 0x16181a });
    this.materials.push(paintMat, glassMat, trimMat, tireMat);

    const n = Math.max(1, specs.length);
    this.chassisInst = new THREE.InstancedMesh(unitBox, paintMat, n);
    this.hoodInst = new THREE.InstancedMesh(unitBox, paintMat, n);
    this.cabinInst = new THREE.InstancedMesh(unitBox, glassMat, n);
    this.trimInst = new THREE.InstancedMesh(unitBox, trimMat, n);
    this.doorInst = new THREE.InstancedMesh(unitBox, paintMat, n * 2);
    this.wheelInst = new THREE.InstancedMesh(wheelGeo, tireMat, n * 4);

    this.chassisInst.castShadow = true;
    this.chassisInst.receiveShadow = true;
    this.chassisInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.hoodInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.cabinInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.trimInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.doorInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.wheelInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);

    for (let i = 0; i < specs.length; i++) {
      const s = specs[i];
      const variant = s.variant ?? 'sedan';
      const dims = getDimensions(variant);
      const isFlipped = Boolean(s.flipped);
      const initRoll = isFlipped ? Math.PI * 0.48 : 0;
      const initY = isFlipped ? 0.85 : 0;
      this.cars.push({
        spec: s,
        variant,
        dims,
        initPitch: 0,
        initRoll,
        initY,
        x: s.x,
        y: initY,
        z: s.z,
        vx: 0,
        vy: 0,
        vz: 0,
        yaw: s.yaw,
        angVel: 0,
        pitch: 0,
        roll: initRoll,
        pitchVel: 0,
        rollVel: 0,
        crushLevel: s.burning ? 0.14 : 0,
        hasHood: dims.hasHood,
        hasFrontBumper: true,
        hasLeftDoor: true,
        hasRightDoor: true,
        wheelsAttached: [true, true, true, true],
        activePhysics: false,
        impactCooldown: 0
      });
    }

    this.syncAllInstances();
    this.group.add(
      this.chassisInst,
      this.hoodInst,
      this.cabinInst,
      this.trimInst,
      this.doorInst,
      this.wheelInst
    );
  }

  public getBurningFireSpots(): { x: number; y: number; z: number; scale: number }[] {
    const out: { x: number; y: number; z: number; scale: number }[] = [];
    for (let i = 0; i < this.cars.length; i++) {
      const c = this.cars[i];
      if (!c.spec.burning) continue;
      // Offset flame slightly toward engine/cab or cargo bed
      const offsetFwd = c.variant === 'kamaz' ? 1.1 : c.variant === 'paz_bus' ? -2.2 : -1.2;
      const fx = c.x - Math.sin(c.yaw) * offsetFwd;
      const fz = c.z - Math.cos(c.yaw) * offsetFwd;
      const fy = c.variant === 'paz_bus' || c.variant === 'kamaz' ? 1.45 : 0.95;
      out.push({ x: fx, y: fy, z: fz, scale: c.variant === 'paz_bus' ? 1.35 : 1.05 });
    }
    return out;
  }

  private syncAllInstances(): void {
    for (let i = 0; i < this.cars.length; i++) {
      this.syncCarInstance(i);
    }
    this.markAllDirty();
  }

  private markAllDirty(): void {
    this.chassisInst.instanceMatrix.needsUpdate = true;
    if (this.chassisInst.instanceColor) this.chassisInst.instanceColor.needsUpdate = true;
    this.hoodInst.instanceMatrix.needsUpdate = true;
    if (this.hoodInst.instanceColor) this.hoodInst.instanceColor.needsUpdate = true;
    this.cabinInst.instanceMatrix.needsUpdate = true;
    this.trimInst.instanceMatrix.needsUpdate = true;
    if (this.trimInst.instanceColor) this.trimInst.instanceColor.needsUpdate = true;
    this.doorInst.instanceMatrix.needsUpdate = true;
    if (this.doorInst.instanceColor) this.doorInst.instanceColor.needsUpdate = true;
    this.wheelInst.instanceMatrix.needsUpdate = true;
  }

  private syncCarInstance(idx: number): void {
    const c = this.cars[idx];
    const crush = c.crushLevel;
    const d = c.dims;

    const chassisScaleY = THREE.MathUtils.lerp(d.chassisH, d.chassisH * 0.42, crush);
    const chassisScaleX = THREE.MathUtils.lerp(d.chassisW, d.chassisW * 1.14, crush);
    const chassisScaleZ = THREE.MathUtils.lerp(d.chassisL, d.chassisL * 1.04, crush);
    const roofScaleY = THREE.MathUtils.lerp(d.roofH, d.roofH * 0.22, crush);
    const roofScaleX = THREE.MathUtils.lerp(d.roofW, d.roofW * 1.12, crush);
    const roofScaleZ = THREE.MathUtils.lerp(d.roofL, d.roofL * 1.05, crush);

    const chassisCenterY = d.wheelRadius * 0.65 + chassisScaleY * 0.5 + (1 - crush) * 0.08;
    const cabinCenterY = chassisCenterY + chassisScaleY * 0.46 + roofScaleY * 0.45;

    this.parentScratch.position.set(c.x, c.y, c.z);
    this.parentScratch.rotation.set(c.pitch, c.yaw, c.roll);
    this.parentScratch.updateMatrixWorld(true);

    const charFactor = c.spec.burning ? 0.78 : 1.0;
    const shade = (1 - crush * 0.42) * charFactor;
    const baseHex = c.spec.color;
    this.colorScratch.setRGB(
      (((baseHex >> 16) & 255) * shade) / 255,
      (((baseHex >> 8) & 255) * shade) / 255,
      ((baseHex & 255) * shade) / 255
    );

    this.childScratch.position.set(0, chassisCenterY, 0);
    this.childScratch.rotation.set(0, 0, 0);
    this.childScratch.scale.set(chassisScaleX, chassisScaleY, chassisScaleZ);
    this.childScratch.updateMatrixWorld(true);
    this.chassisInst.setMatrixAt(idx, this.childScratch.matrixWorld);
    this.chassisInst.setColorAt(idx, this.colorScratch);

    // Cabin / greenhouse / upper bus shell
    this.childScratch.position.set(0, cabinCenterY, d.roofZ);
    this.childScratch.rotation.set(0, 0, crush * 0.08);
    this.childScratch.scale.set(roofScaleX, roofScaleY, roofScaleZ);
    this.childScratch.updateMatrixWorld(true);
    this.cabinInst.setMatrixAt(idx, this.childScratch.matrixWorld);

    // Trim / Cargo bed / Bus roof cap / Taxi beacon / Police stripe
    if (c.variant === 'kamaz') {
      // Wooden slatted flatbed + cargo crates behind cab
      this.childScratch.position.set(0, chassisCenterY + chassisScaleY * 0.52, 1.05);
      this.childScratch.rotation.set(0, 0, 0);
      this.childScratch.scale.set(2.3, 0.72, 3.85);
      this.childScratch.updateMatrixWorld(true);
      this.trimInst.setMatrixAt(idx, this.childScratch.matrixWorld);
      this.trimColorScratch.setHex(c.spec.accentColor ?? 0x6d563a);
      this.trimInst.setColorAt(idx, this.trimColorScratch);
    } else if (c.variant === 'paz_bus' || c.variant === 'bukhanka' || c.variant === 'gazelle') {
      // Painted roof cap
      this.childScratch.position.set(0, cabinCenterY + roofScaleY * 0.46, d.roofZ);
      this.childScratch.rotation.set(0, 0, crush * 0.05);
      this.childScratch.scale.set(roofScaleX * 1.02, 0.16, roofScaleZ * 0.98);
      this.childScratch.updateMatrixWorld(true);
      this.trimInst.setMatrixAt(idx, this.childScratch.matrixWorld);
      this.trimColorScratch.setHex(c.spec.accentColor ?? c.spec.color);
      this.trimInst.setColorAt(idx, this.trimColorScratch);
    } else if (c.spec.accentColor !== undefined) {
      // Roof taxi sign / police lightbar / painted roof cap
      this.childScratch.position.set(0, cabinCenterY + roofScaleY * 0.56, d.roofZ - 0.15);
      this.childScratch.rotation.set(0, 0, 0);
      this.childScratch.scale.set(0.75, 0.18, 0.34);
      this.childScratch.updateMatrixWorld(true);
      this.trimInst.setMatrixAt(idx, this.childScratch.matrixWorld);
      this.trimColorScratch.setHex(c.spec.accentColor);
      this.trimInst.setColorAt(idx, this.trimColorScratch);
    } else {
      this.trimInst.setMatrixAt(idx, this.zeroMatrix);
    }

    // Front hood (for sedans, SUVs, GAZelles)
    if (c.hasHood) {
      this.childScratch.position.set(0, chassisCenterY + chassisScaleY * 0.46, d.hoodZ);
      this.childScratch.rotation.set(crush * -0.22, 0, 0);
      this.childScratch.scale.set(d.chassisW * 0.86, 0.14, d.hoodL);
      this.childScratch.updateMatrixWorld(true);
      this.hoodInst.setMatrixAt(idx, this.childScratch.matrixWorld);
      this.hoodInst.setColorAt(idx, this.colorScratch);
    } else {
      this.hoodInst.setMatrixAt(idx, this.zeroMatrix);
    }

    // Side doors (slightly ajar on abandoned wrecks!)
    const ajar = c.variant === 'sedan' || c.variant === 'suv' ? 0.14 : 0.06;
    if (c.hasLeftDoor) {
      this.childScratch.position.set(-chassisScaleX * 0.5 - 0.03, chassisCenterY + 0.04, -0.05);
      this.childScratch.rotation.set(0, ajar + crush * 0.25, 0);
      this.childScratch.scale.set(0.11, chassisScaleY * 0.88, 1.15);
      this.childScratch.updateMatrixWorld(true);
      this.doorInst.setMatrixAt(idx * 2, this.childScratch.matrixWorld);
      this.doorInst.setColorAt(idx * 2, this.colorScratch);
    } else {
      this.doorInst.setMatrixAt(idx * 2, this.zeroMatrix);
    }

    if (c.hasRightDoor) {
      this.childScratch.position.set(chassisScaleX * 0.5 + 0.03, chassisCenterY + 0.04, -0.05);
      this.childScratch.rotation.set(0, -ajar - crush * 0.25, 0);
      this.childScratch.scale.set(0.11, chassisScaleY * 0.88, 1.15);
      this.childScratch.updateMatrixWorld(true);
      this.doorInst.setMatrixAt(idx * 2 + 1, this.childScratch.matrixWorld);
      this.doorInst.setColorAt(idx * 2 + 1, this.colorScratch);
    } else {
      this.doorInst.setMatrixAt(idx * 2 + 1, this.zeroMatrix);
    }

    // 4 wheels scaled to match vehicle size
    const wheelScale = d.wheelRadius / 0.36;
    const wheelOffsets: readonly [number, number][] = [
      [-d.wheelOffsetX, -d.wheelOffsetZ],
      [d.wheelOffsetX, -d.wheelOffsetZ],
      [-d.wheelOffsetX, d.wheelOffsetZ],
      [d.wheelOffsetX, d.wheelOffsetZ]
    ];
    for (let w = 0; w < 4; w++) {
      if (c.wheelsAttached[w]) {
        const [wx, wz] = wheelOffsets[w];
        this.childScratch.position.set(wx, d.wheelRadius * (1 - crush * 0.35), wz);
        this.childScratch.rotation.set(0, 0, crush * (wx < 0 ? 0.28 : -0.28));
        this.childScratch.scale.set(wheelScale, wheelScale, wheelScale);
        this.childScratch.updateMatrixWorld(true);
        this.wheelInst.setMatrixAt(idx * 4 + w, this.childScratch.matrixWorld);
      } else {
        this.wheelInst.setMatrixAt(idx * 4 + w, this.zeroMatrix);
      }
    }
  }

  private detachParts(
    c: WreckCarState,
    impulseX: number,
    impulseZ: number,
    intensity: number,
    debris: TeardownDebrisSystem
  ): void {
    if (c.hasFrontBumper && intensity > 0.22) {
      c.hasFrontBumper = false;
      debris.spawnCarPart(
        'bumper',
        c.x - Math.sin(c.yaw) * 2.0,
        0.55,
        c.z - Math.cos(c.yaw) * 2.0,
        impulseX * 0.7 + (Math.random() - 0.5) * 5,
        3.5 + Math.random() * 3.5,
        impulseZ * 0.7 + (Math.random() - 0.5) * 5,
        c.yaw,
        0x2a2e33
      );
    }
    if (c.hasHood && (c.crushLevel > 0.25 || intensity > 0.4)) {
      c.hasHood = false;
      debris.spawnCarPart(
        'hood',
        c.x - Math.sin(c.yaw) * 1.2,
        1.15,
        c.z - Math.cos(c.yaw) * 1.2,
        impulseX * 0.5 + (Math.random() - 0.5) * 6,
        5.5 + Math.random() * 4.5,
        impulseZ * 0.5 + (Math.random() - 0.5) * 6,
        c.yaw,
        c.spec.color
      );
    }
    if (c.hasLeftDoor && (c.crushLevel > 0.35 || intensity > 0.45)) {
      c.hasLeftDoor = false;
      debris.spawnCarPart(
        'door',
        c.x - Math.cos(c.yaw) * 1.1,
        0.85,
        c.z + Math.sin(c.yaw) * 1.1,
        impulseX * 0.4 - Math.cos(c.yaw) * 4.5,
        3.8 + Math.random() * 3.0,
        impulseZ * 0.4 + Math.sin(c.yaw) * 4.5,
        c.yaw,
        c.spec.color
      );
    }
    if (c.hasRightDoor && (c.crushLevel > 0.48 || intensity > 0.58)) {
      c.hasRightDoor = false;
      debris.spawnCarPart(
        'door',
        c.x + Math.cos(c.yaw) * 1.1,
        0.85,
        c.z - Math.sin(c.yaw) * 1.1,
        impulseX * 0.4 + Math.cos(c.yaw) * 4.5,
        3.8 + Math.random() * 3.0,
        impulseZ * 0.4 - Math.sin(c.yaw) * 4.5,
        c.yaw,
        c.spec.color
      );
    }

    let maxDetach = c.crushLevel > 0.65 ? 2 : 1;
    if (intensity > 0.3) {
      for (let w = 0; w < 4 && maxDetach > 0; w++) {
        if (c.wheelsAttached[w]) {
          c.wheelsAttached[w] = false;
          maxDetach--;
          const side = w % 2 === 0 ? -1 : 1;
          debris.spawnCarPart(
            'wheel',
            c.x + Math.cos(c.yaw) * side * 1.1,
            0.48,
            c.z - Math.sin(c.yaw) * side * 1.1,
            impulseX * 0.55 + Math.cos(c.yaw) * side * 5.2,
            3.2 + Math.random() * 3.5,
            impulseZ * 0.55 - Math.sin(c.yaw) * side * 5.2,
            c.yaw,
            0x16181a
          );
        }
      }
    }
  }

  public findSegmentHit(
    start: THREE.Vector3,
    end: THREE.Vector3,
    shellRadius: number,
    outHit: THREE.Vector3
  ): boolean {
    const dx = end.x - start.x;
    const dy = end.y - start.y;
    const dz = end.z - start.z;
    const steps = Math.max(1, Math.ceil(Math.hypot(dx, dy, dz) / 0.8));

    for (let s = 1; s <= steps; s++) {
      const t = s / steps;
      const px = start.x + dx * t;
      const py = start.y + dy * t;
      const pz = start.z + dz * t;
      if (py > 2.9) continue;

      for (let i = 0; i < this.cars.length; i++) {
        const c = this.cars[i];
        const rx = px - c.x;
        const rz = pz - c.z;
        const cos = Math.cos(-c.yaw);
        const sin = Math.sin(-c.yaw);
        const lx = rx * cos - rz * sin;
        const lz = rx * sin + rz * cos;
        if (
          Math.abs(lx) <= c.dims.hitHalfW + shellRadius &&
          Math.abs(lz) <= c.dims.hitHalfL + shellRadius &&
          py <= c.dims.hitMaxY * (1 - c.crushLevel * 0.5) + shellRadius
        ) {
          outHit.set(px, py, pz);
          return true;
        }
      }
    }
    return false;
  }

  public isPointBlockedByWreck(x: number, z: number, radius: number): boolean {
    for (let i = 0; i < this.cars.length; i++) {
      const c = this.cars[i];
      const rx = x - c.x;
      const rz = z - c.z;
      const cos = Math.cos(-c.yaw);
      const sin = Math.sin(-c.yaw);
      const lx = rx * cos - rz * sin;
      const lz = rx * sin + rz * cos;
      if (
        Math.abs(lx) <= c.dims.hitHalfW + radius &&
        Math.abs(lz) <= c.dims.hitHalfL + radius
      ) {
        return true;
      }
    }
    return false;
  }

  public interactWithTank(
    tankPos: THREE.Vector3,
    tankRadius: number,
    tankVx: number,
    tankVz: number,
    tankSpeed: number,
    debris: TeardownDebrisSystem,
    effectsPool: EffectsPool,
    onCrushBump: (intensity: number) => void,
    vehicleMassFactor = 1.0
  ): number {
    const absSpeed = Math.abs(tankSpeed);
    let speedMultiplier = 1.0;

    for (let i = 0; i < this.cars.length; i++) {
      const c = this.cars[i];
      const dx = c.x - tankPos.x;
      const dz = c.z - tankPos.z;
      const distSq = dx * dx + dz * dz;
      const bodyRadius = c.dims.hitHalfL > 2.9 ? 2.15 : 1.55;
      const hitRadius = tankRadius + bodyRadius - c.crushLevel * 0.45;
      if (distSq >= hitRadius * hitRadius || distSq < 0.0001) continue;

      const dist = Math.sqrt(distSq);
      const nx = dx / dist;
      const nz = dz / dist;
      const overlap = hitRadius - dist;
      const isHeavyWreck = c.variant === 'paz_bus' || c.variant === 'kamaz';
      const isCrushingRam =
        vehicleMassFactor >= 0.7 &&
        (absSpeed > (isHeavyWreck ? 6.0 : 4.2) || c.crushLevel > 0.65);

      const pushRatio =
        vehicleMassFactor < 0.7
          ? isHeavyWreck
            ? 0.14
            : 0.38
          : isHeavyWreck
          ? 0.68
          : 0.92;
      c.x += nx * overlap * pushRatio;
      c.z += nz * overlap * pushRatio;

      if (!isCrushingRam) {
        const selfPush =
          vehicleMassFactor < 0.7
            ? isHeavyWreck
              ? 0.88
              : 0.64
            : isHeavyWreck
            ? 0.34
            : 0.14;
        tankPos.x -= nx * overlap * selfPush;
        tankPos.z -= nz * overlap * selfPush;
        speedMultiplier = Math.min(
          speedMultiplier,
          vehicleMassFactor < 0.7 ? (isHeavyWreck ? 0.55 : 0.72) : isHeavyWreck ? 0.85 : 0.94
        );
      } else {
        speedMultiplier = Math.min(speedMultiplier, isHeavyWreck ? 0.89 : 0.96);
      }

      const massScale = (isHeavyWreck ? 0.62 : 1.0) * vehicleMassFactor;
      const pushSpeed = Math.max(2.6, absSpeed * 1.15) * massScale;
      c.vx += nx * pushSpeed + tankVx * 0.35 * massScale;
      c.vz += nz * pushSpeed + tankVz * 0.35 * massScale;
      c.vy = Math.max(c.vy, (isCrushingRam ? 2.4 : 0.9) * massScale);
      c.angVel += (nx * Math.sin(c.yaw) - nz * Math.cos(c.yaw)) * (isCrushingRam ? 3.8 : 2.0) * massScale;
      c.pitchVel += (Math.random() - 0.5) * 3.6 * vehicleMassFactor;
      c.rollVel += (Math.random() - 0.5) * 4.5 * vehicleMassFactor;
      c.activePhysics = true;

      if (c.impactCooldown <= 0) {
        c.impactCooldown = 0.24;
        const crushGain = isCrushingRam
          ? 0.32 + Math.min(0.32, absSpeed * 0.022)
          : 0.12 * vehicleMassFactor;
        c.crushLevel = Math.min(1.0, c.crushLevel + crushGain);
        this.detachParts(c, nx * pushSpeed, nz * pushSpeed, isCrushingRam ? 0.7 : 0.3, debris);
        onCrushBump(isCrushingRam ? 0.52 : 0.24);

        for (let k = 0; k < 4; k++) {
          debris.spawnVoxelChunk(
            c.x + (Math.random() - 0.5) * 1.4,
            0.85,
            c.z + (Math.random() - 0.5) * 1.4,
            nx * 4 + (Math.random() - 0.5) * 5,
            2.5 + Math.random() * 3.5,
            nz * 4 + (Math.random() - 0.5) * 5,
            0.22,
            0.14,
            0.26,
            k % 2 === 0 ? 0x6ba8cc : 0x3b4046,
            9.0
          );
        }
        if (isCrushingRam) {
          effectsPool.spawnMuzzleBlast(
            new THREE.Vector3((c.x + tankPos.x) * 0.5, 0.7, (c.z + tankPos.z) * 0.5),
            Math.atan2(-nx, -nz)
          );
        }
      }
    }

    return speedMultiplier;
  }

  public applyExplosion(
    center: THREE.Vector3,
    blastRadius: number,
    maxDamage: number,
    debris: TeardownDebrisSystem
  ): void {
    const r = blastRadius + 1.8;
    const rSq = r * r;

    for (let i = 0; i < this.cars.length; i++) {
      const c = this.cars[i];
      const dx = c.x - center.x;
      const dz = c.z - center.z;
      const distSq = dx * dx + dz * dz;
      if (distSq > rSq) continue;

      const dist = Math.max(0.25, Math.sqrt(distSq));
      const falloff = Math.max(0.2, 1 - dist / r);
      const nx = dx / dist;
      const nz = dz / dist;
      const impulse = (11.0 + maxDamage * 0.08) * falloff;

      c.vx += nx * impulse;
      c.vz += nz * impulse;
      c.vy += 4.2 * falloff;
      c.angVel += (Math.random() - 0.5) * 7.5 * falloff;
      c.pitchVel += (Math.random() - 0.5) * 7.0 * falloff;
      c.rollVel += (Math.random() - 0.5) * 9.0 * falloff;
      c.crushLevel = Math.min(1.0, c.crushLevel + 0.42 * falloff);
      c.activePhysics = true;

      this.detachParts(c, nx * impulse, nz * impulse, 0.85 * falloff, debris);
    }
  }

  public update(
    dt: number,
    worldHalfBound: number,
    voxelBuildings: VoxelBuildingSystem,
    worldMinX = -worldHalfBound
  ): void {
    let anyChanged = false;

    for (let i = 0; i < this.cars.length; i++) {
      const c = this.cars[i];
      if (c.impactCooldown > 0) {
        c.impactCooldown = Math.max(0, c.impactCooldown - dt);
      }
      if (!c.activePhysics) continue;

      anyChanged = true;

      c.x += c.vx * dt;
      c.z += c.vz * dt;
      c.yaw += c.angVel * dt;

      const restY = c.initRoll !== 0 ? 0.55 : 0;
      if (c.y > restY || c.vy !== 0) {
        c.vy -= 20.0 * dt;
        c.y += c.vy * dt;
        if (c.y <= restY) {
          c.y = restY;
          c.vy = Math.abs(c.vy) > 2.2 ? Math.abs(c.vy) * 0.25 : 0;
        }
      }

      c.pitch += c.pitchVel * dt;
      c.roll += c.rollVel * dt;
      c.pitchVel += (-c.pitch * 36.0 - c.pitchVel * 7.5) * dt;
      c.rollVel += (-(c.roll - c.initRoll * 0.4) * 32.0 - c.rollVel * 7.0) * dt;

      let attachedWheels = 0;
      for (let w = 0; w < 4; w++) if (c.wheelsAttached[w]) attachedWheels++;
      const dragRate = 4.2 + (4 - attachedWheels) * 1.1 + c.crushLevel * 2.0;
      const damp = Math.exp(-dragRate * dt);
      c.vx *= damp;
      c.vz *= damp;
      c.angVel *= Math.exp(-5.0 * dt);

      const minBoundX = worldMinX + 1.5;
      const maxBoundX = worldHalfBound - 1.5;
      if (c.x < minBoundX || c.x > maxBoundX) {
        c.x = THREE.MathUtils.clamp(c.x, minBoundX, maxBoundX);
        c.vx *= -0.35;
      }
      if (Math.abs(c.z) > worldHalfBound - 1.5) {
        c.z = THREE.MathUtils.clamp(c.z, -(worldHalfBound - 1.5), worldHalfBound - 1.5);
        c.vz *= -0.35;
      }
      if (voxelBuildings.isPointBlocked(c.x, c.z, 1.35)) {
        c.x -= c.vx * dt * 1.3;
        c.z -= c.vz * dt * 1.3;
        c.vx *= -0.35;
        c.vz *= -0.35;
      }

      for (let j = i + 1; j < this.cars.length; j++) {
        const o = this.cars[j];
        const bdx = o.x - c.x;
        const bdz = o.z - c.z;
        const dSq = bdx * bdx + bdz * bdz;
        const minDist = 3.1;
        if (dSq < minDist * minDist && dSq > 0.001) {
          const d = Math.sqrt(dSq);
          const overlap = (minDist - d) * 0.5;
          const bnx = bdx / d;
          const bnz = bdz / d;
          c.x -= bnx * overlap;
          c.z -= bnz * overlap;
          o.x += bnx * overlap;
          o.z += bnz * overlap;
          o.vx += c.vx * 0.45;
          o.vz += c.vz * 0.45;
          c.vx *= 0.55;
          c.vz *= 0.55;
          o.activePhysics = true;
        }
      }

      if (
        c.y <= restY + 0.01 &&
        c.vy === 0 &&
        Math.hypot(c.vx, c.vz) < 0.04 &&
        Math.abs(c.angVel) < 0.04 &&
        Math.abs(c.pitch) < 0.006 &&
        Math.abs(c.rollVel) < 0.02
      ) {
        c.vx = 0;
        c.vz = 0;
        c.angVel = 0;
        c.pitch = 0;
        c.pitchVel = 0;
        c.rollVel = 0;
        c.activePhysics = false;
      }

      this.syncCarInstance(i);
    }

    if (anyChanged) {
      this.markAllDirty();
    }
  }

  public reset(): void {
    for (let i = 0; i < this.cars.length; i++) {
      const c = this.cars[i];
      c.x = c.spec.x;
      c.y = c.initY;
      c.z = c.spec.z;
      c.vx = 0;
      c.vy = 0;
      c.vz = 0;
      c.yaw = c.spec.yaw;
      c.angVel = 0;
      c.pitch = c.initPitch;
      c.roll = c.initRoll;
      c.pitchVel = 0;
      c.rollVel = 0;
      c.crushLevel = c.spec.burning ? 0.14 : 0;
      c.hasHood = c.dims.hasHood;
      c.hasFrontBumper = true;
      c.hasLeftDoor = true;
      c.hasRightDoor = true;
      c.wheelsAttached = [true, true, true, true];
      c.activePhysics = false;
      c.impactCooldown = 0;
    }
    this.syncAllInstances();
  }

  public dispose(): void {
    for (const g of this.geometries) g.dispose();
    for (const m of this.materials) m.dispose();
  }
}
