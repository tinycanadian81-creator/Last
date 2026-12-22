import * as THREE from 'three';
import { QualityPreset } from '../core/types';

export type ZombieClassId =
  | 'CIVILIAN'
  | 'SOLDIER'
  | 'POLICE'
  | 'RUNNER'
  | 'ARMORED'
  | 'BRUTE';

export type ZombieVariantId =
  | 'civ_suit'
  | 'civ_skirt'
  | 'civ_hoodie_green'
  | 'civ_flannel'
  | 'civ_labcoat'
  | 'civ_worker'
  | 'civ_hoodie_navy'
  | 'civ_hazmat'
  | 'sol_emr'
  | 'sol_officer'
  | 'sol_ghillie'
  | 'sol_nbc'
  | 'pol_patrol'
  | 'pol_riot'
  | 'pol_dps'
  | 'pol_sobr'
  | 'run_feral'
  | 'run_one_arm'
  | 'run_ribcage'
  | 'arm_sobr_jug'
  | 'arm_riot_heavy'
  | 'brute_mutant';

export type ZombieSkinId = ZombieVariantId;

export type ZombieAIState =
  | 'IDLE'
  | 'DETECT'
  | 'CHASE'
  | 'ATTACK'
  | 'HIT'
  | 'DEATH';

export type ZombieAnimState =
  | 'idle'
  | 'walk'
  | 'run'
  | 'attack'
  | 'hit'
  | 'death';

export type ZombieAnimProfile =
  | 'civilian_shamble'
  | 'tactical_march'
  | 'runner_sprint'
  | 'armored_heavy'
  | 'brute_smash';

export interface ZombieClassStats {
  id: ZombieClassId;
  label: string;
  health: number;
  moveSpeed: number;
  runSpeedMultiplier: number;
  detectionRange: number;
  hearingMultiplier: number;
  attackRange: number;
  attackCooldown: number;
  attackWindupSec: number;
  damage: number;
  damageResistance: number; // 0..0.75
  knockbackResistance: number; // 0..0.85
  modelScale: number;
  hitRadius: number;
  bodyHeight: number;
  animationProfile: ZombieAnimProfile;
  spawnWeight: number;
}

export const ZOMBIE_CLASS_STATS: Record<ZombieClassId, ZombieClassStats> = {
  CIVILIAN: {
    id: 'CIVILIAN',
    label: 'Гражданский',
    health: 55,
    moveSpeed: 1.25,
    runSpeedMultiplier: 1.04,
    detectionRange: 28,
    hearingMultiplier: 1.0,
    attackRange: 3.15,
    attackCooldown: 1.25,
    attackWindupSec: 0.35,
    damage: 4,
    damageResistance: 0,
    knockbackResistance: 0.05,
    modelScale: 1.0,
    hitRadius: 0.58,
    bodyHeight: 1.85,
    animationProfile: 'civilian_shamble',
    spawnWeight: 34
  },
  SOLDIER: {
    id: 'SOLDIER',
    label: 'Военный',
    health: 105,
    moveSpeed: 1.45,
    runSpeedMultiplier: 1.06,
    detectionRange: 30,
    hearingMultiplier: 1.15,
    attackRange: 3.25,
    attackCooldown: 1.1,
    attackWindupSec: 0.3,
    damage: 7,
    damageResistance: 0.15,
    knockbackResistance: 0.22,
    modelScale: 1.04,
    hitRadius: 0.62,
    bodyHeight: 1.92,
    animationProfile: 'tactical_march',
    spawnWeight: 18
  },
  POLICE: {
    id: 'POLICE',
    label: 'Полицейский',
    health: 90,
    moveSpeed: 1.55,
    runSpeedMultiplier: 1.08,
    detectionRange: 30,
    hearingMultiplier: 1.15,
    attackRange: 3.2,
    attackCooldown: 1.0,
    attackWindupSec: 0.28,
    damage: 6,
    damageResistance: 0.1,
    knockbackResistance: 0.15,
    modelScale: 1.02,
    hitRadius: 0.6,
    bodyHeight: 1.9,
    animationProfile: 'tactical_march',
    spawnWeight: 16
  },
  RUNNER: {
    id: 'RUNNER',
    label: 'Заражённый',
    health: 45,
    moveSpeed: 1.78,
    runSpeedMultiplier: 1.1,
    detectionRange: 34,
    hearingMultiplier: 1.35,
    attackRange: 3.1,
    attackCooldown: 0.85,
    attackWindupSec: 0.22,
    damage: 5,
    damageResistance: 0,
    knockbackResistance: 0.0,
    modelScale: 0.96,
    hitRadius: 0.55,
    bodyHeight: 1.78,
    animationProfile: 'runner_sprint',
    spawnWeight: 16
  },
  ARMORED: {
    id: 'ARMORED',
    label: 'Бронированный',
    health: 190,
    moveSpeed: 1.1,
    runSpeedMultiplier: 1.0,
    detectionRange: 26,
    hearingMultiplier: 0.9,
    attackRange: 3.35,
    attackCooldown: 1.45,
    attackWindupSec: 0.42,
    damage: 10,
    damageResistance: 0.42,
    knockbackResistance: 0.55,
    modelScale: 1.12,
    hitRadius: 0.72,
    bodyHeight: 2.05,
    animationProfile: 'armored_heavy',
    spawnWeight: 10
  },
  BRUTE: {
    id: 'BRUTE',
    label: 'Громила',
    health: 340,
    moveSpeed: 1.0,
    runSpeedMultiplier: 1.0,
    detectionRange: 28,
    hearingMultiplier: 1.05,
    attackRange: 3.9,
    attackCooldown: 1.75,
    attackWindupSec: 0.55,
    damage: 16,
    damageResistance: 0.28,
    knockbackResistance: 0.72,
    modelScale: 1.46,
    hitRadius: 0.95,
    bodyHeight: 2.65,
    animationProfile: 'brute_smash',
    spawnWeight: 6
  }
};

