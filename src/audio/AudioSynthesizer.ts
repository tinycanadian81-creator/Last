import { VehicleType } from '../core/types';

export interface SynthNoiseBuffers {
  pink: AudioBuffer;
  brown: AudioBuffer;
  crackle: AudioBuffer;
}

export function createSynthNoiseBuffers(ctx: AudioContext): SynthNoiseBuffers {
  const sr = ctx.sampleRate;
  const len = Math.floor(sr * 3.0);

  // 1. Pink noise (wind, distant ambience, gunfire tail)
  const pink = ctx.createBuffer(1, len, sr);
  const pData = pink.getChannelData(0);
  let b0 = 0, b1 = 0, b2 = 0, b3 = 0, b4 = 0, b5 = 0, b6 = 0;
  for (let i = 0; i < len; i++) {
    const white = Math.random() * 2 - 1;
    b0 = 0.99886 * b0 + white * 0.0555179;
    b1 = 0.99332 * b1 + white * 0.0750759;
    b2 = 0.96900 * b2 + white * 0.1538520;
    b3 = 0.86650 * b3 + white * 0.3104856;
    b4 = 0.55000 * b4 + white * 0.5329522;
    b5 = -0.7616 * b5 - white * 0.0168980;
    pData[i] = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362) * 0.09;
    b6 = white * 0.115926;
  }

  // 2. Brown noise (heavy diesel exhaust, explosions, rotor thump)
  const brown = ctx.createBuffer(1, len, sr);
  const brData = brown.getChannelData(0);
  let lastOut = 0;
  for (let i = 0; i < len; i++) {
    const white = Math.random() * 2 - 1;
    lastOut = (lastOut + 0.03 * white) / 1.03;
    brData[i] = lastOut * 2.6;
  }

  // 3. Fire crackle (sparse soft pops for burning city / burning wrecks)
  const crackle = ctx.createBuffer(1, len, sr);
  const cData = crackle.getChannelData(0);
  for (let i = 0; i < len; i++) {
    const r = Math.random();
    if (r > 0.9983) {
      cData[i] = (Math.random() * 2 - 1) * 0.85;
    } else if (i > 0) {
      cData[i] = cData[i - 1] * 0.82 + (Math.random() * 2 - 1) * 0.015;
    }
  }

  return { pink, brown, crackle };
}

function makeSoftDriveCurve(): Float32Array<ArrayBuffer> {
  const samples = 256;
  const buf = new ArrayBuffer(samples * Float32Array.BYTES_PER_ELEMENT);
  const curve = new Float32Array(buf);
  for (let i = 0; i < samples; i++) {
    const x = (i * 2) / samples - 1;
    curve[i] = Math.tanh(x * 1.8);
  }
  return curve;
}

/**
 * Continuous BTR-80 KAMAZ-740 V8 diesel / Abrams turbine engine loop.
 */
export class EngineAudioRig {
  private readonly masterGain: GainNode;
  private readonly oscPrimary: OscillatorNode;
  private readonly oscHarmonic: OscillatorNode;
  private readonly turboOsc: OscillatorNode;
  private readonly turboGain: GainNode;
  private readonly dieselFilter: BiquadFilterNode;
  private readonly shaper: WaveShaperNode;
  private readonly exhaustSource: AudioBufferSourceNode;
  private readonly exhaustFilter: BiquadFilterNode;
  private readonly exhaustGain: GainNode;
  private started = false;
  private rpmNorm = 0;

