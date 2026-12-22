import * as THREE from 'three';
import { GameAudioManager } from '../audio/AudioManager';
import { IsometricCameraController } from '../camera/IsometricCameraController';
import { DamageSystem } from '../combat/DamageSystem';
import { EffectsPool } from '../combat/EffectsPool';
import { ProjectileSystem } from '../combat/ProjectileSystem';
import { buildCityBlockWorld, CityBlockWorld } from '../world/CityBlockBuilder';
import { AtmosphericSkyDome, createAtmosphericSkyDome } from '../world/ProceduralTextures';
import { WeatherSystem } from '../world/WeatherSystem';
import { WindAndFoliageSystem } from '../world/WindAndFoliageSystem';
import { CivilianRescueGroup } from '../units/CivilianRescueGroup';
import { FactoryRescueGroup } from '../units/FactoryRescueGroup';
import { InfantrySquad } from '../units/InfantrySquad';
import { Mi8Helicopter } from '../units/Mi8Helicopter';
import { TigrSupportUnit } from '../units/TigrSupportUnit';
import { PlayerTank } from '../vehicles/PlayerTank';
import { ZombieManager } from '../zombies/ZombieManager';
import { InputManager } from './InputManager';
import { MissionController } from './MissionController';
import { RendererManager } from './RendererManager';
import {
  AppScreenMode,
  AudioSettings,
  BenchmarkResult,
  DiagnosticInfo,
  DiagnosticSceneMode,
  DynamicVehicleCollider,
  GameModeId,
  QualityPreset,
  TankTelemetry,
  WeatherMode
} from './types';

interface FrameSample {
  tMs: number;
  frameMs: number;
  cpuWorkMs: number;
  gpuTimeMs: number | null;
}

const PERF_WINDOW_MS = 10_000;
const MAX_WINDOW_SAMPLES = 2400;
const BENCHMARK_WARMUP_SEC = 1.0;
const BENCHMARK_SAMPLE_SEC = 10.0;

const BENCHMARK_ORDER: DiagnosticSceneMode[] = [
  'cube',
  'city_only',
  'city_with_tank',
  'city_tank_effects'
];

const MENU_FIRE_SPOTS: ReadonlyArray<{ x: number; y: number; z: number; scale: number }> = [
  { x: -19, y: 0.55, z: -2.5, scale: 1.3 },
  { x: 16, y: 0.65, z: -8.5, scale: 1.45 },
  { x: -34, y: 0.6, z: 12.0, scale: 1.35 },
  { x: -36, y: 15.6, z: -24.5, scale: 1.65 },
  { x: 42, y: 9.6, z: 22.0, scale: 1.5 },
  { x: 4, y: 0.6, z: -24.0, scale: 1.35 }
];

export const SCENE_MODE_LABELS: Record<DiagnosticSceneMode, string> = {
  cube: '1. Вращающийся куб',
  city_only: '2. Город без танка',
  city_with_tank: '3. Город с танком',
  city_tank_effects: '4. Город + танк + эффекты'
};

export class GameEngine {
  private readonly container: HTMLElement;
  private readonly rendererManager: RendererManager;
  private readonly scene: THREE.Scene;
  private readonly worldGroup = new THREE.Group();
  private readonly testSceneGroup = new THREE.Group();
  private readonly testCubeMesh: THREE.Mesh;
  private readonly testGeometries: THREE.BufferGeometry[] = [];
  private readonly testMaterials: THREE.Material[] = [];

  private readonly cameraController: IsometricCameraController;
  private readonly audioManager: GameAudioManager;
  private readonly damageSystem: DamageSystem;
  private readonly effectsPool: EffectsPool;
  private readonly projectileSystem: ProjectileSystem;
  private readonly cityWorld: CityBlockWorld;
  private readonly playerTank: PlayerTank;
  private readonly civilianRescue: CivilianRescueGroup;
  private readonly factoryRescue: FactoryRescueGroup;
  private readonly infantrySquad: InfantrySquad;
  private readonly mi8Helicopter: Mi8Helicopter;
  private readonly tigrSupport: TigrSupportUnit;
  private readonly missionController: MissionController;
  private readonly zombieManager: ZombieManager;
  public readonly inputManager: InputManager;

  private readonly raycaster = new THREE.Raycaster();
  private readonly aimWorldScratch = new THREE.Vector3();
  private readonly effectPosScratch = new THREE.Vector3();
  private readonly originVec = new THREE.Vector3(0, 0, 0);
  private readonly aimRingMesh: THREE.Mesh;
  private readonly aimRingGeo: THREE.RingGeometry;
  private readonly aimRingMat: THREE.MeshBasicMaterial;

  private readonly sunLight: THREE.DirectionalLight;
  private readonly hemiLight: THREE.HemisphereLight;
  private readonly rimLight: THREE.DirectionalLight;
  private readonly fireGlowLight: THREE.PointLight;
  private readonly skyDome: AtmosphericSkyDome;
  private readonly windFoliage: WindAndFoliageSystem;
  private readonly weatherSystem: WeatherSystem;

  private sunBaseIntensity = 2.15;
  private hemiBaseIntensity = 0.94;
  private rimBaseIntensity = 0.72;
  private weatherMode: WeatherMode = 'rain';

  private rafId: number | null = null;
  private lastTimestampMs = 0;
  private isPaused = false;
  private isDisposed = false;
  private screenMode: AppScreenMode = 'menu';
  private selectedMode: GameModeId = 'mission_1';
  private showcaseTimeSec = 0;
  private elapsedTimeSec = 0;
  private sceneMode: DiagnosticSceneMode = 'city_with_tank';
  private diagnosticsEnabled = false;
  private readonly voxelBlockedCheck = (x: number, z: number, radius: number): boolean =>
    this.cityWorld.worldPhysics.isPointBlockedForZombie(x, z, radius);

  private fpsAccumTime = 0;
  private fpsFrames = 0;
  private currentFps = 60;
  private hudEmitAccum = 0;
  private diagEmitAccum = 0;
  private frameTick = 0;

  // Rolling 10-second frame window
  private readonly rollingSamples: FrameSample[] = [];
  private cachedAvgFps10s = 60;
  private cachedOnePercentLowFps = 60;
  private cachedFrameTimeMs = 16.6;
  private cachedCpuWorkMs = 1.0;

  // Stress-effects generator for 'city_tank_effects' mode
  private stressEffectsAccum = 0;
  private stressEffectStep = 0;
    private trackDustAccum = 0;
  private playerExhaustAccum = 0;
  private menuFireAccum = 0;
  private menuFireStep = 0;
  private gameplayFireAccum = 0;
  private gameplayFireStep = 0;
  private outpostDustAccum = 0;
  private readonly dustPosScratch = new THREE.Vector3();
  private readonly exhaustPosScratch = new THREE.Vector3();
  private readonly activeDynamicVehicles: DynamicVehicleCollider[] = [];

  // Automated 4-scene benchmark suite
  private benchmarkRunning = false;
  private benchmarkIndex = 0;
  private benchmarkPhase: 'idle' | 'warmup' | 'sampling' = 'idle';
  private benchmarkTimerSec = 0;
  private benchmarkSamples: FrameSample[] = [];
  private benchmarkResults: BenchmarkResult[] = [];
  private benchmarkRestoreMode: DiagnosticSceneMode = 'city_with_tank';

  private readonly runtimeErrors: string[] = [];

  private readonly onTelemetry: (telemetry: TankTelemetry) => void;
  private readonly onDiagnostics: (diag: DiagnosticInfo) => void;
  private readonly onPauseStateChange: (paused: boolean) => void;

  private readonly resizeObserver: ResizeObserver;

  private readonly handleWindowError = (event: ErrorEvent): void => {
    this.recordError(`JS Error: ${event.message || 'Unknown error'}`);
  };

  private readonly handleUnhandledRejection = (event: PromiseRejectionEvent): void => {
    this.recordError(`Promise Rejection: ${String(event.reason)}`);
  };

