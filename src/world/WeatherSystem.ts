import * as THREE from 'three';
import { QualityPreset, WeatherMode } from '../core/types';
import { WindSample } from './WindAndFoliageSystem';

interface RainParticle {
  x: number;
  y: number;
  z: number;
  speed: number;
  len: number;
}

interface SplashParticle {
  x: number;
  z: number;
  age: number;
  maxAge: number;
}

interface EmberAshParticle {
  x: number;
  y: number;
  z: number;
  vy: number;
  phase: number;
  size: number;
  isEmber: boolean;
}

const MAX_RAIN = 720;
const MAX_SPLASH = 96;
const MAX_ASH = 220;

const VOLUME_W = 54;
const VOLUME_H = 24;
const VOLUME_D = 54;

/**
 * Dynamic atmospheric weather system supporting:
 * - 'rain': slanted wind-driven rain streaks, puddle ground splashes, wet asphalt sheen & lightning flashes
 * - 'ash_storm': heavy wind gusts carrying glowing embers & volcanic/city ash
 * - 'clear': crisp Ural late-afternoon breeze with sparse floating dust/leaves
 */
export class WeatherSystem {
  public readonly group = new THREE.Group();

  private mode: WeatherMode = 'rain';
  private quality: QualityPreset = 'medium';
  private wetness = 0.85;
  private lightningFlash = 0;
  private nextLightningTimer = 9.0;

  private readonly rainParticles: RainParticle[] = [];
  private readonly splashParticles: SplashParticle[] = [];
  private readonly ashParticles: EmberAshParticle[] = [];

  private readonly rainGeo: THREE.PlaneGeometry;
  private readonly rainMat: THREE.MeshBasicMaterial;
  private readonly rainInst: THREE.InstancedMesh;

  private readonly splashGeo: THREE.RingGeometry;
  private readonly splashMat: THREE.MeshBasicMaterial;
  private readonly splashInst: THREE.InstancedMesh;

  private readonly ashGeo: THREE.BoxGeometry;
  private readonly ashMat: THREE.MeshBasicMaterial;
  private readonly ashInst: THREE.InstancedMesh;

  private readonly tmpObj = new THREE.Object3D();
  private readonly zeroScale = new THREE.Matrix4().makeScale(0, 0, 0);

  constructor() {
    this.rainGeo = new THREE.PlaneGeometry(0.032, 1.0);
    this.rainMat = new THREE.MeshBasicMaterial({
      color: 0xbdd8ec,
      transparent: true,
      opacity: 0.44,
      depthWrite: false,
      side: THREE.DoubleSide
    });
    this.rainInst = new THREE.InstancedMesh(this.rainGeo, this.rainMat, MAX_RAIN);
    this.rainInst.frustumCulled = false;
    this.rainInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);