  constructor(
    private readonly ctx: AudioContext,
    noise: SynthNoiseBuffers,
    destination: AudioNode
  ) {
    this.masterGain = ctx.createGain();
    this.masterGain.gain.value = 0;
    this.masterGain.connect(destination);

    this.shaper = ctx.createWaveShaper();
    this.shaper.curve = makeSoftDriveCurve();

    this.dieselFilter = ctx.createBiquadFilter();
    this.dieselFilter.type = 'lowpass';
    this.dieselFilter.frequency.value = 125;
    this.dieselFilter.Q.value = 2.2;

    const oscMixGain = ctx.createGain();
    oscMixGain.gain.value = 0.28;

    this.oscPrimary = ctx.createOscillator();
    this.oscPrimary.type = 'sawtooth';
    this.oscPrimary.frequency.value = 25;

    this.oscHarmonic = ctx.createOscillator();
    this.oscHarmonic.type = 'triangle';
    this.oscHarmonic.frequency.value = 50;

    this.oscPrimary.connect(this.shaper);
    this.oscHarmonic.connect(this.shaper);
    this.shaper.connect(this.dieselFilter);
    this.dieselFilter.connect(oscMixGain);
    oscMixGain.connect(this.masterGain);

    // Exhaust rumble noise
    this.exhaustSource = ctx.createBufferSource();
    this.exhaustSource.buffer = noise.brown;
    this.exhaustSource.loop = true;

    this.exhaustFilter = ctx.createBiquadFilter();
    this.exhaustFilter.type = 'bandpass';
    this.exhaustFilter.frequency.value = 95;
    this.exhaustFilter.Q.value = 1.2;

    this.exhaustGain = ctx.createGain();
    this.exhaustGain.gain.value = 0.22;

    this.exhaustSource.connect(this.exhaustFilter);
    this.exhaustFilter.connect(this.exhaustGain);
    this.exhaustGain.connect(this.masterGain);

    // Subtle turbo / transmission whine
    this.turboOsc = ctx.createOscillator();
    this.turboOsc.type = 'sine';
    this.turboOsc.frequency.value = 280;

    this.turboGain = ctx.createGain();
    this.turboGain.gain.value = 0;

    this.turboOsc.connect(this.turboGain);
    this.turboGain.connect(this.masterGain);
  }

  public ensureStarted(): void {
    if (this.started) return;
    this.started = true;
    const t = this.ctx.currentTime;
    this.oscPrimary.start(t);
    this.oscHarmonic.start(t);
    this.turboOsc.start(t);
    this.exhaustSource.start(t);
  }

  public update(
    active: boolean,
    speedNorm: number,
    vehicleType: VehicleType,
    volume: number,
    dt: number
  ): void {
    const now = this.ctx.currentTime;
    if (!active || volume <= 0.001) {
      this.masterGain.gain.setTargetAtTime(0, now, 0.08);
      return;
    }

    this.ensureStarted();
    const targetRpm = Math.max(0, Math.min(1, speedNorm));
    this.rpmNorm += (targetRpm - this.rpmNorm) * Math.min(1, dt * 6.5);

    const isBtr = vehicleType === 'btr80';
    // BTR-80 V8 diesel chug (25..56 Hz) vs Abrams heavy gas turbine / diesel (32..68 Hz)
    const baseHz = isBtr ? 24 + this.rpmNorm * 31 : 31 + this.rpmNorm * 37;
    const harmonicHz = baseHz * (isBtr ? 2.0 : 2.5);
    const cutoffHz = isBtr ? 118 + this.rpmNorm * 240 : 140 + this.rpmNorm * 300;
    const exhaustHz = isBtr ? 88 + this.rpmNorm * 165 : 115 + this.rpmNorm * 220;
    const turboHz = isBtr ? 270 + this.rpmNorm * 390 : 480 + this.rpmNorm * 620;
    const turboLevel = isBtr
      ? Math.max(0, (this.rpmNorm - 0.12) * 0.035)
      : 0.02 + this.rpmNorm * 0.055;

    this.oscPrimary.frequency.setTargetAtTime(baseHz, now, 0.06);
    this.oscHarmonic.frequency.setTargetAtTime(harmonicHz, now, 0.06);
    this.dieselFilter.frequency.setTargetAtTime(cutoffHz, now, 0.07);
    this.exhaustFilter.frequency.setTargetAtTime(exhaustHz, now, 0.07);
    this.exhaustGain.gain.setTargetAtTime(0.2 + this.rpmNorm * 0.25, now, 0.07);
    this.turboOsc.frequency.setTargetAtTime(turboHz, now, 0.07);
    this.turboGain.gain.setTargetAtTime(turboLevel, now, 0.08);

    const targetGain = volume * (0.28 + this.rpmNorm * 0.22);
    this.masterGain.gain.setTargetAtTime(targetGain, now, 0.08);
  }

  public dispose(): void {
    if (this.started) {
      try {
        this.oscPrimary.stop();
        this.oscHarmonic.stop();
        this.turboOsc.stop();
        this.exhaustSource.stop();
      } catch {
        // Ignore already stopped
      }
    }
    this.masterGain.disconnect();
  }
}

/**
 * Post-apocalyptic wind, eerie ruined-city atmospheric pad, and fire crackle loop.
 */
export class AmbientAudioRig {
  private readonly masterGain: GainNode;
  private readonly windSource: AudioBufferSourceNode;
  private readonly windFilter: BiquadFilterNode;
  private readonly windLfo: OscillatorNode;
  private readonly crackleSource: AudioBufferSourceNode;
  private readonly crackleGain: GainNode;
  private readonly droneOsc1: OscillatorNode;
  private readonly droneOsc2: OscillatorNode;
  private readonly droneGain: GainNode;
  private started = false;

