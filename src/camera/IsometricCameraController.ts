import * as THREE from 'three';

export class IsometricCameraController {
  public readonly camera: THREE.PerspectiveCamera;

  private readonly targetPosition = new THREE.Vector3(0, 1.0, 0);
  private readonly smoothedTarget = new THREE.Vector3(0, 1.0, 0);
  private readonly desiredCameraPos = new THREE.Vector3();
  private readonly cutsceneTargetScratch = new THREE.Vector3();

  private distance = 33;
  private targetDistance = 33;
  private readonly minDistance = 18;
  private readonly maxDistance = 54;

  // Clamped isometric yaw around vertical Y axis (base 45 deg isometric)
  private readonly baseOrbitAngle = Math.PI * 0.25;
  private orbitOffset = 0;
  private targetOrbitOffset = 0;
  private readonly maxOrbitOffset = 0.48; // +/- ~27.5 deg clamp

  // High tactical isometric elevation angle matching RESTAND top-down squad perspective
  private readonly elevationRad = THREE.MathUtils.degToRad(58);

  // Camera shake state
  private shakeIntensity = 0;
  private shakeTime = 0;
  private readonly shakeOffset = new THREE.Vector3();

  constructor(aspect: number) {
    this.camera = new THREE.PerspectiveCamera(42, Math.max(0.2, aspect), 0.5, 720);
    this.syncImmediate(new THREE.Vector3(0, 1, 0));
  }

  public addShake(intensity: number): void {
    this.shakeIntensity = Math.min(1.25, Math.max(this.shakeIntensity, intensity));
  }

  public syncImmediate(target: THREE.Vector3): void {
    this.targetPosition.copy(target);
    this.smoothedTarget.copy(target);
    this.distance = this.targetDistance;
    this.orbitOffset = this.targetOrbitOffset;
    this.shakeIntensity = 0;
    this.shakeOffset.set(0, 0, 0);
    this.applyCameraTransform();
  }

  public adjustZoom(delta: number): void {
    this.targetDistance = THREE.MathUtils.clamp(
      this.targetDistance + delta,
      this.minDistance,
      this.maxDistance
    );
  }

  public adjustOrbit(deltaRad: number): void {
    this.targetOrbitOffset = THREE.MathUtils.clamp(
      this.targetOrbitOffset + deltaRad,
      -this.maxOrbitOffset,
      this.maxOrbitOffset
    );
  }

  public getZoomNormalized(): number {
    return 1 - (this.distance - this.minDistance) / (this.maxDistance - this.minDistance);
  }

  public getOrbitAngle(): number {
    return this.baseOrbitAngle + this.orbitOffset;
  }

  public resize(width: number, height: number): void {
    if (height <= 0) return;
    const aspect = width / height;
    this.camera.aspect = aspect;
    // Widen FOV slightly on narrow portrait mobile screens so city block stays readable
    this.camera.fov = aspect < 0.85 ? 48 : 41;
    this.camera.updateProjectionMatrix();
  }

  public update(followTarget: THREE.Vector3, dt: number): void {
    this.targetPosition.copy(followTarget);

    const posAlpha = 1 - Math.exp(-7.5 * dt);
    const zoomAlpha = 1 - Math.exp(-9.0 * dt);
    const orbitAlpha = 1 - Math.exp(-8.0 * dt);

    this.smoothedTarget.lerp(this.targetPosition, posAlpha);
    this.distance = THREE.MathUtils.lerp(this.distance, this.targetDistance, zoomAlpha);
    this.orbitOffset = THREE.MathUtils.lerp(this.orbitOffset, this.targetOrbitOffset, orbitAlpha);

    if (this.shakeIntensity > 0.002) {
      this.shakeTime += dt * 46;
      const sx = Math.sin(this.shakeTime * 1.7) * this.shakeIntensity * 0.55;
      const sy = Math.cos(this.shakeTime * 2.3) * this.shakeIntensity * 0.35;
      const sz = Math.sin(this.shakeTime * 1.3 + 1.1) * this.shakeIntensity * 0.55;
      this.shakeOffset.set(sx, sy, sz);
      this.shakeIntensity *= Math.exp(-9.5 * dt);
      if (this.shakeIntensity < 0.004) {
        this.shakeIntensity = 0;
      }
    } else {
      this.shakeOffset.set(0, 0, 0);
    }

    this.applyCameraTransform();
  }

