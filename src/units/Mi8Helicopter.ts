import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { EffectsPool } from '../combat/EffectsPool';

type Mi8Phase = 'idle' | 'inbound' | 'hover_drop' | 'outbound';

class Mi8BatchCollector {
  private readonly buckets = new Map<THREE.Material, THREE.BufferGeometry[]>();
  private readonly tmpMatrix = new THREE.Matrix4();
  private readonly tmpQuat = new THREE.Quaternion();
  private readonly tmpEuler = new THREE.Euler();
  private readonly tmpPos = new THREE.Vector3();
  private readonly tmpScale = new THREE.Vector3();

  public add(
    baseGeo: THREE.BufferGeometry,
    mat: THREE.Material,
    x: number,
    y: number,
    z: number,
    sx: number,
    sy: number,
    sz: number,
    rx = 0,
    ry = 0,
    rz = 0,
    parentMatrix?: THREE.Matrix4
  ): void {
    const g = baseGeo.index ? baseGeo.toNonIndexed() : baseGeo.clone();
    this.tmpPos.set(x, y, z);
    this.tmpEuler.set(rx, ry, rz);
    this.tmpQuat.setFromEuler(this.tmpEuler);
    this.tmpScale.set(sx, sy, sz);
    this.tmpMatrix.compose(this.tmpPos, this.tmpQuat, this.tmpScale);
    if (parentMatrix) {
      this.tmpMatrix.premultiply(parentMatrix);
    }
    g.applyMatrix4(this.tmpMatrix);

    let list = this.buckets.get(mat);
    if (!list) {
      list = [];
      this.buckets.set(mat, list);
    }
    list.push(g);
  }

  public flushInto(
    parent: THREE.Object3D,
    trackGeo: <T extends THREE.BufferGeometry>(g: T) => T,
    castShadow = true
  ): void {
    for (const [mat, parts] of this.buckets.entries()) {
      const merged = mergeGeometries(parts, false);
      for (const p of parts) p.dispose();
      if (!merged) continue;
      trackGeo(merged);
      const mesh = new THREE.Mesh(merged, mat);
      mesh.castShadow = castShadow;
      parent.add(mesh);
    }
    this.buckets.clear();
  }
}

/**
 * Pixel/voxel Mi-8MTV transport helicopter delivering infantry reinforcements
 * on request after squad wipe + 60s cooldown.
 */
export class Mi8Helicopter {
  public readonly group = new THREE.Group();

  private readonly hullGroup = new THREE.Group();
  private readonly mainRotorPivot = new THREE.Group();
  private readonly tailRotorPivot = new THREE.Group();

  private readonly geometries: THREE.BufferGeometry[] = [];
  private readonly materials: THREE.Material[] = [];

  private phase: Mi8Phase = 'idle';
  private phaseTimer = 0;
  private deployedThisSortie = false;
  private dustAccum = 0;

  private readonly startPos = new THREE.Vector3();
  private readonly dropPos = new THREE.Vector3();
  private readonly exitPos = new THREE.Vector3();
  private readonly dustPosScratch = new THREE.Vector3();
  private onDeployCallback: ((x: number, z: number) => void) | null = null;