  constructor(
    container: HTMLElement,
    onTelemetry: (telemetry: TankTelemetry) => void,
    onDiagnostics: (diag: DiagnosticInfo) => void,
    onPauseStateChange: (paused: boolean) => void
  ) {
    this.container = container;
    this.onTelemetry = onTelemetry;
    this.onDiagnostics = onDiagnostics;
    this.onPauseStateChange = onPauseStateChange;

    window.addEventListener('error', this.handleWindowError);
    window.addEventListener('unhandledrejection', this.handleUnhandledRejection);

    this.rendererManager = new RendererManager(container, (err) => this.recordError(err));

    this.scene = new THREE.Scene();
    this.scene.background = new THREE.Color(0x232a21);
    this.scene.fog = new THREE.FogExp2(0x232a21, 0.0052);

    const aspect = Math.max(1, container.clientWidth) / Math.max(1, container.clientHeight);
    this.cameraController = new IsometricCameraController(aspect);
    this.cameraController.resize(container.clientWidth, container.clientHeight);

    // Key + Hemisphere + Cool Opposite Rim + Pooled Fire PointLight
    this.hemiLight = new THREE.HemisphereLight(0xb2c3c8, 0x2c3024, 0.94);
    this.scene.add(this.hemiLight);

    this.sunLight = new THREE.DirectionalLight(0xf8edd5, 2.15);
    this.sunLight.position.set(42, 46, 22);
    this.sunLight.shadow.camera.near = 10;
    this.sunLight.shadow.camera.far = 135;
    const d = 32;
    this.sunLight.shadow.camera.left = -d;
    this.sunLight.shadow.camera.right = d;
    this.sunLight.shadow.camera.top = d;
    this.sunLight.shadow.camera.bottom = -d;
    this.sunLight.shadow.bias = -0.0006;
    this.sunLight.shadow.normalBias = 0.03;
    this.scene.add(this.sunLight);
    this.scene.add(this.sunLight.target);

    this.rimLight = new THREE.DirectionalLight(0x88acd4, 0.72);
    this.rimLight.position.set(-42, 26, -34);
    this.rimLight.castShadow = false;
    this.scene.add(this.rimLight);

    this.fireGlowLight = new THREE.PointLight(0xff7b28, 0, 28, 1.8);
    this.fireGlowLight.castShadow = false;
    this.scene.add(this.fireGlowLight);

    // Combat, Audio, Effects & Projectiles
    this.audioManager = new GameAudioManager();
    this.damageSystem = new DamageSystem();
    this.effectsPool = new EffectsPool();
    this.projectileSystem = new ProjectileSystem();

    // 3D City District, Atmospheric Sky, GPU Grass & Dynamic Weather inside worldGroup
    this.skyDome = createAtmosphericSkyDome();
    this.worldGroup.add(this.skyDome.mesh);

    this.cityWorld = buildCityBlockWorld(this.damageSystem, this.effectsPool);
    this.worldGroup.add(this.cityWorld.group);

    this.windFoliage = new WindAndFoliageSystem(this.cityWorld.colliders);
    this.worldGroup.add(this.windFoliage.group);

    this.weatherSystem = new WeatherSystem();
    this.weatherSystem.setWeatherMode(this.weatherMode);
    this.worldGroup.add(this.weatherSystem.group);

    this.worldGroup.add(this.effectsPool.group);
    this.worldGroup.add(this.projectileSystem.group);

    this.playerTank = new PlayerTank();
    this.worldGroup.add(this.playerTank.root);

    this.civilianRescue = new CivilianRescueGroup();
    this.factoryRescue = new FactoryRescueGroup();
    this.infantrySquad = new InfantrySquad();
    this.mi8Helicopter = new Mi8Helicopter();
    this.tigrSupport = new TigrSupportUnit();
    this.missionController = new MissionController();
    this.worldGroup.add(
      this.civilianRescue.group,
      this.factoryRescue.group,
      this.infantrySquad.group,
      this.mi8Helicopter.group,
      this.tigrSupport.group
    );

    this.zombieManager = new ZombieManager(
      this.damageSystem,
      this.effectsPool,
      this.playerTank,
      (intensity) => this.cameraController.addShake(intensity),
      this.rendererManager.currentQuality.preset,
      (kind) => this.audioManager.playZombieSound(kind)
    );
    this.worldGroup.add(this.zombieManager.group);

    // Ground Tactical Aim Reticle Ring
    this.aimRingGeo = new THREE.RingGeometry(0.95, 1.28, 24);
    this.aimRingGeo.rotateX(-Math.PI * 0.5);
    this.aimRingMat = new THREE.MeshBasicMaterial({
      color: 0x76ff03,
      transparent: true,
      opacity: 0.78,
      depthWrite: false
    });
    this.aimRingMesh = new THREE.Mesh(this.aimRingGeo, this.aimRingMat);
    this.aimRingMesh.position.y = 0.08;
    this.worldGroup.add(this.aimRingMesh);
    this.scene.add(this.worldGroup);

    // Diagnostic Test Scene (Simple Lit Cube + Ground)
    const testGroundGeo = new THREE.PlaneGeometry(24, 24);
    testGroundGeo.rotateX(-Math.PI * 0.5);
    const testGroundMat = new THREE.MeshLambertMaterial({ color: 0x2f4f4f });
    const testGround = new THREE.Mesh(testGroundGeo, testGroundMat);
    testGround.receiveShadow = true;

    const testCubeGeo = new THREE.BoxGeometry(3.2, 3.2, 3.2);
    const testCubeMat = new THREE.MeshLambertMaterial({ color: 0xff7043 });
    this.testCubeMesh = new THREE.Mesh(testCubeGeo, testCubeMat);
    this.testCubeMesh.position.set(0, 2.0, 0);
    this.testCubeMesh.castShadow = true;

    this.testGeometries.push(testGroundGeo, testCubeGeo);
    this.testMaterials.push(testGroundMat, testCubeMat);
    this.testSceneGroup.add(testGround, this.testCubeMesh);
    this.testSceneGroup.visible = false;
    this.scene.add(this.testSceneGroup);

    this.applyQualityToLightsAndEffects();
    this.configureMenuShowcaseState();
    this.applySceneModeVisibility();
    this.syncMenuShowcaseCamera(1);

    this.inputManager = new InputManager(container, () => {
      if (this.screenMode === 'playing') {
        this.togglePause();
      }
    });

    this.resizeObserver = new ResizeObserver((entries) => {
      for (const entry of entries) {
        const w = entry.contentRect.width;
        const h = entry.contentRect.height;
        if (w > 0 && h > 0) {
          this.rendererManager.setSize(w, h);
          this.cameraController.resize(w, h);
        }
      }
    });
    this.resizeObserver.observe(container);

    this.emitTelemetry(true);
    this.emitDiagnostics(true);
    this.startLoop();
  }

  private recordError(msg: string): void {
    if (!this.runtimeErrors.includes(msg)) {
      this.runtimeErrors.push(msg);
      if (this.runtimeErrors.length > 8) {
        this.runtimeErrors.shift();
      }
      this.emitDiagnostics(true);
    }
  }

  private applyQualityToLightsAndEffects(): void {
    const q = this.rendererManager.currentQuality;
    this.effectsPool.setEffectsScale(q.effectsScale);
    this.windFoliage.setQualityPreset(q.preset);
    this.weatherSystem.setQualityPreset(q.preset);
    this.sunLight.castShadow = q.shadowsEnabled;
    this.cityWorld.worldPhysics.voxelBuildings.setShadowCastingEnabled(q.preset === 'high');

    if (q.shadowsEnabled) {
      if (
        this.sunLight.shadow.mapSize.width !== q.shadowMapSize ||
        this.sunLight.shadow.mapSize.height !== q.shadowMapSize
      ) {
        this.sunLight.shadow.map?.dispose();
        this.sunLight.shadow.map = null;
        this.sunLight.shadow.mapSize.set(q.shadowMapSize, q.shadowMapSize);
      }
      this.sunLight.shadow.needsUpdate = true;
    } else {
      this.sunLight.shadow.map?.dispose();
      this.sunLight.shadow.map = null;
    }
  }

