import * as THREE from 'three';
import { DamageableEntity } from '../combat/DamageSystem';
import {
  ZOMBIE_CLASS_STATS,
  ZombieAIState,
  ZombieAnimState,
  ZombieClassId,
  ZombieClassStats,
  ZombieRig,
  ZombieVariantId
} from './ZombieTypes';

export class ZombieEntity {
  public readonly id: string;
  public readonly index: number;
  public readonly classId: ZombieClassId;
  public readonly skinId: ZombieVariantId;
  public readonly stats: ZombieClassStats;
  public readonly rig: ZombieRig;

  public activeInWorld = false;
  public alive = false;
  public crushed = false;
  public isBoss = false;
  public bossName = '';
  public hp = 0;
  public maxHp = 0;
  public activeHitRadius = 0.6;
  public activeScale = 1.0;

  public readonly position = new THREE.Vector3();
  public yaw = 0;
  public speed = 0;
  public knockbackVx = 0;
  public knockbackVz = 0;

  public aiState: ZombieAIState = 'IDLE';
  public aiStateTimer = 0;
  public alertAggroTimer = 0;
  public attackCooldownTimer = 0;
  public attackHitSent = false;
  public hitFlashTimer = 0;
  public deathTimer = 0;

  public animState: ZombieAnimState = 'idle';
  public animPhase = 0;
  public animStateTime = 0;
  public animAccumDt = 0;
  public animFrameOffset = 0;

  public surroundAngle = 0;
  public wanderOriginX = 0;
  public wanderOriginZ = 0;
  public wanderTargetX = 0;
  public wanderTargetZ = 0;
  public wanderTimer = 0;

  public lodDetailed = true;
  public lodProxy = false;
  public aggroBehavior: 'aggressive' | 'slow' = 'aggressive';
  public readonly damageTarget: DamageableEntity;

  public onDamagedHook?: (zombie: ZombieEntity, amount: number, hitPoint: THREE.Vector3) => void;
  public onKilledHook?: (zombie: ZombieEntity, hitPoint: THREE.Vector3) => void;

  constructor(index: number, classId: ZombieClassId, rig: ZombieRig) {
    this.index = index;
    this.id = `zombie_${classId.toLowerCase()}_${index}`;
    this.classId = classId;
    this.skinId = rig.skinId;
    this.stats = ZOMBIE_CLASS_STATS[classId];
    this.rig = rig;
    this.maxHp = this.stats.health;
    this.animFrameOffset = index % 3;

    this.rig.root.visible = false;

    this.damageTarget = {
      id: this.id,
      kind: 'zombie',
      position: this.position,
      radius: this.stats.hitRadius,
      height: this.stats.bodyHeight,
      hp: this.stats.health,
      maxHp: this.stats.health,
      armorMitigation: this.stats.damageResistance,
      alive: false,
      onDamaged: (amount, hitPoint) => {
        this.hp = this.damageTarget.hp;
        this.onDamagedHook?.(this, amount, hitPoint);
      },
      onDestroyed: (hitPoint) => {
        this.hp = 0;
        this.alive = false;
        this.onKilledHook?.(this, hitPoint);
      }
    };
  }

  public spawnAt(x: number, z: number, yaw: number, surroundAngle: number): void {
    this.activeInWorld = true;
    this.alive = true;
    this.crushed = false;
    this.isBoss = false;
    this.bossName = '';
    this.hp = this.stats.health;
    this.maxHp = this.stats.health;
    this.activeHitRadius = this.stats.hitRadius;
    this.activeScale = this.stats.modelScale;

    this.position.set(x, 0, z);
    this.yaw = yaw;
    this.speed = 0;
    this.knockbackVx = 0;
    this.knockbackVz = 0;

    this.aiState = 'IDLE';
    this.aiStateTimer = 0;
    this.alertAggroTimer = 0;
    this.attackCooldownTimer = 0;
    this.attackHitSent = false;
    this.hitFlashTimer = 0;
    this.deathTimer = 0;

    this.animState = 'idle';
    this.animPhase = (this.index * 1.37) % (Math.PI * 2);
    this.animStateTime = 0;
    this.animAccumDt = 0;

    this.surroundAngle = surroundAngle;
    this.wanderOriginX = x;
    this.wanderOriginZ = z;
    this.wanderTargetX = x;
    this.wanderTargetZ = z;
    this.wanderTimer = 0.5 + (this.index % 5) * 0.45;

    this.damageTarget.radius = this.stats.hitRadius;
    this.damageTarget.height = this.stats.bodyHeight;
    this.damageTarget.armorMitigation = this.stats.damageResistance;
    this.damageTarget.hp = this.stats.health;
    this.damageTarget.maxHp = this.stats.health;
    this.damageTarget.alive = true;

    this.aggroBehavior = 'aggressive';
    this.lodProxy = false;
    this.rig.root.position.copy(this.position);
    this.rig.root.rotation.set(0, this.yaw, 0);
    this.rig.root.scale.setScalar(this.activeScale);
    this.rig.resetPose();
    this.rig.setProxyMode?.(false);
    this.rig.setBossVisual?.(false);
    this.rig.root.visible = true;
  }

  public spawnAsBoss(x: number, z: number, yaw: number, surroundAngle: number): void {
    this.spawnAt(x, z, yaw, surroundAngle);
    this.isBoss = true;
    this.bossName = 'АЛЬФА-МУТАНТ';
    this.maxHp = 1650;
    this.hp = 1650;
    this.activeScale = 2.35;
    this.activeHitRadius = 1.42;

    this.aiState = 'CHASE';
    this.alertAggroTimer = 9999;

    this.damageTarget.radius = this.activeHitRadius;
    this.damageTarget.height = 4.1;
    this.damageTarget.armorMitigation = 0.24;
    this.damageTarget.maxHp = this.maxHp;
    this.damageTarget.hp = this.hp;

    this.rig.root.scale.setScalar(this.activeScale);
    this.rig.setDetailVisible(true);
    this.rig.setBossVisual?.(true);
  }

  public markCrushed(): void {
    this.crushed = true;
    this.alive = false;
    this.hp = 0;
    this.damageTarget.hp = 0;
    this.damageTarget.alive = false;
    this.hitFlashTimer = 0.14;
    this.aiState = 'DEATH';
    this.deathTimer = 0;
    this.animState = 'death';
    this.animStateTime = 0;
    this.speed = 0;
    // Squash zombie rig flat onto the asphalt under tank treads
    this.rig.root.scale.set(
      this.activeScale * 1.28,
      this.activeScale * 0.28,
      this.activeScale * 1.28
    );
  }

  public deactivate(): void {
    this.activeInWorld = false;
    this.alive = false;
    this.crushed = false;
    this.isBoss = false;
    this.bossName = '';
    this.hitFlashTimer = 0;
    this.knockbackVx = 0;
    this.knockbackVz = 0;
    this.damageTarget.radius = this.stats.hitRadius;
    this.damageTarget.height = this.stats.bodyHeight;
    this.damageTarget.armorMitigation = this.stats.damageResistance;
    this.damageTarget.alive = false;
    this.aggroBehavior = 'aggressive';
    this.lodProxy = false;
    this.rig.resetPose();
    this.rig.setProxyMode?.(false);
    this.rig.root.visible = false;
  }
}