  constructor() {
    const trackGeo = <T extends THREE.BufferGeometry>(g: T): T => {
      this.geometries.push(g);
      return g;
    };
    const trackMat = <T extends THREE.Material>(m: T): T => {
      this.materials.push(m);
      return m;
    };

    const oliveMat = trackMat(new THREE.MeshLambertMaterial({ color: 0x4c5d36 }));
    const oliveDarkMat = trackMat(new THREE.MeshLambertMaterial({ color: 0x303b22 }));
    const tanCamoMat = trackMat(new THREE.MeshLambertMaterial({ color: 0x6f6841 }));
    const glassMat = trackMat(new THREE.MeshLambertMaterial({ color: 0x16242f }));
    const rotorMat = trackMat(new THREE.MeshLambertMaterial({ color: 0x202428 }));
    const yellowTipMat = trackMat(new THREE.MeshLambertMaterial({ color: 0xfbc02d }));
    const redStarMat = trackMat(new THREE.MeshLambertMaterial({ color: 0xc62828 }));

    const unitBox = trackGeo(new THREE.BoxGeometry(1, 1, 1));
    const unitCyl = trackGeo(new THREE.CylinderGeometry(1, 1, 1, 8));

    this.group.visible = false;
    this.group.add(this.hullGroup);

    const hullBatch = new Mi8BatchCollector();
    // Main cabin fuselage
    hullBatch.add(unitBox, oliveMat, 0, 1.35, 0.4, 2.55, 2.15, 7.6);
    hullBatch.add(unitBox, tanCamoMat, -1.28, 1.4, -0.4, 0.14, 1.15, 2.2);
    hullBatch.add(unitBox, tanCamoMat, 1.28, 1.4, 1.1, 0.14, 1.05, 2.6);
    // Glazed cockpit nose
    hullBatch.add(unitBox, oliveMat, 0, 1.08, -3.9, 2.15, 1.45, 1.65);
    hullBatch.add(unitBox, glassMat, 0, 1.42, -4.15, 1.98, 0.72, 1.25);
    hullBatch.add(unitBox, glassMat, 0, 0.72, -4.65, 1.8, 0.45, 0.55);

    // Dorsal twin TV3-117 turbine engine cowlings + rotor mast
    hullBatch.add(unitBox, oliveDarkMat, -0.62, 2.75, -0.45, 0.78, 0.74, 3.25);
    hullBatch.add(unitBox, oliveDarkMat, 0.62, 2.75, -0.45, 0.78, 0.74, 3.25);
    hullBatch.add(unitBox, oliveMat, 0, 2.85, -0.4, 1.15, 0.85, 2.4);

    // Side weapon pylon stub wings + UB-32 rocket pods
    hullBatch.add(unitBox, oliveDarkMat, -2.05, 1.45, 0.2, 1.8, 0.18, 0.85);
    hullBatch.add(unitBox, oliveDarkMat, 2.05, 1.45, 0.2, 1.8, 0.18, 0.85);
    for (const sx of [-2.4, 2.4]) {
      hullBatch.add(unitCyl, rotorMat, sx, 1.18, 0.1, 0.32, 1.25, 0.32, Math.PI * 0.5, 0, 0);
    }

    // Rear clamshell cargo doors & red star insignia
    hullBatch.add(unitBox, oliveDarkMat, 0, 1.25, 4.35, 1.9, 1.65, 0.7);
    hullBatch.add(unitBox, redStarMat, -1.32, 1.42, 2.2, 0.08, 0.58, 0.58);
    hullBatch.add(unitBox, redStarMat, 1.32, 1.42, 2.2, 0.08, 0.58, 0.58);

    // Tail boom + horizontal stabilizers + vertical tail fin
    hullBatch.add(unitBox, oliveMat, 0, 1.88, 6.8, 0.68, 0.72, 5.2);
    hullBatch.add(unitBox, oliveDarkMat, 0, 1.92, 8.2, 2.55, 0.12, 0.65);
    hullBatch.add(unitBox, oliveMat, 0, 2.75, 9.35, 0.32, 1.85, 1.05, -0.35, 0, 0);

    // Fixed tricycle landing gear
    for (const wx of [-1.25, 1.25]) {
      hullBatch.add(unitBox, rotorMat, wx * 0.78, 0.45, 1.1, 0.14, 0.85, 0.14, 0, 0, wx < 0 ? 0.32 : -0.32);
      hullBatch.add(unitCyl, rotorMat, wx, 0.22, 1.1, 0.32, 0.22, 0.32, 0, 0, Math.PI * 0.5);
    }
    hullBatch.add(unitCyl, rotorMat, 0, 0.22, -3.55, 0.28, 0.2, 0.28, 0, 0, Math.PI * 0.5);
    hullBatch.flushInto(this.hullGroup, trackGeo, true);

    // 5-blade main rotor (batched into 2 meshes: hub+blades + yellow tips)
    this.mainRotorPivot.position.set(0, 3.48, -0.3);
    this.hullGroup.add(this.mainRotorPivot);
    const rotorBatch = new Mi8BatchCollector();
    rotorBatch.add(unitBox, rotorMat, 0, -0.15, 0, 0.42, 0.35, 0.42);
    const bladeParentMat = new THREE.Matrix4();
    const bladeQuat = new THREE.Quaternion();
    const bladeEuler = new THREE.Euler();
    const zeroVec = new THREE.Vector3();
    const oneVec = new THREE.Vector3(1, 1, 1);
    for (let b = 0; b < 5; b++) {
      bladeEuler.set(0, (b / 5) * Math.PI * 2, 0);
      bladeQuat.setFromEuler(bladeEuler);
      bladeParentMat.compose(zeroVec, bladeQuat, oneVec);
      rotorBatch.add(unitBox, rotorMat, 0, 0, -3.45, 0.26, 0.05, 6.6, 0, 0, 0, bladeParentMat);
      rotorBatch.add(unitBox, yellowTipMat, 0, 0, -6.55, 0.26, 0.055, 0.4, 0, 0, 0, bladeParentMat);
    }
    rotorBatch.flushInto(this.mainRotorPivot, trackGeo, false);

    // 3-blade tail rotor (batched into 1 mesh)
    this.tailRotorPivot.position.set(0.36, 3.35, 9.65);
    this.hullGroup.add(this.tailRotorPivot);
    const tailRotorBatch = new Mi8BatchCollector();
    for (let b = 0; b < 3; b++) {
      bladeEuler.set((b / 3) * Math.PI * 2, 0, 0);
      bladeQuat.setFromEuler(bladeEuler);
      bladeParentMat.compose(zeroVec, bladeQuat, oneVec);
      tailRotorBatch.add(unitBox, rotorMat, 0, 0.58, 0, 0.04, 1.15, 0.14, 0, 0, 0, bladeParentMat);
    }
    tailRotorBatch.flushInto(this.tailRotorPivot, trackGeo, false);
  }