  private applySceneModeVisibility(): void {
    const isCube = this.sceneMode === 'cube';
    const isCityOnly = this.sceneMode === 'city_only';

    const isMenuShowcase = this.screenMode === 'menu' && this.sceneMode === 'city_with_tank' && !this.benchmarkRunning;
    this.testSceneGroup.visible = isCube;
    this.worldGroup.visible = !isCube;
    this.weatherSystem.group.visible = !isCube && !isCityOnly;
    this.playerTank.root.visible = !isCube && !isCityOnly;
    this.civilianRescue.group.visible = !isCube && !isCityOnly && !isMenuShowcase;
    this.factoryRescue.group.visible = !isCube && !isCityOnly && !isMenuShowcase;
    this.infantrySquad.group.visible = !isCube && !isCityOnly && !isMenuShowcase;
    this.mi8Helicopter.group.visible = !isCube && !isCityOnly && this.mi8Helicopter.isActive();
    this.tigrSupport.group.visible = !isCube && !isCityOnly && !isMenuShowcase;
    this.zombieManager.group.visible = !isCube && !isCityOnly;
    this.aimRingMesh.visible = !isCube && !isCityOnly && !isMenuShowcase;
    this.projectileSystem.group.visible = !isCube && !isCityOnly && !isMenuShowcase;
    this.effectsPool.group.visible = !isCube && !isCityOnly;

    const target =
      isCube || isCityOnly ? this.originVec : this.playerTank.position;
    this.cameraController.syncImmediate(target);
  }

  private applyAtmosphereMood(burningMenu: boolean): void {
    if (burningMenu) {
      (this.scene.background as THREE.Color).setHex(0x211716);
      if (this.scene.fog instanceof THREE.FogExp2) {
        this.scene.fog.color.setHex(0x261a16);
        this.scene.fog.density = 0.0054;
      }
      this.skyDome.setColors(0x1f191d, 0x4f2c20, 0xff7e3a);
      this.sunLight.color.setHex(0xffbe86);
      this.hemiLight.color.setHex(0xc49c82);
      this.hemiLight.groundColor.setHex(0x2a201a);
      this.rimLight.color.setHex(0x7c9bc0);
      this.sunBaseIntensity = 2.05;
      this.hemiBaseIntensity = 0.92;
      this.rimBaseIntensity = 0.78;
    } else if (this.weatherMode === 'rain') {
      (this.scene.background as THREE.Color).setHex(0x2a343b);
      if (this.scene.fog instanceof THREE.FogExp2) {
        this.scene.fog.color.setHex(0x313c42);
        this.scene.fog.density = 0.0055;
      }
      this.skyDome.setColors(0x253544, 0x4a5962, 0x9ab0bd);
      this.sunLight.color.setHex(0xdceaf4);
      this.hemiLight.color.setHex(0xacc0cc);
      this.hemiLight.groundColor.setHex(0x293028);
      this.rimLight.color.setHex(0x88b4dc);
      this.sunBaseIntensity = 1.75;
      this.hemiBaseIntensity = 0.98;
      this.rimBaseIntensity = 0.85;
    } else if (this.weatherMode === 'ash_storm') {
      (this.scene.background as THREE.Color).setHex(0x2c221c);
      if (this.scene.fog instanceof THREE.FogExp2) {
        this.scene.fog.color.setHex(0x3a2a1f);
        this.scene.fog.density = 0.0064;
      }
      this.skyDome.setColors(0x2c201a, 0x5d3d29, 0xff8c3c);
      this.sunLight.color.setHex(0xffc98e);
      this.hemiLight.color.setHex(0xc9a585);
      this.hemiLight.groundColor.setHex(0x2f251e);
      this.rimLight.color.setHex(0x8ca2b8);
      this.sunBaseIntensity = 1.98;
      this.hemiBaseIntensity = 0.88;
      this.rimBaseIntensity = 0.7;
    } else {
      (this.scene.background as THREE.Color).setHex(0x3b4d5a);
      if (this.scene.fog instanceof THREE.FogExp2) {
        this.scene.fog.color.setHex(0x4c5852);
        this.scene.fog.density = 0.0036;
      }
      this.skyDome.setColors(0x2e5173, 0x7e8d87, 0xffcf7e);
      this.sunLight.color.setHex(0xfff1d4);
      this.hemiLight.color.setHex(0xc5d4d9);
      this.hemiLight.groundColor.setHex(0x353c2b);
      this.rimLight.color.setHex(0x8fb4dc);
      this.sunBaseIntensity = 2.42;
      this.hemiBaseIntensity = 1.02;
      this.rimBaseIntensity = 0.65;
    }
    this.sunLight.intensity = this.sunBaseIntensity;
    this.hemiLight.intensity = this.hemiBaseIntensity;
    this.rimLight.intensity = this.rimBaseIntensity;
  }

  public setWeatherMode(mode: WeatherMode): void {
    if (this.weatherMode === mode) return;
    this.weatherMode = mode;
    this.weatherSystem.setWeatherMode(mode);
    const isMenuShowcase =
      this.screenMode === 'menu' &&
      this.sceneMode === 'city_with_tank' &&
      !this.benchmarkRunning;
    this.applyAtmosphereMood(isMenuShowcase);
    this.emitTelemetry(true);
  }

  public getWeatherMode(): WeatherMode {
    return this.weatherMode;
  }

  private configureMenuShowcaseState(): void {
    this.cityWorld.resetWorld();
    this.effectsPool.resetAllEffects();
    this.projectileSystem.resetAll();
    this.zombieManager.resetAllZombies();
    this.mi8Helicopter.reset();
    this.tigrSupport.reset();
    this.infantrySquad.reset();
    this.civilianRescue.reset();
    this.factoryRescue.reset();
    this.menuFireAccum = 0;

    this.applyAtmosphereMood(true);

    // Park the currently chosen vehicle on burning Prospekt Avtozavodtsev while zombies roam nearby
    if (this.selectedMode === 'mission_1') {
      this.playerTank.setVehicleType('btr80');
      this.playerTank.setSpawnPosition(11, 1.5, -Math.PI * 0.62);
    } else {
      this.playerTank.setVehicleType('abrams');
      this.playerTank.setSpawnPosition(7, 2.0, -Math.PI * 0.58);
    }
    this.playerTank.resetForNewRun();

    this.effectsPool.setAmbientFires(MENU_FIRE_SPOTS);
    this.zombieManager.spawnMenuWanderers(
      0,
      -4,
      this.cityWorld.colliders,
      this.cityWorld.worldHalfBound,
      this.cityWorld.worldPhysics
    );
  }

  private syncMenuShowcaseCamera(dt: number): void {
    this.cameraController.updateShowcaseOrbit(this.showcaseTimeSec, dt, 0, 6.5, -17);
    this.sunLight.position.set(46, 42, 24);
    this.sunLight.target.position.set(0, 0, -16);
  }

  public setSelectedMode(mode: GameModeId): void {
    if (this.selectedMode === mode) return;
    this.selectedMode = mode;
    if (this.screenMode === 'menu') {
      this.configureMenuShowcaseState();
      this.applySceneModeVisibility();
      this.syncMenuShowcaseCamera(1);
    }
    this.emitTelemetry(true);
  }

  public startNewGame(mode?: GameModeId): void {
    if (mode) {
      this.selectedMode = mode;
    }
    if (this.benchmarkRunning) {
      this.stopBenchmarkSuite(false);
    }
    this.screenMode = 'playing';
    this.sceneMode = 'city_with_tank';
    this.isPaused = false;
    this.outpostDustAccum = 0;
    this.audioManager.unlock();
    this.onPauseStateChange(false);

    this.cityWorld.resetWorld();
    this.effectsPool.resetAllEffects();
    this.projectileSystem.resetAll();
    this.applyAtmosphereMood(false);
    this.effectsPool.setAmbientFires(this.cityWorld.burningFireSpots);
    this.gameplayFireAccum = 0;

    this.missionController.startMission(
      this.selectedMode,
      this.playerTank,
      this.zombieManager,
      this.infantrySquad,
      this.mi8Helicopter,
      this.cityWorld.militaryBase,
      this.cityWorld.worldPhysics,
      this.cityWorld.worldHalfBound,
      this.cityWorld.colliders,
      this.civilianRescue,
      this.tigrSupport,
      this.factoryRescue
    );

    this.applySceneModeVisibility();
    this.cameraController.syncImmediate(this.playerTank.position);
    this.emitTelemetry(true);
    this.emitDiagnostics(true);
  }

  public confirmBriefing(): void {
    this.audioManager.unlock();
    this.missionController.confirmCommanderBriefing(this.cityWorld.militaryBase);
    this.emitTelemetry(true);
  }

