import * as THREE from 'three';

export type DamageTargetKind = 'obstacle' | 'barrel' | 'vehicle_wreck' | 'zombie';

export interface DamageableEntity {
  id: string;
  kind: DamageTargetKind;
  position: THREE.Vector3;
  radius: number;
  height: number;
  hp: number;
  maxHp: number;
  armorMitigation?: number;
  alive: boolean;
  onDamaged?: (amount: number, hitPoint: THREE.Vector3) => void;
  onDestroyed?: (hitPoint: THREE.Vector3) => void;
}

export interface SegmentHitResult {
  target: DamageableEntity;
  hitPoint: THREE.Vector3;
  t: number;
}

export class DamageSystem {
  private readonly targets: DamageableEntity[] = [];
  private destroyedCount = 0;

  // Scratch vectors to avoid per-frame allocations
  private readonly closestScratch = new THREE.Vector3();
  private readonly segDir = new THREE.Vector3();

  public registerTarget(target: DamageableEntity): void {
    this.targets.push(target);
  }

  public unregisterTarget(id: string): void {
    const idx = this.targets.findIndex((t) => t.id === id);
    if (idx !== -1) {
      this.targets.splice(idx, 1);
    }
  }

  public getDestroyedCount(): number {
    return this.destroyedCount;
  }

  public findSegmentHit(
    start: THREE.Vector3,
    end: THREE.Vector3,
    shellRadius: number,
    outHitPoint: THREE.Vector3
  ): SegmentHitResult | null {
    this.segDir.subVectors(end, start);
    const segLenSq = this.segDir.lengthSq();
    if (segLenSq < 0.000001) return null;

    let bestTarget: DamageableEntity | null = null;
    let bestT = 2.0;

    for (let i = 0; i < this.targets.length; i++) {
      const target = this.targets[i];
      if (!target.alive) continue;

      // Project target XZ center onto segment [0..1]
      const dx = target.position.x - start.x;
      const dz = target.position.z - start.z;
      const dot = dx * this.segDir.x + dz * this.segDir.z;
      const lenXZSq = this.segDir.x * this.segDir.x + this.segDir.z * this.segDir.z;
      const t = lenXZSq > 0.00001 ? Math.max(0, Math.min(1, dot / lenXZSq)) : 0;

      this.closestScratch.copy(start).addScaledVector(this.segDir, t);

      // Height check
      if (this.closestScratch.y > target.position.y + target.height + shellRadius) continue;
      if (this.closestScratch.y < target.position.y - shellRadius) continue;

      const distX = this.closestScratch.x - target.position.x;
      const distZ = this.closestScratch.z - target.position.z;
      const hitRad = target.radius + shellRadius;
      if (distX * distX + distZ * distZ <= hitRad * hitRad && t < bestT) {
        bestT = t;
        bestTarget = target;
        outHitPoint.copy(this.closestScratch);
      }
    }

    if (!bestTarget) return null;
    return {
      target: bestTarget,
      hitPoint: outHitPoint,
      t: bestT
    };
  }

  public applyPointDamage(target: DamageableEntity, amount: number, hitPoint: THREE.Vector3): void {
    if (!target.alive || amount <= 0) return;
    const mitigation = Math.max(0, Math.min(0.85, target.armorMitigation ?? 0));
    const effectiveDamage = amount * (1 - mitigation);
    target.hp = Math.max(0, target.hp - effectiveDamage);
    target.onDamaged?.(effectiveDamage, hitPoint);
    if (target.hp <= 0) {
      target.alive = false;
      this.destroyedCount++;
      target.onDestroyed?.(hitPoint);
    }
  }

  public applyRadialDamage(
    center: THREE.Vector3,
    radius: number,
    maxDamage: number
  ): number {
    let hitCount = 0;
    const rSq = radius * radius;
    // Snapshot loop safely in case onDestroyed triggers a chain explosion
    for (let i = 0; i < this.targets.length; i++) {
      const target = this.targets[i];
      if (!target.alive) continue;
      const dx = target.position.x - center.x;
      const dz = target.position.z - center.z;
      const distSq = dx * dx + dz * dz;
      const effectiveR = radius + target.radius;
      if (distSq <= effectiveR * effectiveR) {
        const dist = Math.sqrt(distSq);
        const falloff = Math.max(0.25, 1 - dist / Math.max(0.1, effectiveR));
        const dmg = maxDamage * falloff;
        if (distSq <= rSq + target.radius * target.radius) {
          hitCount++;
          this.applyPointDamage(target, dmg, center);
        }
      }
    }
    return hitCount;
  }

  public dispose(): void {
    this.targets.length = 0;
  }
}
