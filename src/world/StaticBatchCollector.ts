import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';

export class StaticBatchCollector {
  private readonly buckets = new Map<
    string,
    { mat: THREE.Material; castShadow: boolean; geos: THREE.BufferGeometry[] }
  >();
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
    castShadow = false,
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

    const key = `${mat.uuid}_${castShadow ? '1' : '0'}`;
    let bucket = this.buckets.get(key);
    if (!bucket) {
      bucket = { mat, castShadow, geos: [] };
      this.buckets.set(key, bucket);
    }
    bucket.geos.push(g);
  }

  public flushInto(
    parent: THREE.Object3D,
    trackGeo: <T extends THREE.BufferGeometry>(g: T) => T,
    receiveShadow = true
  ): void {
    for (const bucket of this.buckets.values()) {
      const merged = mergeGeometries(bucket.geos, false);
      for (const part of bucket.geos) part.dispose();
      if (!merged) continue;
      trackGeo(merged);
      const mesh = new THREE.Mesh(merged, bucket.mat);
      mesh.castShadow = bucket.castShadow;
      mesh.receiveShadow = receiveShadow;
      parent.add(mesh);
    }
    this.buckets.clear();
  }
}

export function makeTransformMatrix(x: number, z: number, ry: number, y = 0): THREE.Matrix4 {
  return new THREE.Matrix4().compose(
    new THREE.Vector3(x, y, z),
    new THREE.Quaternion().setFromEuler(new THREE.Euler(0, ry, 0)),
    new THREE.Vector3(1, 1, 1)
  );
}