  public callMi8Reinforcement(): boolean {
    const called = this.missionController.callMi8Reinforcement(
      this.playerTank,
      this.mi8Helicopter,
      this.infantrySquad,
      this.cityWorld.worldMinX,
      this.cityWorld.worldHalfBound
    );
    if (called) {
      this.emitTelemetry(true);
    }
    return called;
  }

  public callTigrReinforcement(): boolean {
    const called = this.missionController.callTigrReinforcement(
      this.playerTank,
      this.tigrSupport,
      this.cityWorld.colliders,
      this.cityWorld.worldPhysics,
      this.cityWorld.worldMinX,
      this.cityWorld.worldHalfBound,
      this.effectsPool
    );
    if (called) {
      this.emitTelemetry(true);
    }
    return called;
  }

  public returnToMainMenu(): void {
    if (this.benchmarkRunning) {
      this.stopBenchmarkSuite(false);
    }
    this.screenMode = 'menu';
    this.sceneMode = 'city_with_tank';
    this.isPaused = false;
    this.onPauseStateChange(false);

    this.configureMenuShowcaseState();
    this.applySceneModeVisibility();
    this.syncMenuShowcaseCamera(1);
    this.emitTelemetry(true);
    this.emitDiagnostics(true);
  }

  public setQualityPreset(preset: QualityPreset): void {
    this.rendererManager.applyQuality(preset);
    this.applyQualityToLightsAndEffects();
    this.zombieManager.setQualityPreset(preset);
    this.resetRollingMetrics();
    this.emitTelemetry(true);
    this.emitDiagnostics(true);
  }

  public repairTankArmor(): void {
    this.playerTank.repairArmor();
    this.emitTelemetry(true);
  }

  public setDiagnosticSceneMode(mode: DiagnosticSceneMode): void {
    if (this.benchmarkRunning) {
      this.stopBenchmarkSuite(false);
    }
    this.sceneMode = mode;
    this.stressEffectsAccum = 0;
    this.applySceneModeVisibility();
    this.resetRollingMetrics();
    this.emitTelemetry(true);
    this.emitDiagnostics(true);
  }

  public startBenchmarkSuite(): void {
    this.benchmarkRestoreMode = this.sceneMode;
    this.benchmarkRunning = true;
    this.benchmarkIndex = 0;
    this.benchmarkPhase = 'warmup';
    this.benchmarkTimerSec = BENCHMARK_WARMUP_SEC;
    this.benchmarkSamples = [];
    this.benchmarkResults = [];
    this.isPaused = false;

    this.sceneMode = BENCHMARK_ORDER[0];
    this.stressEffectsAccum = 0;
    this.applySceneModeVisibility();
    this.resetRollingMetrics();
    this.emitTelemetry(true);
    this.emitDiagnostics(true);
  }

  public stopBenchmarkSuite(restoreMode = true): void {
    if (!this.benchmarkRunning) return;
    this.benchmarkRunning = false;
    this.benchmarkPhase = 'idle';
    this.benchmarkTimerSec = 0;
    this.benchmarkSamples = [];
    if (restoreMode) {
      this.sceneMode = this.benchmarkRestoreMode;
      this.applySceneModeVisibility();
      this.resetRollingMetrics();
    }
    this.emitTelemetry(true);
    this.emitDiagnostics(true);
  }

  public toggleDiagnostics(): boolean {
    this.setDiagnosticsEnabled(!this.diagnosticsEnabled);
    return this.diagnosticsEnabled;
  }

  public setDiagnosticsEnabled(enabled: boolean): void {
    this.diagnosticsEnabled = enabled;
    if (enabled) {
      this.emitDiagnostics(true);
    }
  }

  public setPaused(paused: boolean): void {
    if (this.isPaused === paused) return;
    this.isPaused = paused;
    this.onPauseStateChange(paused);
    this.emitTelemetry(true);
  }

  public togglePause(): void {
    this.setPaused(!this.isPaused);
  }

  public setAudioMuted(muted: boolean): void {
    this.audioManager.setMuted(muted);
  }

  public isAudioMuted(): boolean {
    return this.audioManager.isMuted();
  }

  public getAudioSettings(): AudioSettings {
    return this.audioManager.getSettings();
  }

  public setAudioVolumes(partial: Partial<Omit<AudioSettings, 'muted'>>): void {
    this.audioManager.setVolumes(partial);
  }

  private resetRollingMetrics(): void {
    this.rollingSamples.length = 0;
    this.fpsAccumTime = 0;
    this.fpsFrames = 0;
  }

  private computeSampleStats(samples: readonly FrameSample[]): {
    avgFps: number;
    onePercentLowFps: number;
    avgFrameMs: number;
    avgCpuWorkMs: number;
    avgGpuTimeMs: number | null;
    windowSec: number;
  } {
    const n = samples.length;
    if (n === 0) {
      return {
        avgFps: this.currentFps,
        onePercentLowFps: this.currentFps,
        avgFrameMs: 16.6,
        avgCpuWorkMs: 1.0,
        avgGpuTimeMs: this.rendererManager.lastGpuTimeMs,
        windowSec: 0
      };
    }

    let sumFrameMs = 0;
    let sumCpuMs = 0;
    let sumGpuMs = 0;
    let gpuCount = 0;
    const frameTimes = new Array<number>(n);

    for (let i = 0; i < n; i++) {
      const s = samples[i];
      sumFrameMs += s.frameMs;
      sumCpuMs += s.cpuWorkMs;
      frameTimes[i] = s.frameMs;
      if (s.gpuTimeMs !== null) {
        sumGpuMs += s.gpuTimeMs;
        gpuCount++;
      }
    }

    frameTimes.sort((a, b) => b - a);
    const slowestCount = Math.max(1, Math.ceil(n * 0.01));
    let slowestSum = 0;
    for (let i = 0; i < slowestCount; i++) {
      slowestSum += frameTimes[i];
    }
    const slowestAvgMs = slowestSum / slowestCount;
    const avgFrameMs = sumFrameMs / n;

    return {
      avgFps: Math.round((n * 1000) / Math.max(1, sumFrameMs)),
      onePercentLowFps: Math.round(1000 / Math.max(0.1, slowestAvgMs)),
      avgFrameMs: Number(avgFrameMs.toFixed(1)),
      avgCpuWorkMs: Number((sumCpuMs / n).toFixed(2)),
      avgGpuTimeMs: gpuCount > 0 ? Number((sumGpuMs / gpuCount).toFixed(2)) : null,
      windowSec: Number(Math.min(10, sumFrameMs / 1000).toFixed(1))
    };
  }

  private advanceBenchmark(dt: number, sample: FrameSample): void {
    if (!this.benchmarkRunning) return;

    this.benchmarkTimerSec -= dt;
    if (this.benchmarkPhase === 'sampling') {
      this.benchmarkSamples.push(sample);
    }

    if (this.benchmarkTimerSec > 0) return;

    if (this.benchmarkPhase === 'warmup') {
      this.benchmarkPhase = 'sampling';
      this.benchmarkTimerSec = BENCHMARK_SAMPLE_SEC;
      this.benchmarkSamples = [];
      this.emitDiagnostics(true);
      return;
    }

    // Sampling phase finished for current mode
    const stats = this.computeSampleStats(this.benchmarkSamples);
    const renderer = this.rendererManager.renderer;
    const mode = BENCHMARK_ORDER[this.benchmarkIndex];

    this.benchmarkResults.push({
      mode,
      label: SCENE_MODE_LABELS[mode],
      sampleCount: this.benchmarkSamples.length,
      durationSec: stats.windowSec,
      avgFps: stats.avgFps,
      onePercentLowFps: stats.onePercentLowFps,
      avgFrameTimeMs: stats.avgFrameMs,
      avgCpuWorkMs: stats.avgCpuWorkMs,
      avgGpuTimeMs: stats.avgGpuTimeMs,
      drawCalls: renderer ? renderer.info.render.calls : 0,
      triangles: renderer ? renderer.info.render.triangles : 0
    });

    this.benchmarkIndex++;
    if (this.benchmarkIndex >= BENCHMARK_ORDER.length) {
      this.benchmarkRunning = false;
      this.benchmarkPhase = 'idle';
      this.benchmarkTimerSec = 0;
      this.benchmarkSamples = [];
      this.sceneMode = this.benchmarkRestoreMode;
      this.applySceneModeVisibility();
      this.resetRollingMetrics();
      this.emitTelemetry(true);
      this.emitDiagnostics(true);
      return;
    }

    this.sceneMode = BENCHMARK_ORDER[this.benchmarkIndex];
    this.stressEffectsAccum = 0;
    this.benchmarkPhase = 'warmup';
    this.benchmarkTimerSec = BENCHMARK_WARMUP_SEC;
    this.benchmarkSamples = [];
    this.applySceneModeVisibility();
    this.resetRollingMetrics();
    this.emitTelemetry(true);
    this.emitDiagnostics(true);
  }

