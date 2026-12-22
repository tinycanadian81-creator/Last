import { ZombieAnimProfile, ZombieAnimState, ZombieRig } from './ZombieTypes';

export interface ZombieAnimParams {
  state: ZombieAnimState;
  profile: ZombieAnimProfile;
  phase: number;
  stateTime: number;
  speedRatio: number; // 0..1+
  deathDuration: number;
  hitDuration: number;
  attackDuration: number;
}

export function updateZombieAnimation(
  rig: ZombieRig,
  params: ZombieAnimParams
): void {
  // Future GLTF skeletal animation hook
  if (rig.externalMixer) {
    return;
  }

  const {
    state,
    profile,
    phase,
    stateTime,
    speedRatio,
    deathDuration,
    hitDuration,
    attackDuration
  } = params;

  // Reset pelvis defaults cleanly
  rig.pelvisPivot.rotation.set(0, 0, 0);

  if (state === 'death') {
    const t = Math.min(1, stateTime / Math.max(0.1, deathDuration));
    const ease = 1 - (1 - t) * (1 - t);
    // Collapse backward onto the asphalt
    rig.pelvisPivot.position.y = 0.72 * (1 - ease * 0.78);
    rig.pelvisPivot.rotation.x = -ease * 1.48;
    rig.torsoPivot.rotation.set(ease * 0.15, 0, ease * 0.12);
    rig.headPivot.rotation.set(ease * 0.25, 0.2 * ease, 0);
    rig.leftArmPivot.rotation.set(-ease * 0.65, 0, -ease * 0.45);
    rig.rightArmPivot.rotation.set(-ease * 0.45, 0, ease * 0.55);
    rig.leftLegPivot.rotation.set(ease * 0.18, 0, -ease * 0.12);
    rig.rightLegPivot.rotation.set(-ease * 0.12, 0, ease * 0.14);
    return;
  }

  if (state === 'hit') {
    const t = Math.min(1, stateTime / Math.max(0.05, hitDuration));
    const snap = Math.sin(t * Math.PI);
    rig.pelvisPivot.position.y = 0.72 - snap * 0.05;
    rig.torsoPivot.rotation.set(snap * 0.42, snap * 0.14, 0);
    rig.headPivot.rotation.set(snap * 0.48, -snap * 0.2, 0);
    rig.leftArmPivot.rotation.set(0.35 + snap * 0.55, 0, -0.32);
    rig.rightArmPivot.rotation.set(0.35 + snap * 0.65, 0, 0.32);
    rig.leftLegPivot.rotation.set(-snap * 0.22, 0, 0);
    rig.rightLegPivot.rotation.set(snap * 0.22, 0, 0);
    return;
  }

  if (state === 'attack') {
    const t = Math.min(1, (stateTime % Math.max(0.1, attackDuration)) / Math.max(0.1, attackDuration));
    if (profile === 'brute_smash') {
      // Heavy overhead two-handed slam
      const windup = t < 0.45 ? t / 0.45 : 1 - (t - 0.45) / 0.55;
      const slam = t >= 0.45 ? Math.sin(((t - 0.45) / 0.55) * Math.PI) : 0;
      rig.pelvisPivot.position.y = 0.72 + windup * 0.08 - slam * 0.14;
      rig.torsoPivot.rotation.set(0.28 * windup - 0.52 * slam, 0, 0);
      rig.headPivot.rotation.set(-0.25 * windup + 0.2 * slam, 0, 0);
      const armSwing = 2.35 * windup - 0.45 * slam;
      rig.leftArmPivot.rotation.set(armSwing, 0, -0.2);
      rig.rightArmPivot.rotation.set(armSwing, 0, 0.2);
      rig.leftLegPivot.rotation.set(0.24 * slam, 0, -0.1);
      rig.rightLegPivot.rotation.set(-0.24 * slam, 0, 0.1);
      return;
    }

    // Standard lunge/slash attack
    const strike = Math.sin(t * Math.PI);
    const alt = Math.cos(phase * 0.5) >= 0 ? 1 : -1;
    rig.pelvisPivot.position.y = 0.72 - strike * 0.06;
    rig.torsoPivot.rotation.set(-0.22 - strike * 0.28, strike * 0.26 * alt, 0);
    rig.headPivot.rotation.set(0.1, -strike * 0.16 * alt, 0);
    rig.leftArmPivot.rotation.set(1.15 + strike * 0.75 * alt, 0, -0.12);
    rig.rightArmPivot.rotation.set(1.15 - strike * 0.75 * alt, 0, 0.12);
    rig.leftLegPivot.rotation.set(0.2 * strike, 0, 0);
    rig.rightLegPivot.rotation.set(-0.25 * strike, 0, 0);
    return;
  }

  if (state === 'idle') {
    const breath = Math.sin(phase);
    const headTwitch = Math.sin(phase * 0.43);
    rig.pelvisPivot.position.y = 0.72 + breath * 0.02;
    if (profile === 'brute_smash') {
      rig.torsoPivot.rotation.set(-0.18 + breath * 0.04, 0, breath * 0.04);
      rig.leftArmPivot.rotation.set(0.35 + breath * 0.06, 0, -0.18);
      rig.rightArmPivot.rotation.set(0.32 - breath * 0.06, 0, 0.18);
    } else if (profile === 'civilian_shamble') {
      rig.torsoPivot.rotation.set(-0.14 + breath * 0.05, 0.06 * headTwitch, 0.08);
      rig.leftArmPivot.rotation.set(0.75 + breath * 0.08, 0, -0.08);
      rig.rightArmPivot.rotation.set(0.62 - breath * 0.08, 0, 0.08);
    } else {
      rig.torsoPivot.rotation.set(-0.08 + breath * 0.03, 0, 0);
      rig.leftArmPivot.rotation.set(0.42 + breath * 0.06, 0, -0.08);
      rig.rightArmPivot.rotation.set(0.42 - breath * 0.06, 0, 0.08);
    }
    rig.headPivot.rotation.set(0.08 * breath, 0.18 * headTwitch, 0.07 * headTwitch);
    rig.leftLegPivot.rotation.set(0.04, 0, -0.04);
    rig.rightLegPivot.rotation.set(-0.04, 0, 0.04);
    return;
  }

  // WALK or RUN procedural locomotion (limbs always articulated!)
  const isRun = state === 'run';
  const s = Math.sin(phase);
  const c = Math.cos(phase);
  const amp = Math.max(0.45, Math.min(1.25, speedRatio));

  if (profile === 'runner_sprint' || isRun) {
    // Fast aggressive sprint: deep forward lean + wide arm/leg pump
    rig.pelvisPivot.position.y = 0.72 + Math.abs(c) * 0.075;
    rig.torsoPivot.rotation.set(-0.34, s * 0.14, 0);
    rig.headPivot.rotation.set(0.24, -s * 0.08, 0);
    rig.leftLegPivot.rotation.set(s * 0.88 * amp, 0, 0);
    rig.rightLegPivot.rotation.set(-s * 0.88 * amp, 0, 0);
    rig.leftArmPivot.rotation.set(0.85 - s * 0.78 * amp, 0, -0.14);
    rig.rightArmPivot.rotation.set(0.85 + s * 0.78 * amp, 0, 0.14);
  } else if (profile === 'brute_smash') {
    // Heavy wide mutated lumbering stride
    rig.pelvisPivot.position.y = 0.72 + Math.abs(c) * 0.055;
    rig.torsoPivot.rotation.set(-0.2 + Math.abs(s) * 0.05, s * 0.16, c * 0.11);
    rig.headPivot.rotation.set(0.12, -s * 0.1, 0);
    rig.leftLegPivot.rotation.set(s * 0.56 * amp, 0, -0.09);
    rig.rightLegPivot.rotation.set(-s * 0.56 * amp, 0, 0.09);
    rig.leftArmPivot.rotation.set(0.55 - s * 0.42, 0, -0.22);
    rig.rightArmPivot.rotation.set(0.55 + s * 0.42, 0, 0.22);
  } else if (profile === 'armored_heavy') {
    // Stiff heavy ballistic march
    rig.pelvisPivot.position.y = 0.72 + Math.abs(c) * 0.035;
    rig.torsoPivot.rotation.set(-0.1, s * 0.07, c * 0.06);
    rig.headPivot.rotation.set(0.05, -s * 0.05, 0);
    rig.leftLegPivot.rotation.set(s * 0.48 * amp, 0, -0.05);
    rig.rightLegPivot.rotation.set(-s * 0.48 * amp, 0, 0.05);
    rig.leftArmPivot.rotation.set(0.65 - s * 0.28, 0, -0.12);
    rig.rightArmPivot.rotation.set(0.65 + s * 0.28, 0, 0.12);
  } else if (profile === 'civilian_shamble') {
    // Limping asymmetric shamble with outstretched grabbing arms
    const limp = s > 0 ? s * 0.65 : s * 0.38;
    rig.pelvisPivot.position.y = 0.72 + Math.abs(c) * 0.045;
    rig.torsoPivot.rotation.set(-0.19, s * 0.11, 0.1 + c * 0.07);
    rig.headPivot.rotation.set(0.12, s * 0.12, -0.1);
    rig.leftLegPivot.rotation.set(limp * amp, 0, 0);
    rig.rightLegPivot.rotation.set(-s * 0.58 * amp, 0, 0);
    rig.leftArmPivot.rotation.set(1.18 - s * 0.22, 0, -0.08);
    rig.rightArmPivot.rotation.set(1.06 + s * 0.26, 0, 0.08);
  } else {
    // Soldier / Police tactical infected march
    rig.pelvisPivot.position.y = 0.72 + Math.abs(c) * 0.05;
    rig.torsoPivot.rotation.set(-0.16, s * 0.09, 0);
    rig.headPivot.rotation.set(0.08, -s * 0.06, 0);
    rig.leftLegPivot.rotation.set(s * 0.68 * amp, 0, 0);
    rig.rightLegPivot.rotation.set(-s * 0.68 * amp, 0, 0);
    rig.leftArmPivot.rotation.set(0.92 - s * 0.36 * amp, 0, -0.09);
    rig.rightArmPivot.rotation.set(0.92 + s * 0.36 * amp, 0, 0.09);
  }
}