  constructor(
    private readonly ctx: AudioContext,
    noise: SynthNoiseBuffers,
    destination: AudioNode
  ) {
    this.masterGain = ctx.createGain();
    this.masterGain.gain.value = 0;
    this.masterGain.connect(destination);

    // Desolate wind howl
    this.windSource = ctx.createBufferSource();
    this.windSource.buffer = noise.pink;
    this.windSource.loop = true;

    this.windFilter = ctx.createBiquadFilter();
    this.windFilter.type = 'bandpass';
    this.windFilter.frequency.value = 340;
    this.windFilter.Q.value = 1.8;

    this.windLfo = ctx.createOscillator();
    this.windLfo.type = 'sine';
    this.windLfo.frequency.value = 0.085;
    const windLfoDepth = ctx.createGain();
    windLfoDepth.gain.value = 140;
    this.windLfo.connect(windLfoDepth);
    windLfoDepth.connect(this.windFilter.frequency);

    const windGain = ctx.createGain();
    windGain.gain.value = 0.34;

    this.windSource.connect(this.windFilter);
    this.windFilter.connect(windGain);
    windGain.connect(this.masterGain);

    // Fire crackle loop for burning wrecks / city
    this.crackleSource = ctx.createBufferSource();
    this.crackleSource.buffer = noise.crackle;
    this.crackleSource.loop = true;

    const crackleFilter = ctx.createBiquadFilter();
    crackleFilter.type = 'bandpass';
    crackleFilter.frequency.value = 2600;
    crackleFilter.Q.value = 0.9;

    this.crackleGain = ctx.createGain();
    this.crackleGain.gain.value = 0.14;

    this.crackleSource.connect(crackleFilter);
    crackleFilter.connect(this.crackleGain);
    this.crackleGain.connect(this.masterGain);

    // Dark atmospheric ruined-city drone (A1 + E2 soft warm pad)
    const droneFilter = ctx.createBiquadFilter();
    droneFilter.type = 'lowpass';
    droneFilter.frequency.value = 145;

    this.droneGain = ctx.createGain();
    this.droneGain.gain.value = 0.16;

    this.droneOsc1 = ctx.createOscillator();
    this.droneOsc1.type = 'triangle';
    this.droneOsc1.frequency.value = 55;

    this.droneOsc2 = ctx.createOscillator();
    this.droneOsc2.type = 'sine';
    this.droneOsc2.frequency.value = 82.4;

    this.droneOsc1.connect(droneFilter);
    this.droneOsc2.connect(droneFilter);
    droneFilter.connect(this.droneGain);
    this.droneGain.connect(this.masterGain);
  }

  public ensureStarted(): void {
    if (this.started) return;
    this.started = true;
    const t = this.ctx.currentTime;
    this.windSource.start(t);
    this.windLfo.start(t);
    this.crackleSource.start(t);
    this.droneOsc1.start(t);
    this.droneOsc2.start(t);
  }

  public update(active: boolean, fireProximity: number, combatTension: number, volume: number): void {
    const now = this.ctx.currentTime;
    if (!active || volume <= 0.001) {
      this.masterGain.gain.setTargetAtTime(0, now, 0.12);
      return;
    }

    this.ensureStarted();
    const fireGain = 0.08 + Math.max(0, Math.min(1, fireProximity)) * 0.28;
    const droneLevel = 0.14 + Math.max(0, Math.min(1, combatTension)) * 0.09;
    this.crackleGain.gain.setTargetAtTime(fireGain, now, 0.15);
    this.droneGain.gain.setTargetAtTime(droneLevel, now, 0.2);
    this.masterGain.gain.setTargetAtTime(volume * 0.36, now, 0.12);
  }

  public dispose(): void {
    if (this.started) {
      try {
        this.windSource.stop();
        this.windLfo.stop();
        this.crackleSource.stop();
        this.droneOsc1.stop();
        this.droneOsc2.stop();
      } catch {
        // Ignore already stopped
      }
    }
    this.masterGain.disconnect();
  }
}

/**
 * Mi-8 Helicopter dual-rotor blade thump loop.
 */
export class HelicopterAudioRig {
  private readonly masterGain: GainNode;
  private readonly noiseSource: AudioBufferSourceNode;
  private readonly chopLfo: OscillatorNode;
  private readonly chopGain: GainNode;
  private started = false;