  private spawnStressEffectBurst(): void {
    this.stressEffectStep = (this.stressEffectStep + 1) % 4;
    const offsets: readonly [number, number][] = [
      [-9, -8],
      [9, -8],
      [-9, 8],
      [9, 8]
    ];
    const [ox, oz] = offsets[this.stressEffectStep];
    this.effectPosScratch.set(
      this.playerTank.position.x + ox,
      0.9,
      this.playerTank.position.z + oz
    );
    this.effectsPool.spawnExplosion(this.effectPosScratch, 4.4, 14);
    this.effectsPool.spawnMuzzleBlast(
      this.effectPosScratch.set(
        this.playerTank.position.x,
        1.75,
        this.playerTank.position.z - 4.4
      ),
      this.playerTank.turretWorldYaw
    );
  }

  private startLoop(): void {
    this.lastTimestampMs = performance.now();
    const tick = (nowMs: number): void => {
      if (this.isDisposed) return;
      this.rafId = requestAnimationFrame(tick);

      const rawFrameMs = Math.min(1000, Math.max(0.1, nowMs - this.lastTimestampMs));
      this.lastTimestampMs = nowMs;
      const dt = Math.min(0.05, Math.max(0.001, rawFrameMs / 1000));

      this.fpsAccumTime += rawFrameMs / 1000;
      this.fpsFrames++;
      if (this.fpsAccumTime >= 0.5) {
        this.currentFps = Math.round(this.fpsFrames / this.fpsAccumTime);
        this.fpsAccumTime = 0;
        this.fpsFrames = 0;
      }

      const workStartMs = performance.now();

      const input = this.inputManager.sampleAndResetDeltas();
      const isMenuShowcase =
        this.screenMode === 'menu' &&
        this.sceneMode === 'city_with_tank' &&
        !this.benchmarkRunning;

      if (!isMenuShowcase) {
        if (Math.abs(input.zoomDelta) > 0.001) {
          this.cameraController.adjustZoom(input.zoomDelta);
        }
        if (Math.abs(input.cameraOrbitDelta) > 0.0001) {
          this.cameraController.adjustOrbit(input.cameraOrbitDelta);
        }
      }

      if (isMenuShowcase) {
        this.showcaseTimeSec += dt;
        const wind = this.windFoliage.sampleWind(this.showcaseTimeSec, this.weatherSystem.getWindBoost());
        this.weatherSystem.update(dt, this.showcaseTimeSec, 0, -14, wind);
        const wetness = this.weatherSystem.getWetness();
        this.windFoliage.update(this.showcaseTimeSec, this.playerTank.position, wind);
        this.windFoliage.setWetSurface(wetness);
        this.cityWorld.setWetSurface(wetness);
        this.cityWorld.worldPhysics.setWindAndWeather(
          this.showcaseTimeSec,
          wind.dirX,
          wind.dirZ,
          wind.strength,
          wetness
        );
        this.playerTank.setWetSurface(wetness);
        this.cityWorld.updateEnvironment(dt, this.showcaseTimeSec, wind.strength);
        this.skyDome.mesh.position.set(0, 0, -14);
        this.updateAtmosphereLights(this.showcaseTimeSec, 0, -14, MENU_FIRE_SPOTS);

        const baseYaw = this.playerTank.hullYaw;
        this.playerTank.parts.turretPivot.rotation.y = baseYaw + Math.sin(this.showcaseTimeSec * 0.45) * 0.28;

        this.zombieManager.updateMenuWanderers(
          dt,
          this.cityWorld.colliders,
          this.cityWorld.worldHalfBound,
          this.cityWorld.worldPhysics,
          this.cityWorld.worldMinX
        );

        this.menuFireAccum += dt;
        if (this.menuFireAccum >= 0.14) {
          this.menuFireAccum = 0;
          const spot = MENU_FIRE_SPOTS[this.menuFireStep % MENU_FIRE_SPOTS.length];
          this.menuFireStep++;
          this.effectsPool.spawnAmbientSmokePlume(spot.x, spot.y, spot.z, spot.scale);
        }
        this.effectsPool.update(dt, wind.dirX * wind.strength * 1.4, wind.dirZ * wind.strength * 1.4);
        this.syncMenuShowcaseCamera(dt);
      } else {
        if (!this.isPaused) {
          this.elapsedTimeSec += dt;
          if (this.sceneMode === 'cube') {
            this.testCubeMesh.rotation.y += dt * 1.15;
            this.testCubeMesh.rotation.x += dt * 0.45;
          } else if (this.sceneMode === 'city_only') {
            this.skyDome.mesh.position.set(0, 0, 0);
            const wind = this.windFoliage.sampleWind(this.elapsedTimeSec, 1.0);
            this.windFoliage.update(this.elapsedTimeSec, this.originVec, wind);
            this.cityWorld.worldPhysics.setWindAndWeather(
              this.elapsedTimeSec,
              wind.dirX,
              wind.dirZ,
              wind.strength,
              0
            );
            this.cityWorld.updateEnvironment(dt, this.elapsedTimeSec, wind.strength);
          } else {
            const wind = this.windFoliage.sampleWind(this.elapsedTimeSec, this.weatherSystem.getWindBoost());
            this.weatherSystem.update(
              dt,
              this.elapsedTimeSec,
              this.playerTank.position.x,
              this.playerTank.position.z,
              wind
            );
            const wetness = this.weatherSystem.getWetness();
            this.windFoliage.update(this.elapsedTimeSec, this.playerTank.position, wind);
            this.windFoliage.setWetSurface(wetness);
            this.cityWorld.setWetSurface(wetness);
            this.cityWorld.worldPhysics.setWindAndWeather(
              this.elapsedTimeSec,
              wind.dirX,
              wind.dirZ,
              wind.strength,
              wetness
            );
            this.playerTank.setWetSurface(wetness);
            this.cityWorld.updateEnvironment(dt, this.elapsedTimeSec, wind.strength);
            this.skyDome.mesh.position.set(this.playerTank.position.x, 0, this.playerTank.position.z);
            this.updateAtmosphereLights(
              this.elapsedTimeSec,
              this.playerTank.position.x,
              this.playerTank.position.z,
              this.cityWorld.burningFireSpots
            );
            const missionStageNow = this.missionController.getSnapshot().missionStage;
            const inBriefingModal = missionStageNow === 'briefing_modal';
            const inCutsceneStage =
              missionStageNow === 'village_rescue' ||
              missionStageNow === 'build_outpost' ||
              missionStageNow === 'convoy_arrival' ||
              missionStageNow === 'victory';

            this.aimRingMesh.visible = !inBriefingModal && !inCutsceneStage;

            if (!inBriefingModal) {
              this.activeDynamicVehicles.length = 0;
              const supTigrObs = this.tigrSupport.getColliderDescriptor();
              if (supTigrObs) this.activeDynamicVehicles.push(supTigrObs);
              const evacTigrObs = this.factoryRescue.getColliderDescriptor();
              if (evacTigrObs) this.activeDynamicVehicles.push(evacTigrObs);
              this.cityWorld.militaryBase.appendConvoyColliders(this.activeDynamicVehicles);

              if (!inCutsceneStage) {
                this.playerTank.update(
                  dt,
                  input,
                  this.cityWorld.colliders,
                  this.cityWorld.worldHalfBound,
                  this.raycaster,
                  this.cameraController.camera,
                  this.cameraController.getOrbitAngle(),
                  this.cityWorld.worldPhysics,
                  this.effectsPool,
                  this.cityWorld.worldMinX,
                  this.activeDynamicVehicles
                );

                this.playerTank.updateWeapon(
                  dt,
                  input.fireRequested,
                  this.projectileSystem,
                  this.effectsPool,
                  this.audioManager,
                  (intensity) => this.cameraController.addShake(intensity),
                  (pos) => this.zombieManager.notifySoundEvent(pos, 38),
                  input.mgFireHeld,
                  this.zombieManager.getEntities(),
                  this.cityWorld.colliders,
                  this.voxelBlockedCheck
                );
              } else {
                // Smoothly coast player vehicle to a halt during cutscene
                this.playerTank.speed *= Math.exp(-5.5 * dt);
              }

              this.projectileSystem.update(
                dt,
                this.cityWorld.colliders,
                this.cityWorld.worldHalfBound,
                this.damageSystem,
                this.effectsPool,
                this.audioManager,
                (intensity) => this.cameraController.addShake(intensity),
                (pos) => this.zombieManager.notifySoundEvent(pos, 46),
                this.cityWorld.worldPhysics,
                this.cityWorld.worldMinX
              );

              const tankVx = this.playerTank.getVelocityX();
              const tankVz = this.playerTank.getVelocityZ();

              this.zombieManager.update(
                dt,
                this.playerTank.position,
                this.cityWorld.colliders,
                this.cityWorld.worldHalfBound,
                tankVx,
                tankVz,
                this.playerTank.hullYaw,
                this.playerTank.speed,
                this.cityWorld.worldPhysics,
                (intensity) => {
                  this.playerTank.applySuspensionBump(intensity);
                  this.cameraController.addShake(intensity * 0.38);
                  this.audioManager.playCrushThud(intensity);
                },
                this.cityWorld.worldMinX,
                this.activeDynamicVehicles,
                (vehId, intensity) => {
                  if (vehId === 'tigr_support') {
                    this.tigrSupport.applySuspensionBump(intensity);
                  }
                }
              );

              this.infantrySquad.update(
                dt,
                this.playerTank,
                this.zombieManager.getEntities(),
                this.cityWorld.colliders,
                this.cityWorld.worldHalfBound,
                this.cityWorld.worldMinX,
                this.projectileSystem,
                this.effectsPool,
                this.voxelBlockedCheck,
                this.audioManager
              );

              this.civilianRescue.update(
                dt,
                this.elapsedTimeSec,
                this.cityWorld.colliders,
                this.zombieManager.getEntities(),
                this.playerTank.position,
                this.playerTank.tankRadius,
                this.effectsPool
              );

              this.factoryRescue.update(
                dt,
                this.elapsedTimeSec,
                wind.strength,
                this.cityWorld.colliders,
                this.zombieManager.getEntities(),
                this.playerTank.position,
                this.playerTank.tankRadius,
                this.effectsPool,
                this.cityWorld.worldPhysics,
                this.playerTank.hullYaw
              );

              this.tigrSupport.update(
                dt,
                this.elapsedTimeSec,
                wind.strength,
                this.playerTank,
                this.zombieManager.getEntities(),
                this.cityWorld.colliders,
                this.cityWorld.worldHalfBound,
                this.cityWorld.worldMinX,
                this.projectileSystem,
                this.effectsPool,
                this.voxelBlockedCheck,
                this.audioManager,
                this.cityWorld.worldPhysics,
                this.activeDynamicVehicles
              );

              this.mi8Helicopter.update(dt, this.effectsPool);

              this.missionController.update(
                dt,
                this.playerTank,
                this.zombieManager,
                this.infantrySquad,
                this.mi8Helicopter,
                this.cityWorld.militaryBase,
                this.cityWorld.worldPhysics,
                this.cityWorld.colliders,
                (intensity) => this.cameraController.addShake(intensity),
                this.civilianRescue,
                this.tigrSupport,
                this.factoryRescue
              );

              if (missionStageNow === 'build_outpost') {
                this.outpostDustAccum += dt;
                if (this.outpostDustAccum >= 0.24) {
                  this.outpostDustAccum = 0;
                  const ang = Math.random() * Math.PI * 2;
                  const rad = 2.0 + Math.random() * 5.8;
                  this.dustPosScratch.set(Math.cos(ang) * rad, 0.35, -26.2 + Math.sin(ang) * rad * 0.65);
                  this.effectsPool.spawnTrackDust(this.dustPosScratch, ang, 4.0);
                }
              }

              this.cityWorld.worldPhysics.update(
                dt,
                this.cityWorld.worldHalfBound,
                this.playerTank.position,
                this.playerTank.tankRadius,
                tankVx,
                tankVz,
                this.playerTank.hullYaw,
                this.cityWorld.worldMinX,
                this.playerTank.vehicleType === 'btr80'
              );

              // Continuous vehicle engine diesel exhaust smoke (BTR-80A / Abrams)
              this.playerExhaustAccum += dt;
              const absVehicleSpeed = Math.abs(this.playerTank.speed);
              const exhaustInterval = absVehicleSpeed > 2.2 ? 0.12 : 0.28;
              if (this.playerExhaustAccum >= exhaustInterval) {
                this.playerExhaustAccum = 0;
                this.playerTank.getExhaustWorldPosition(this.exhaustPosScratch);
                const throttleNorm = THREE.MathUtils.clamp(absVehicleSpeed / 14 + 0.24, 0.24, 1.0);
                this.effectsPool.spawnExhaustSmoke(
                  this.exhaustPosScratch,
                  Math.sin(this.playerTank.hullYaw),
                  Math.cos(this.playerTank.hullYaw),
                  throttleNorm
                );
              }

              if (absVehicleSpeed > 1.8) {
                this.trackDustAccum += dt;
                if (this.trackDustAccum >= 0.115) {
                  this.trackDustAccum = 0;
                  this.effectsPool.spawnTrackDust(
                    this.playerTank.position,
                    this.playerTank.hullYaw,
                    this.playerTank.speed
                  );
                }
              } else {
                this.trackDustAccum = 0.08;
              }
            }

            // Emit continuous smoke plumes from ALL burning wrecks, burning windows, and factory smokestacks near player
            const fireSpots = this.cityWorld.burningFireSpots;
            if (fireSpots.length > 0) {
              this.gameplayFireAccum += dt;
              if (this.gameplayFireAccum >= 0.14) {
                this.gameplayFireAccum = 0;
                let emitted = 0;
                const total = fireSpots.length;
                for (let checked = 0; checked < total && emitted < 3; checked++) {
                  const spot = fireSpots[this.gameplayFireStep % total];
                  this.gameplayFireStep++;
                  const dx = spot.x - this.playerTank.position.x;
                  const dz = spot.z - this.playerTank.position.z;
                  if (dx * dx + dz * dz < 95 * 95) {
                    this.effectsPool.spawnAmbientSmokePlume(spot.x, spot.y, spot.z, spot.scale * 0.92);
                    emitted++;
                  }
                }
              }
            }

            if (this.sceneMode === 'city_tank_effects') {
              this.stressEffectsAccum += dt;
              if (this.stressEffectsAccum >= 0.42) {
                this.stressEffectsAccum = 0;
                this.spawnStressEffectBurst();
              }
            }

            const windVel = this.windFoliage.sampleWind(this.elapsedTimeSec, this.weatherSystem.getWindBoost());
            this.effectsPool.update(
              dt,
              windVel.dirX * windVel.strength * 1.4,
              windVel.dirZ * windVel.strength * 1.4
            );
          }
        }

        const currentStage = this.missionController.getSnapshot().missionStage;
        const followTarget =
          this.sceneMode === 'cube' || this.sceneMode === 'city_only'
            ? this.originVec
            : this.playerTank.position;

        if (
          this.sceneMode === 'city_with_tank' &&
          this.screenMode === 'playing' &&
          currentStage === 'village_rescue'
        ) {
          const uf = this.civilianRescue.getUralFocusPoint();
          this.cameraController.updateCutsceneFocus(uf.x, uf.z, this.elapsedTimeSec, dt, 30.5, 42);
          this.sunLight.position.set(uf.x + 44, 46, uf.z + 24);
          this.sunLight.target.position.set(uf.x, 0, uf.z);
          this.rimLight.position.set(uf.x - 42, 26, uf.z - 34);
          this.skyDome.mesh.position.set(uf.x, 0, uf.z);
        } else if (
          this.sceneMode === 'city_with_tank' &&
          this.screenMode === 'playing' &&
          currentStage === 'build_outpost'
        ) {
          this.cameraController.updateCutsceneFocus(0, -24.5, this.elapsedTimeSec, dt, 30.5, 44);
          this.sunLight.position.set(48, 46, 4);
          this.sunLight.target.position.set(0, 0, -24.5);
          this.rimLight.position.set(-42, 26, -58);
          this.skyDome.mesh.position.set(0, 0, -24.5);
        } else if (
          this.sceneMode === 'city_with_tank' &&
          this.screenMode === 'playing' &&
          currentStage === 'convoy_arrival'
        ) {
          const cp = this.missionController.getConvoyProgress();
          const focusX = THREE.MathUtils.lerp(-22, -1, cp);
          const focusZ = THREE.MathUtils.lerp(-6, -18, cp);
          this.cameraController.updateCutsceneFocus(focusX, focusZ, this.elapsedTimeSec, dt, 31.5, 42);
          this.sunLight.position.set(focusX + 48, 46, focusZ + 24);
          this.sunLight.target.position.set(focusX, 0, focusZ);
          this.rimLight.position.set(focusX - 42, 26, focusZ - 34);
          this.skyDome.mesh.position.set(focusX, 0, focusZ);
        } else if (
          this.sceneMode === 'city_with_tank' &&
          this.screenMode === 'playing' &&
          currentStage === 'victory'
        ) {
          this.cameraController.updateCutsceneFocus(0, -20.5, this.elapsedTimeSec, dt, 33.0, 40);
          this.sunLight.position.set(48, 46, 8);
          this.sunLight.target.position.set(0, 0, -20.5);
          this.rimLight.position.set(-42, 26, -54);
          this.skyDome.mesh.position.set(0, 0, -20.5);
        } else {
          this.cameraController.update(followTarget, dt);
          this.sunLight.position.set(followTarget.x + 48, 46, followTarget.z + 24);
          this.sunLight.target.position.copy(followTarget);
          this.rimLight.position.set(followTarget.x - 42, 26, followTarget.z - 34);
        }

        if (this.sceneMode === 'city_with_tank' || this.sceneMode === 'city_tank_effects') {
          this.playerTank.getAimGroundPoint(this.aimWorldScratch);
          this.aimRingMesh.position.set(this.aimWorldScratch.x, 0.25, this.aimWorldScratch.z);
          this.aimRingMesh.rotation.y += dt * 1.6;
          if (this.playerTank.ammo <= 0) {
            this.aimRingMat.color.setHex(0xff3b30);
          } else if (this.playerTank.isReloading) {
            this.aimRingMat.color.setHex(0xffb300);
          } else {
            this.aimRingMat.color.setHex(0x76ff03);
          }
        }
      }

      // Update continuous audio (BTR-80/Tank engine RPM, post-apocalyptic wind/drone/fire, Mi-8 helicopter rotor)
      const stageForAudio = this.missionController.getSnapshot().missionStage;
      const inPlay = this.screenMode === 'playing' && !this.isPaused && stageForAudio !== 'briefing_modal';
      let nearestFireDistSq = Infinity;
      const fireSpotsAudio = this.cityWorld.burningFireSpots;
      for (let f = 0; f < fireSpotsAudio.length; f++) {
        const fs = fireSpotsAudio[f];
        const dx = fs.x - this.playerTank.position.x;
        const dz = fs.z - this.playerTank.position.z;
        const dSq = dx * dx + dz * dz;
        if (dSq < nearestFireDistSq) nearestFireDistSq = dSq;
      }
      const fireProx = isMenuShowcase
        ? 0.8
        : THREE.MathUtils.clamp(1 - Math.sqrt(nearestFireDistSq) / 42, 0, 1);
      const zAudioSummary = this.zombieManager.getTelemetrySummary();
      const bossActiveNow = this.zombieManager.getBossTelemetry().active;
      const combatTension = bossActiveNow
        ? 1.0
        : THREE.MathUtils.clamp(zAudioSummary.activeCount / 14, 0, 1);

      this.audioManager.updateContinuous({
        engineActive:
          inPlay &&
          this.sceneMode !== 'cube' &&
          this.sceneMode !== 'city_only' &&
          stageForAudio !== 'victory',
        ambientActive: !this.isPaused && this.sceneMode !== 'cube',
        heliActive: inPlay && this.mi8Helicopter.isActive(),
        speedNorm: Math.min(1, Math.abs(this.playerTank.speed) / 14),
        vehicleType: this.playerTank.vehicleType,
        fireProximity: fireProx,
        combatTension,
        dt
      });

      this.frameTick++;
      const q = this.rendererManager.currentQuality;
      if (q.shadowsEnabled && q.preset === 'medium' && this.rendererManager.renderer) {
        this.rendererManager.renderer.shadowMap.needsUpdate = (this.frameTick & 1) === 0;
      }

      try {
        this.rendererManager.render(this.scene, this.cameraController.camera);
      } catch (renderErr) {
        this.recordError(`Render error: ${String(renderErr)}`);
      }

      const cpuWorkMs = Math.max(0, performance.now() - workStartMs);
      const sample: FrameSample = {
        tMs: nowMs,
        frameMs: rawFrameMs,
        cpuWorkMs,
        gpuTimeMs: this.rendererManager.lastGpuTimeMs
      };

      this.rollingSamples.push(sample);
      while (
        this.rollingSamples.length > MAX_WINDOW_SAMPLES ||
        (this.rollingSamples.length > 1 &&
          nowMs - this.rollingSamples[0].tMs > PERF_WINDOW_MS)
      ) {
        this.rollingSamples.shift();
      }

      this.advanceBenchmark(dt, sample);

      this.hudEmitAccum += dt;
      const emitInterval = this.screenMode === 'menu' ? 0.5 : 0.11;
      if (this.hudEmitAccum >= emitInterval) {
        this.hudEmitAccum = 0;
        this.emitTelemetry(false);
      }

      if (this.diagnosticsEnabled || this.benchmarkRunning) {
        this.diagEmitAccum += dt;
        if (this.diagEmitAccum >= 0.25) {
          this.diagEmitAccum = 0;
          this.emitDiagnostics(false);
        }
      }
    };

    this.rafId = requestAnimationFrame(tick);
  }