export const ALL_ZOMBIE_CLASSES: readonly ZombieClassId[] = [
  'CIVILIAN',
  'SOLDIER',
  'POLICE',
  'RUNNER',
  'ARMORED',
  'BRUTE'
];

export interface ZombieRig {
  /** Assigned visual skin ID (decoupled from gameplay stats) */
  skinId: ZombieVariantId;
  /** Root node positioned at world (x, y, z) and rotated by yaw */
  root: THREE.Group;
  /** Pelvis/body pivot allowing breathing bob & death drop */
  pelvisPivot: THREE.Group;
  torsoPivot: THREE.Group;
  headPivot: THREE.Group;
  leftArmPivot: THREE.Group;
  rightArmPivot: THREE.Group;
  leftLegPivot: THREE.Group;
  rightLegPivot: THREE.Group;
  /** Primary torso mesh for fast shared hit-flash material swap */
  torsoMesh: THREE.Mesh;
  baseTorsoMaterial: THREE.Material;
  /** Secondary equipment/details hidden on LOW preset or far LOD */
  detailObjects: THREE.Object3D[];
  /** Optional future GLTF AnimationMixer hook */
  externalMixer?: THREE.AnimationMixer;
  setDetailVisible: (visible: boolean) => void;
  setCastShadow: (enabled: boolean) => void;
  setHitFlash: (flashing: boolean, flashMaterial: THREE.Material) => void;
  setBossVisual?: (isBoss: boolean) => void;
  setProxyMode?: (useProxy: boolean) => void;
  resetPose: () => void;
}

export interface ZombieQualityConfig {
  maxActiveZombies: number;
  initialWaveCount: number;
  detailDistanceSq: number;
  allowDetailMeshes: boolean;
  allowShadows: boolean;
}

export const ZOMBIE_QUALITY_PRESETS: Record<QualityPreset, ZombieQualityConfig> = {
  low: {
    maxActiveZombies: 170,
    initialWaveCount: 22,
    detailDistanceSq: 0,
    allowDetailMeshes: false,
    allowShadows: false
  },
  medium: {
    maxActiveZombies: 220,
    initialWaveCount: 28,
    detailDistanceSq: 32 * 32,
    allowDetailMeshes: true,
    allowShadows: false
  },
  high: {
    maxActiveZombies: 260,
    initialWaveCount: 34,
    detailDistanceSq: 48 * 48,
    allowDetailMeshes: true,
    allowShadows: true
  }
};

export interface ZombieTelemetrySummary {
  aliveCount: number;
  activeCount: number;
  killedCount: number;
}