  public isActive(): boolean {
    return this.phase !== 'idle';
  }

  public callDrop(
    targetX: number,
    targetZ: number,
    worldMinX: number,
    worldHalfBound: number,
    onDeploy: (dropX: number, dropZ: number) => void
  ): boolean {
    if (this.phase !== 'idle') return false;

    const dropX = THREE.MathUtils.clamp(targetX - 7.5, worldMinX + 8, worldHalfBound - 8);
    const dropZ = THREE.MathUtils.clamp(targetZ + 4.5, -worldHalfBound + 8, worldHalfBound - 8);

    this.dropPos.set(dropX, 4.6, dropZ);
    this.startPos.set(dropX - 72, 23, dropZ - 26);
    this.exitPos.set(dropX + 92, 27, dropZ - 34);
    this.onDeployCallback = onDeploy;
    this.deployedThisSortie = false;
    this.dustAccum = 0;

    this.phase = 'inbound';
    this.phaseTimer = 0;
    this.group.position.copy(this.startPos);
    this.group.visible = true;
    return true;
  }

  public update(dt: number, effectsPool: EffectsPool): void {
    if (this.phase === 'idle') return;

    this.mainRotorPivot.rotation.y += dt * 22.0;
    this.tailRotorPivot.rotation.x += dt * 26.0;
    this.phaseTimer += dt;

    if (this.phase === 'inbound') {
      const duration = 3.2;
      const t = Math.min(1, this.phaseTimer / duration);
      const ease = 1 - Math.pow(1 - t, 2.4);
      this.group.position.lerpVectors(this.startPos, this.dropPos, ease);

      const flyYaw = Math.atan2(
        -(this.dropPos.x - this.startPos.x),
        -(this.dropPos.z - this.startPos.z)
      );
      this.group.rotation.y = flyYaw;
      this.hullGroup.rotation.x = THREE.MathUtils.lerp(0.2, 0.04, ease); // forward nose pitch easing to hover

      if (this.group.position.y < 11) {
        this.spawnDownwashDust(dt, effectsPool);
      }

      if (t >= 1) {
        this.phase = 'hover_drop';
        this.phaseTimer = 0;
      }
      return;
    }

    if (this.phase === 'hover_drop') {
      this.group.position.set(
        this.dropPos.x,
        this.dropPos.y + Math.sin(this.phaseTimer * 4.5) * 0.14,
        this.dropPos.z
      );
      this.hullGroup.rotation.x = 0.03;
      this.spawnDownwashDust(dt, effectsPool);

      if (!this.deployedThisSortie && this.phaseTimer >= 0.45) {
        this.deployedThisSortie = true;
        this.onDeployCallback?.(this.dropPos.x, this.dropPos.z);
      }

      if (this.phaseTimer >= 1.7) {
        this.phase = 'outbound';
        this.phaseTimer = 0;
      }
      return;
    }

    if (this.phase === 'outbound') {
      const duration = 3.3;
      const t = Math.min(1, this.phaseTimer / duration);
      const ease = t * t * (3 - 2 * t);
      this.group.position.lerpVectors(this.dropPos, this.exitPos, ease);
      const exitYaw = Math.atan2(
        -(this.exitPos.x - this.dropPos.x),
        -(this.exitPos.z - this.dropPos.z)
      );
      this.group.rotation.y = exitYaw;
      this.hullGroup.rotation.x = THREE.MathUtils.lerp(0.03, 0.24, Math.min(1, t * 2));

      if (this.group.position.y < 11) {
        this.spawnDownwashDust(dt, effectsPool);
      }

      if (t >= 1) {
        this.phase = 'idle';
        this.group.visible = false;
        this.onDeployCallback = null;
      }
    }
  }

  private spawnDownwashDust(dt: number, effectsPool: EffectsPool): void {
    this.dustAccum += dt;
    if (this.dustAccum < 0.14) return;
    this.dustAccum = 0;
    const angle = Math.random() * Math.PI * 2;
    this.dustPosScratch.set(
      this.group.position.x + Math.cos(angle) * 2.4,
      0.15,
      this.group.position.z + Math.sin(angle) * 2.4
    );
    effectsPool.spawnTrackDust(this.dustPosScratch, angle, 5.5);
  }

  public reset(): void {
    this.phase = 'idle';
    this.phaseTimer = 0;
    this.deployedThisSortie = false;
    this.onDeployCallback = null;
    this.group.visible = false;
  }

  public dispose(): void {
    for (const g of this.geometries) g.dispose();
    for (const m of this.materials) m.dispose();
  }
}