  private countVisibleObjectsAndLights(): { objects: number; lights: number } {
    let objects = 0;
    let lights = 0;
    this.scene.traverseVisible((obj) => {
      objects++;
      if ((obj as THREE.Light).isLight) {
        lights++;
      }
    });
    return { objects, lights };
  }

  private emitDiagnostics(force: boolean): void {
    if (!force && !this.diagnosticsEnabled && !this.benchmarkRunning) return;
    const renderer = this.rendererManager.renderer;
    const { objects, lights } = this.countVisibleObjectsAndLights();
    const camPos = this.cameraController.camera.position;

    const stats = this.computeSampleStats(this.rollingSamples);
    this.cachedAvgFps10s = stats.avgFps;
    this.cachedOnePercentLowFps = stats.onePercentLowFps;
    this.cachedFrameTimeMs = stats.avgFrameMs;
    this.cachedCpuWorkMs = stats.avgCpuWorkMs;

    this.onDiagnostics({
      webglStatus: this.rendererManager.webglStatus,
      rendererStatus: this.rendererManager.rendererStatus,
      gpuVendor: this.rendererManager.gpuVendor,
      gpuRenderer: this.rendererManager.gpuRenderer,
      webglVersion: this.rendererManager.webglVersion,
      webglBackend: this.rendererManager.webglBackend,
      shadingLanguage: this.rendererManager.shadingLanguage,
      renderHardwareMode: this.rendererManager.renderHardwareMode,
      hardwareConcurrency:
        typeof navigator !== 'undefined' ? navigator.hardwareConcurrency ?? 0 : 0,
      canvasWidth: renderer ? renderer.domElement.width : 0,
      canvasHeight: renderer ? renderer.domElement.height : 0,
      containerWidth: this.container.clientWidth,
      containerHeight: this.container.clientHeight,
      pixelRatio: this.rendererManager.getAppliedPixelRatio(),
      sceneObjects: objects,
      triangles: renderer ? renderer.info.render.triangles : 0,
      drawCalls: renderer ? renderer.info.render.calls : 0,
      cameraPos: [
        Number(camPos.x.toFixed(1)),
        Number(camPos.y.toFixed(1)),
        Number(camPos.z.toFixed(1))
      ],
      lightCount: lights,
      fps: this.currentFps,
      avgFps10s: this.cachedAvgFps10s,
      onePercentLowFps: this.cachedOnePercentLowFps,
      frameTimeMs: this.cachedFrameTimeMs,
      cpuWorkMs: this.cachedCpuWorkMs,
      gpuTimeMs: this.rendererManager.lastGpuTimeMs,
      gpuTimerSupported: this.rendererManager.gpuTimerSupported,
      sampleWindowSec: stats.windowSec,
      sampleCount10s: this.rollingSamples.length,
      quality: this.rendererManager.currentQuality.preset,
      sceneMode: this.sceneMode,
      testSceneActive: this.sceneMode === 'cube' || this.sceneMode === 'city_only',
      benchmarkRunning: this.benchmarkRunning,
      benchmarkMode: this.benchmarkRunning ? BENCHMARK_ORDER[this.benchmarkIndex] : null,
      benchmarkPhase: this.benchmarkPhase,
      benchmarkRemainingSec: Math.max(0, Number(this.benchmarkTimerSec.toFixed(1))),
      benchmarkResults: [...this.benchmarkResults],
      errors: [...this.runtimeErrors]
    });
  }