  constructor(
    private readonly ctx: AudioContext,
    noise: SynthNoiseBuffers,
    destination: AudioNode
  ) {
    this.masterGain = ctx.createGain();
    this.masterGain.gain.value = 0;
    this.masterGain.connect(destination);

    this.noiseSource = ctx.createBufferSource();
    this.noiseSource.buffer = noise.brown;
    this.noiseSource.loop = true;

    const filter = ctx.createBiquadFilter();
    filter.type = 'lowpass';
    filter.frequency.value = 260;

    this.chopGain = ctx.createGain();
    this.chopGain.gain.value = 0.5;

    this.chopLfo = ctx.createOscillator();
    this.chopLfo.type = 'sine';
    this.chopLfo.frequency.value = 11.2; // Mi-8 5-blade rotor beat
    const lfoDepth = ctx.createGain();
    lfoDepth.gain.value = 0.42;
    this.chopLfo.connect(lfoDepth);
    lfoDepth.connect(this.chopGain.gain);

    this.noiseSource.connect(filter);
    filter.connect(this.chopGain);
    this.chopGain.connect(this.masterGain);
  }

  public update(active: boolean, volume: number): void {
    const now = this.ctx.currentTime;
    if (!active || volume <= 0.001) {
      this.masterGain.gain.setTargetAtTime(0, now, 0.14);
      return;
    }
    if (!this.started) {
      this.started = true;
      this.noiseSource.start(now);
      this.chopLfo.start(now);
    }
    this.masterGain.gain.setTargetAtTime(volume * 0.42, now, 0.14);
  }

  public dispose(): void {
    if (this.started) {
      try {
        this.noiseSource.stop();
        this.chopLfo.stop();
      } catch {
        // Ignore
      }
    }
    this.masterGain.disconnect();
  }
}

export type ZombieVocalKind = 'idle' | 'aggro' | 'boss_roar' | 'death';

export function triggerZombieVocal(
  ctx: AudioContext,
  noise: SynthNoiseBuffers,
  destination: AudioNode,
  kind: ZombieVocalKind,
  volume: number
): void {
  const now = ctx.currentTime;
  const isBoss = kind === 'boss_roar';
  const duration = isBoss ? 1.25 : kind === 'idle' ? 0.68 : kind === 'aggro' ? 0.42 : 0.34;

  // Glottal vocal fold source + raspy breath
  const osc = ctx.createOscillator();
  osc.type = 'sawtooth';
  const basePitch = isBoss
    ? 52 + Math.random() * 8
    : kind === 'aggro'
    ? 105 + Math.random() * 35
    : kind === 'death'
    ? 88 + Math.random() * 18
    : 72 + Math.random() * 24;

  osc.frequency.setValueAtTime(basePitch, now);
  osc.frequency.exponentialRampToValueAtTime(
    Math.max(24, basePitch * (isBoss ? 0.58 : kind === 'death' ? 0.5 : 0.78)),
    now + duration
  );

  const breath = ctx.createBufferSource();
  breath.buffer = noise.pink;
  const breathGain = ctx.createGain();
  breathGain.gain.value = isBoss ? 0.6 : 0.42;
  breath.connect(breathGain);

  // Dual throat formant bandpass filters so it sounds like a guttural moan/snarl, not a beep
  const f1 = ctx.createBiquadFilter();
  f1.type = 'bandpass';
  f1.frequency.setValueAtTime(isBoss ? 240 : 380 + Math.random() * 120, now);
  f1.frequency.exponentialRampToValueAtTime(isBoss ? 160 : 260, now + duration);
  f1.Q.value = 3.2;

  const f2 = ctx.createBiquadFilter();
  f2.type = 'bandpass';
  f2.frequency.setValueAtTime(isBoss ? 680 : 960 + Math.random() * 220, now);
  f2.Q.value = 4.0;

  const env = ctx.createGain();
  const peak = volume * (isBoss ? 0.46 : kind === 'aggro' ? 0.24 : 0.17);
  env.gain.setValueAtTime(0.001, now);
  env.gain.linearRampToValueAtTime(peak, now + (isBoss ? 0.14 : 0.06));
  env.gain.exponentialRampToValueAtTime(0.001, now + duration);

  osc.connect(f1);
  osc.connect(f2);
  breathGain.connect(f1);
  breathGain.connect(f2);
  f1.connect(env);
  f2.connect(env);
  env.connect(destination);

  osc.start(now);
  breath.start(now, Math.random() * 1.2);
  osc.stop(now + duration + 0.02);
  breath.stop(now + duration + 0.02);
}

