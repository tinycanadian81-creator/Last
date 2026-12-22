export interface BoxCollider {
  minX: number;
  maxX: number;
  minZ: number;
  maxZ: number;
  active?: boolean;
}

export interface DynamicVehicleCollider {
  id: string;
  x: number;
  z: number;
  yaw: number;
  halfW: number;
  halfL: number;
  radius: number;
  vx: number;
  vz: number;
  speed: number;
  mass: number;
  isMoving: boolean;
}

export type QualityPreset = 'low' | 'medium' | 'high';

export type WeatherMode = 'rain' | 'ash_storm' | 'clear';

export interface AudioSettings {
  muted: boolean;
  engineVolume: number;
  sfxVolume: number;
  ambientVolume: number;
}

export type AppScreenMode = 'menu' | 'playing';

export type GameModeId = 'mission_1' | 'free_patrol';

export type VehicleType = 'btr80' | 'abrams';

export type MissionStageId =
  | 'free_patrol'
  | 'briefing_modal'
  | 'briefing_depart'
  | 'highway_recon'
  | 'village_clear'
  | 'village_rescue'
  | 'city_escalation'
  | 'city_horde'
  | 'final_horde_boss'
  | 'factory_rescue'
  | 'build_outpost'
  | 'convoy_arrival'
  | 'victory';

export type DiagnosticSceneMode =
  | 'city_with_tank'
  | 'cube'
  | 'city_only'
  | 'city_tank_effects';

export type RenderHardwareMode =
  | 'HARDWARE_GPU'
  | 'SOFTWARE_SWIFTSHADER'
  | 'UNKNOWN';

export interface QualitySettings {
  preset: QualityPreset;
  maxPixelRatio: number;
  shadowsEnabled: boolean;
  shadowMapSize: number;
  softShadows: boolean;
  effectsScale: number;
  toneMappingEnabled: boolean;
}

export interface BenchmarkResult {
  mode: DiagnosticSceneMode;
  label: string;
  sampleCount: number;
  durationSec: number;
  avgFps: number;
  onePercentLowFps: number;
  avgFrameTimeMs: number;
  avgCpuWorkMs: number;
  avgGpuTimeMs: number | null;
  drawCalls: number;
  triangles: number;
}

export interface DiagnosticInfo {
  webglStatus: 'OK' | 'ERROR';
  rendererStatus: 'OK' | 'ERROR' | 'CONTEXT_LOST';
  gpuVendor: string;
  gpuRenderer: string;
  webglVersion: string;
  webglBackend: string;
  shadingLanguage: string;
  renderHardwareMode: RenderHardwareMode;
  hardwareConcurrency: number;
  canvasWidth: number;
  canvasHeight: number;
  containerWidth: number;
  containerHeight: number;
  pixelRatio: number;
  sceneObjects: number;
  triangles: number;
  drawCalls: number;
  cameraPos: [number, number, number];
  lightCount: number;
  fps: number;
  avgFps10s: number;
  onePercentLowFps: number;
  frameTimeMs: number;
  cpuWorkMs: number;
  gpuTimeMs: number | null;
  gpuTimerSupported: boolean;
  sampleWindowSec: number;
  sampleCount10s: number;
  quality: QualityPreset;
  sceneMode: DiagnosticSceneMode;
  testSceneActive: boolean;
  benchmarkRunning: boolean;
  benchmarkMode: DiagnosticSceneMode | null;
  benchmarkPhase: 'idle' | 'warmup' | 'sampling';
  benchmarkRemainingSec: number;
  benchmarkResults: BenchmarkResult[];
  errors: string[];
}

export interface TankTelemetry {
  hp: number;
  maxHp: number;
  speedKmh: number;
  hullHeadingDeg: number;
  turretHeadingDeg: number;
  zoomPercent: number;
  fps: number;
  isPaused: boolean;
  aimScreenX: number;
  aimScreenY: number;
  missionLabel: string;
  gameMode: GameModeId;
  vehicleType: VehicleType;
  missionStage: MissionStageId;
  missionObjective: string;
  commanderMessage: string | null;
  infantryAlive: number;
  infantryMax: number;
  mi8Status: 'standby' | 'cooldown' | 'ready' | 'inbound';
  mi8CooldownSec: number;
  tigrStatus: 'standby' | 'cooldown' | 'ready' | 'active';
  tigrCooldownSec: number;
  bossActive: boolean;
  bossName: string;
  bossHp: number;
  bossMaxHp: number;
  hordeRemaining?: number;
  hordeTotal?: number;
  civiliansRescued?: number;
  factoryVipRescued?: number;
  outpostProgress: number; // 0..100
  ammo: number;
  maxAmmo: number;
  isReloading: boolean;
  reloadProgress: number; // 0..1 (1 = ready)
  reloadRemainingSec: number;
  destroyedTargets: number;
  zombiesAlive: number;
  zombiesActive: number;
  zombiesKilled: number;
  lastTankDamage: number;
  tankDamageFlash: boolean;
  quality: QualityPreset;
  weatherMode: WeatherMode;
  sceneMode: DiagnosticSceneMode;
  testSceneActive: boolean;
  screenMode: AppScreenMode;
}

export interface ControlInputState {
  // Desktop keyboard drive (-1..1)
  throttle: number;
  steer: number;
  // Mobile left virtual joystick (-1..1)
  joyX: number;
  joyY: number;
  hasJoystick: boolean;
  // Normalized mouse pointer (-1..1) for raycast aiming
  pointerNdcX: number;
  pointerNdcY: number;
  hasMouseAim: boolean;
  // Mobile right-pad turret rotation & elevation distance deltas
  turretDeltaYaw: number;
  turretDeltaRange: number;
  turretButtonDir: number; // -1 = right, 0 = none, +1 = left
  fireRequested: boolean;
  mgFireHeld: boolean;
  cameraOrbitDelta: number;
  zoomDelta: number;
}