  private emitTelemetry(force: boolean): void {
    const aimInfo = this.inputManager.getAimScreenPosition();
    let aimX = aimInfo.x;
    let aimY = aimInfo.y;

    if (!aimInfo.active) {
      this.playerTank.getAimGroundPoint(this.aimWorldScratch);
      this.aimWorldScratch.project(this.cameraController.camera);
      const w = Math.max(1, this.container.clientWidth);
      const h = Math.max(1, this.container.clientHeight);
      aimX = THREE.MathUtils.clamp((this.aimWorldScratch.x * 0.5 + 0.5) * w, 24, w - 24);
      aimY = THREE.MathUtils.clamp((-this.aimWorldScratch.y * 0.5 + 0.5) * h, 24, h - 24);
    }

    const hullDeg = (((-THREE.MathUtils.radToDeg(this.playerTank.hullYaw)) % 360) + 360) % 360;
    const turretDeg = (((-THREE.MathUtils.radToDeg(this.playerTank.turretWorldYaw)) % 360) + 360) % 360;

    if (force || !this.isDisposed) {
      const zSummary = this.zombieManager.getTelemetrySummary();
      const boss = this.zombieManager.getBossTelemetry();
      const missionSnap = this.missionController.getSnapshot(zSummary.aliveCount);
      this.onTelemetry({
        hp: this.playerTank.hp,
        maxHp: this.playerTank.maxHp,
        speedKmh: Math.round(Math.abs(this.playerTank.speed) * 3.8),
        hullHeadingDeg: Math.round(hullDeg),
        turretHeadingDeg: Math.round(turretDeg),
        zoomPercent: Math.round(this.cameraController.getZoomNormalized() * 100),
        fps: this.currentFps,
        isPaused: this.isPaused,
        aimScreenX: aimX,
        aimScreenY: aimY,
        missionLabel:
          this.sceneMode === 'city_with_tank'
            ? missionSnap.missionLabel
            : `ДИАГНОСТИКА // ${SCENE_MODE_LABELS[this.sceneMode].toUpperCase()}`,
        gameMode: this.selectedMode,
        vehicleType: this.playerTank.vehicleType,
        missionStage: missionSnap.missionStage,
        missionObjective: missionSnap.missionObjective,
        commanderMessage: missionSnap.commanderMessage,
        infantryAlive: this.infantrySquad.getAliveCount(),
        infantryMax: this.infantrySquad.getMaxCount(),
        mi8Status: missionSnap.mi8Status,
        mi8CooldownSec: missionSnap.mi8CooldownSec,
        tigrStatus: missionSnap.tigrStatus,
        tigrCooldownSec: missionSnap.tigrCooldownSec,
        bossActive: boss.active,
        bossName: boss.name,
        bossHp: boss.hp,
        bossMaxHp: boss.maxHp,
        hordeRemaining: missionSnap.hordeRemaining,
        hordeTotal: missionSnap.hordeTotal,
        civiliansRescued: missionSnap.civiliansRescued,
        factoryVipRescued: missionSnap.factoryVipRescued,
        outpostProgress: missionSnap.outpostProgress,
        ammo: this.playerTank.ammo,
        maxAmmo: this.playerTank.maxAmmo,
        isReloading: this.playerTank.isReloading,
        reloadProgress: this.playerTank.getReloadProgress(),
        reloadRemainingSec: Math.max(0, Number(this.playerTank.reloadTimer.toFixed(1))),
        destroyedTargets: this.damageSystem.getDestroyedCount(),
        zombiesAlive: zSummary.aliveCount,
        zombiesActive: zSummary.activeCount,
        zombiesKilled: zSummary.killedCount,
        lastTankDamage: this.playerTank.lastDamageTaken,
        tankDamageFlash: this.playerTank.isDamageFlashing(),
        quality: this.rendererManager.currentQuality.preset,
        weatherMode: this.weatherMode,
        sceneMode: this.sceneMode,
        testSceneActive: this.sceneMode === 'cube' || this.sceneMode === 'city_only',
        screenMode: this.screenMode
      });
    }
  }