export function triggerWeaponBlast(
  ctx: AudioContext,
  noise: SynthNoiseBuffers,
  destination: AudioNode,
  kind: 'autocannon' | 'cannon' | 'mg' | 'pkm' | 'explosion' | 'crush' | 'reload_start' | 'reload_done' | 'empty',
  volume: number
): void {
  const now = ctx.currentTime;

  if (kind === 'mg' || kind === 'pkm') {
    const dur = kind === 'pkm' ? 0.065 : 0.05;
    const src = ctx.createBufferSource();
    src.buffer = noise.pink;
    const bp = ctx.createBiquadFilter();
    bp.type = 'bandpass';
    bp.frequency.value = kind === 'pkm' ? 1150 : 1480 + Math.random() * 240;
    bp.Q.value = 0.85;
    const g = ctx.createGain();
    g.gain.setValueAtTime(volume * (kind === 'pkm' ? 0.22 : 0.17), now);
    g.gain.exponentialRampToValueAtTime(0.001, now + dur);
    src.connect(bp);
    bp.connect(g);
    g.connect(destination);
    src.start(now, Math.random() * 1.5);
    src.stop(now + dur + 0.01);
    return;
  }

  if (kind === 'autocannon' || kind === 'cannon') {
    const isHeavy = kind === 'cannon';
    const dur = isHeavy ? 0.55 : 0.22;

    // Punchy sub transient
    const sub = ctx.createOscillator();
    sub.type = 'triangle';
    sub.frequency.setValueAtTime(isHeavy ? 125 : 155, now);
    sub.frequency.exponentialRampToValueAtTime(isHeavy ? 32 : 48, now + dur * 0.7);
    const subGain = ctx.createGain();
    subGain.gain.setValueAtTime(volume * (isHeavy ? 0.55 : 0.36), now);
    subGain.gain.exponentialRampToValueAtTime(0.001, now + dur * 0.75);
    sub.connect(subGain);
    subGain.connect(destination);
    sub.start(now);
    sub.stop(now + dur);

    // Filtered propellant crack
    const crack = ctx.createBufferSource();
    crack.buffer = noise.brown;
    const lp = ctx.createBiquadFilter();
    lp.type = 'lowpass';
    lp.frequency.setValueAtTime(isHeavy ? 1800 : 2400, now);
    lp.frequency.exponentialRampToValueAtTime(160, now + dur);
    const cg = ctx.createGain();
    cg.gain.setValueAtTime(volume * (isHeavy ? 0.58 : 0.42), now);
    cg.gain.exponentialRampToValueAtTime(0.001, now + dur);
    crack.connect(lp);
    lp.connect(cg);
    cg.connect(destination);
    crack.start(now, Math.random() * 1.2);
    crack.stop(now + dur + 0.02);
    return;
  }

  if (kind === 'explosion' || kind === 'crush') {
    const isExp = kind === 'explosion';
    const dur = isExp ? 0.68 : 0.2;
    const src = ctx.createBufferSource();
    src.buffer = noise.brown;
    const lp = ctx.createBiquadFilter();
    lp.type = 'lowpass';
    lp.frequency.setValueAtTime(isExp ? 620 : 290, now);
    lp.frequency.exponentialRampToValueAtTime(55, now + dur);
    const g = ctx.createGain();
    g.gain.setValueAtTime(volume * (isExp ? 0.55 : 0.28), now);
    g.gain.exponentialRampToValueAtTime(0.001, now + dur);
    src.connect(lp);
    lp.connect(g);
    g.connect(destination);
    src.start(now, Math.random() * 1.5);
    src.stop(now + dur + 0.02);
    return;
  }

  // Mechanical clicks (reload / empty)
  const osc = ctx.createOscillator();
  osc.type = 'triangle';
  const freq = kind === 'reload_done' ? 680 : kind === 'reload_start' ? 320 : 240;
  osc.frequency.setValueAtTime(freq, now);
  osc.frequency.exponentialRampToValueAtTime(freq * (kind === 'reload_done' ? 1.35 : 0.72), now + 0.09);
  const g = ctx.createGain();
  g.gain.setValueAtTime(volume * 0.18, now);
  g.gain.exponentialRampToValueAtTime(0.001, now + 0.1);
  osc.connect(g);
  g.connect(destination);
  osc.start(now);
  osc.stop(now + 0.11);
}