  /**
   * Main Menu showcase orbit: gently sweeps across Prospekt Avtozavodtsev so the Abrams tank,
   * DK Avtomobilestroiteley, and both Clock Towers stay framed together.
   */
  public updateShowcaseOrbit(
    timeSec: number,
    dt: number,
    focusX = 0,
    focusZ = 4.0,
    lookZ = -21
  ): void {
    const sweep = Math.sin(timeSec * 0.24) * 0.28;
    const yaw = 0.42 + sweep;
    const radius = focusX < -50 ? 22.0 : 25.5;
    const camX = focusX + Math.sin(yaw) * radius;
    const camZ = focusZ + Math.cos(yaw) * radius;
    const camY = (focusX < -50 ? 11.0 : 12.2) + Math.sin(timeSec * 0.35) * 0.8;

    this.desiredCameraPos.set(camX, camY, camZ);
    const alpha = 1 - Math.exp(-3.5 * dt);
    this.camera.position.lerp(this.desiredCameraPos, alpha);
    this.camera.lookAt(focusX, focusX < -50 ? 1.8 : 4.6, lookZ);
  }

  /**
   * Cinematic Mission Finale Cutscene Camera: smoothly glides onto Central Square
   * to frame checkpoint construction, sniper watchtowers, KamAZ/UAZ convoy, and Commander.
   */
  public updateCutsceneFocus(
    focusX: number,
    focusZ: number,
    timeSec: number,
    dt: number,
    distance = 29.0,
    elevationDeg = 46.0
  ): void {
    this.cutsceneTargetScratch.set(focusX, 1.3, focusZ);
    const posAlpha = 1 - Math.exp(-3.2 * dt);
    this.smoothedTarget.lerp(this.cutsceneTargetScratch, posAlpha);

    const elevRad = THREE.MathUtils.degToRad(elevationDeg);
    const orbitYaw = this.baseOrbitAngle + Math.sin(timeSec * 0.28) * 0.34;
    const horizDist = distance * Math.cos(elevRad);
    const height = distance * Math.sin(elevRad);

    this.desiredCameraPos.set(
      this.smoothedTarget.x + Math.sin(orbitYaw) * horizDist,
      this.smoothedTarget.y + height,
      this.smoothedTarget.z + Math.cos(orbitYaw) * horizDist
    );

    const camAlpha = 1 - Math.exp(-4.0 * dt);
    this.camera.position.lerp(this.desiredCameraPos, camAlpha);
    this.camera.lookAt(
      this.smoothedTarget.x,
      this.smoothedTarget.y + 1.4,
      this.smoothedTarget.z
    );
  }

  private applyCameraTransform(): void {
    const yaw = this.baseOrbitAngle + this.orbitOffset;
    const horizDist = this.distance * Math.cos(this.elevationRad);
    const height = this.distance * Math.sin(this.elevationRad);

    this.desiredCameraPos.set(
      this.smoothedTarget.x + Math.sin(yaw) * horizDist + this.shakeOffset.x,
      this.smoothedTarget.y + height + this.shakeOffset.y,
      this.smoothedTarget.z + Math.cos(yaw) * horizDist + this.shakeOffset.z
    );

    this.camera.position.copy(this.desiredCameraPos);
    this.camera.lookAt(
      this.smoothedTarget.x + this.shakeOffset.x * 0.35,
      this.smoothedTarget.y + 1.1 + this.shakeOffset.y * 0.35,
      this.smoothedTarget.z + this.shakeOffset.z * 0.35
    );
  }
}