  private updateAtmosphereLights(
    elapsedSec: number,
    focusX: number,
    focusZ: number,
    fireSpots: ReadonlyArray<{ x: number; y: number; z: number; scale: number }>
  ): void {
    const flash = this.weatherSystem.getLightningFlash();
    this.sunLight.intensity = this.sunBaseIntensity + flash * 1.9;
    this.hemiLight.intensity = this.hemiBaseIntensity + flash * 0.95;
    this.rimLight.intensity = this.rimBaseIntensity + flash * 0.6;

    let closestSpot: { x: number; y: number; z: number; scale: number } | null = null;
    let closestDistSq = 46 * 46;
    for (let i = 0; i < fireSpots.length; i++) {
      const s = fireSpots[i];
      if (s.y > 6) continue; // Ignore elevated smokestack smoke emitters
      const dx = s.x - focusX;
      const dz = s.z - focusZ;
      const dSq = dx * dx + dz * dz;
      if (dSq < closestDistSq) {
        closestDistSq = dSq;
        closestSpot = s;
      }
    }

    if (closestSpot) {
      this.fireGlowLight.position.set(closestSpot.x, closestSpot.y + 1.8, closestSpot.z);
      const flicker =
        1.0 +
        Math.sin(elapsedSec * 11.4 + closestSpot.x) * 0.24 +
        Math.cos(elapsedSec * 17.8 + closestSpot.z) * 0.14;
      const distFactor = 1 - Math.sqrt(closestDistSq) / 46;
      this.fireGlowLight.intensity = 4.5 * distFactor * flicker;
    } else {
      this.fireGlowLight.intensity = 0;
    }
  }

  public dispose(): void {
    if (this.isDisposed) return;
    this.isDisposed = true;
    window.removeEventListener('error', this.handleWindowError);
    window.removeEventListener('unhandledrejection', this.handleUnhandledRejection);
    if (this.rafId !== null) {
      cancelAnimationFrame(this.rafId);
      this.rafId = null;
    }
    this.resizeObserver.disconnect();
    this.inputManager.dispose();
    this.zombieManager.dispose();
    this.civilianRescue.dispose();
    this.factoryRescue.dispose();
    this.infantrySquad.dispose();
    this.mi8Helicopter.dispose();
    this.tigrSupport.dispose();
    this.projectileSystem.dispose();
    this.effectsPool.dispose();
    this.damageSystem.dispose();
    this.weatherSystem.dispose();
    this.windFoliage.dispose();
    this.skyDome.dispose();
    this.cityWorld.dispose();
    this.playerTank.dispose();
    this.audioManager.dispose();
    this.aimRingGeo.dispose();
    this.aimRingMat.dispose();
    for (const g of this.testGeometries) g.dispose();
    for (const m of this.testMaterials) m.dispose();
    this.sunLight.shadow.map?.dispose();
    this.rendererManager.dispose();
  }
}