    this.splashGeo = new THREE.RingGeometry(0.14, 0.23, 10);
    this.splashGeo.rotateX(-Math.PI * 0.5);
    this.splashMat = new THREE.MeshBasicMaterial({
      color: 0xcbe5f6,
      transparent: true,
      opacity: 0.32,
      depthWrite: false
    });
    this.splashInst = new THREE.InstancedMesh(this.splashGeo, this.splashMat, MAX_SPLASH);
    this.splashInst.frustumCulled = false;
    this.splashInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);

    this.ashGeo = new THREE.BoxGeometry(0.12, 0.05, 0.12);
    this.ashMat = new THREE.MeshBasicMaterial({
      color: 0xffffff,
      transparent: true,
      opacity: 0.8,
      depthWrite: false
    });
    this.ashInst = new THREE.InstancedMesh(this.ashGeo, this.ashMat, MAX_ASH);
    this.ashInst.frustumCulled = false;
    this.ashInst.instanceMatrix.setUsage(THREE.DynamicDrawUsage);

    for (let i = 0; i < MAX_RAIN; i++) {
      this.rainParticles.push({
        x: (Math.random() - 0.5) * VOLUME_W,
        y: Math.random() * VOLUME_H,
        z: (Math.random() - 0.5) * VOLUME_D,
        speed: 24 + Math.random() * 10,
        len: 0.85 + Math.random() * 0.65
      });
    }
    for (let i = 0; i < MAX_SPLASH; i++) {
      this.splashParticles.push({
        x: (Math.random() - 0.5) * 42,
        z: (Math.random() - 0.5) * 42,
        age: Math.random() * 0.35,
        maxAge: 0.26 + Math.random() * 0.18
      });
    }
    const c = new THREE.Color();
    for (let i = 0; i < MAX_ASH; i++) {
      const isEmber = i % 3 === 0;
      this.ashParticles.push({
        x: (Math.random() - 0.5) * VOLUME_W,
        y: 0.4 + Math.random() * 14,
        z: (Math.random() - 0.5) * VOLUME_D,
        vy: isEmber ? 0.5 + Math.random() * 1.1 : -(0.7 + Math.random() * 1.1),
        phase: Math.random() * Math.PI * 2,
        size: isEmber ? 0.7 + Math.random() * 0.7 : 0.9 + Math.random() * 0.9,
        isEmber
      });
      this.ashInst.setColorAt(
        i,
        c.setHex(isEmber ? (i % 6 === 0 ? 0xff9d3b : 0xff5a1f) : 0x5c5b59)
      );
    }
    if (this.ashInst.instanceColor) {
      this.ashInst.instanceColor.needsUpdate = true;
    }

    this.group.add(this.rainInst, this.splashInst, this.ashInst);
    this.setWeatherMode('rain');
  }

  public setWeatherMode(mode: WeatherMode): void {
    this.mode = mode;
    if (mode === 'clear') {
      this.lightningFlash = 0;
    }
    this.applyVisibilityCounts();
  }

  public getWeatherMode(): WeatherMode {
    return this.mode;
  }

  public setQualityPreset(preset: QualityPreset): void {
    this.quality = preset;
    this.applyVisibilityCounts();
  }

  private applyVisibilityCounts(): void {
    const scale = this.quality === 'low' ? 0.42 : this.quality === 'medium' ? 0.74 : 1.0;
    this.rainInst.visible = this.mode === 'rain';
    this.splashInst.visible = this.mode === 'rain';
    this.rainInst.count = this.mode === 'rain' ? Math.max(40, Math.floor(MAX_RAIN * scale)) : 0;
    this.splashInst.count = this.mode === 'rain' ? Math.max(16, Math.floor(MAX_SPLASH * scale)) : 0;

    this.ashInst.visible = true;
    if (this.mode === 'ash_storm') {
      this.ashInst.count = Math.max(40, Math.floor(MAX_ASH * scale));
    } else if (this.mode === 'rain') {
      // Subtle leaves/embers near fires even during rain
      this.ashInst.count = Math.max(18, Math.floor(MAX_ASH * 0.28 * scale));
    } else {
      this.ashInst.count = Math.max(24, Math.floor(MAX_ASH * 0.45 * scale));
    }
  }

  public getWetness(): number {
    return this.wetness;
  }

  public getLightningFlash(): number {
    return this.lightningFlash;
  }

  public getWindBoost(): number {
    if (this.mode === 'ash_storm') return 1.55;
    if (this.mode === 'rain') return 1.32;
    return 0.85;
  }

  public update(
    dt: number,
    elapsedSec: number,
    focusX: number,
    focusZ: number,
    wind: WindSample
  ): void {
    const targetWet = this.mode === 'rain' ? 0.88 : 0.0;
    this.wetness = THREE.MathUtils.lerp(this.wetness, targetWet, 1 - Math.exp(-0.8 * dt));

    // Periodic distant storm lightning pulse during rain
    if (this.mode === 'rain') {
      this.nextLightningTimer -= dt;
      if (this.nextLightningTimer <= 0) {
        this.lightningFlash = 1.0;
        this.nextLightningTimer = 11.0 + Math.random() * 14.0;
      }
      this.lightningFlash = Math.max(0, this.lightningFlash - dt * 4.8);
    } else {
      this.lightningFlash = 0;
    }

    const halfW = VOLUME_W * 0.5;
    const halfD = VOLUME_D * 0.5;
    const windVelX = wind.dirX * wind.strength * 6.8;
    const windVelZ = wind.dirZ * wind.strength * 6.8;

    if (this.mode === 'rain') {
      const tiltZ = -Math.atan2(windVelX, 26);
      const tiltX = Math.atan2(windVelZ, 26);
      const rCount = this.rainInst.count;
      for (let i = 0; i < rCount; i++) {
        const p = this.rainParticles[i];
        p.x += windVelX * dt;
        p.z += windVelZ * dt;
        p.y -= p.speed * dt;
        if (p.y < 0.1) {
          p.y = VOLUME_H - Math.random() * 2.5;
          p.x = (Math.random() - 0.5) * VOLUME_W;
          p.z = (Math.random() - 0.5) * VOLUME_D;
        }
        // Wrap around focus volume smoothly
        if (p.x > halfW) p.x -= VOLUME_W;
        if (p.x < -halfW) p.x += VOLUME_W;
        if (p.z > halfD) p.z -= VOLUME_D;
        if (p.z < -halfD) p.z += VOLUME_D;

        this.tmpObj.position.set(focusX + p.x, p.y, focusZ + p.z);
        this.tmpObj.rotation.set(tiltX, 0.45, tiltZ);
        this.tmpObj.scale.set(1, p.len, 1);
        this.tmpObj.updateMatrix();
        this.rainInst.setMatrixAt(i, this.tmpObj.matrix);
      }
      this.rainInst.instanceMatrix.needsUpdate = true;

      const sCount = this.splashInst.count;
      for (let i = 0; i < sCount; i++) {
        const sp = this.splashParticles[i];
        sp.age += dt;
        if (sp.age >= sp.maxAge) {
          sp.age = 0;
          sp.x = (Math.random() - 0.5) * 42;
          sp.z = (Math.random() - 0.5) * 42;
        }
        const t = sp.age / sp.maxAge;
        const scale = 0.25 + t * 1.45;
        this.tmpObj.position.set(focusX + sp.x, 0.08, focusZ + sp.z);
        this.tmpObj.rotation.set(0, 0, 0);
        this.tmpObj.scale.set(scale, 1, scale);
        this.tmpObj.updateMatrix();
        this.splashInst.setMatrixAt(i, this.tmpObj.matrix);
      }
      this.splashInst.instanceMatrix.needsUpdate = true;
    }

    // Wind-blown embers, ash & floating leaves
    const aCount = this.ashInst.count;
    const speedScale = this.mode === 'ash_storm' ? 1.55 : 0.72;
    for (let i = 0; i < aCount; i++) {
      const a = this.ashParticles[i];
      if (this.mode === 'clear' && a.isEmber && i % 2 === 0) {
        this.ashInst.setMatrixAt(i, this.zeroScale);
        continue;
      }
      a.x += (windVelX * speedScale + Math.sin(elapsedSec * 2.1 + a.phase) * 0.9) * dt;
      a.z += (windVelZ * speedScale + Math.cos(elapsedSec * 1.8 + a.phase) * 0.9) * dt;
      a.y += a.vy * dt;

      if (a.y > 16 || a.y < 0.15) {
        a.y = a.vy > 0 ? 0.3 + Math.random() * 2.0 : 12 + Math.random() * 3.5;
      }
      if (a.x > halfW) a.x -= VOLUME_W;
      if (a.x < -halfW) a.x += VOLUME_W;
      if (a.z > halfD) a.z -= VOLUME_D;
      if (a.z < -halfD) a.z += VOLUME_D;

      this.tmpObj.position.set(focusX + a.x, a.y, focusZ + a.z);
      this.tmpObj.rotation.set(
        elapsedSec * 1.5 + a.phase,
        elapsedSec * 2.2 + a.phase,
        elapsedSec * 0.9
      );
      this.tmpObj.scale.setScalar(a.size);
      this.tmpObj.updateMatrix();
      this.ashInst.setMatrixAt(i, this.tmpObj.matrix);
    }
    this.ashInst.instanceMatrix.needsUpdate = true;
  }

  public dispose(): void {
    this.rainGeo.dispose();
    this.rainMat.dispose();
    this.splashGeo.dispose();
    this.splashMat.dispose();
    this.ashGeo.dispose();
    this.ashMat.dispose();
  }
}
