import { AudioSettings, VehicleType } from '../core/types';
import {
  AmbientAudioRig,
  createSynthNoiseBuffers,
  EngineAudioRig,
  HelicopterAudioRig,
  SynthNoiseBuffers,
  triggerWeaponBlast,
  triggerZombieVocal,
  ZombieVocalKind
} from './AudioSynthesizer';

export type SoundEvent =
  | 'cannon_fire'
  | 'projectile_fly'
  | 'explosion'
  | 'reload_start'
  | 'reload_complete'
  | 'empty_click';

export interface ContinuousAudioState {
  engineActive: boolean;
  ambientActive: boolean;
  heliActive: boolean;
  speedNorm: number;
  vehicleType: VehicleType;
  fireProximity: number;
  combatTension: number;
  dt: number;
}

export interface AudioManager {
  setAudioAsset(event: SoundEvent, url: string): Promise<void>;
  playCannonFire(isAutocannon?: boolean): void;
  playProjectileFly(): void;
  playExplosion(intensity?: number): void;
  playReloadStart(): void;
  playReloadComplete(): void;
  playEmptyClick(): void;
  playMgShot(isPkm?: boolean, intensityScale?: number): void;
  playCrushThud(intensity?: number): void;
  playZombieSound(kind: ZombieVocalKind): void;
  updateContinuous(state: ContinuousAudioState): void;
  setMuted(muted: boolean): void;
  isMuted(): boolean;
  getSettings(): AudioSettings;
  setVolumes(partial: Partial<Omit<AudioSettings, 'muted'>>): void;
  unlock(): void;
  dispose(): void;
}

const STORAGE_KEY = 'last_tank_audio_prefs_v1';

const DEFAULT_SETTINGS: AudioSettings = {
  muted: false,
  engineVolume: 0.85,
  sfxVolume: 0.85,
  ambientVolume: 0.8
};

export class GameAudioManager implements AudioManager {
  private context: AudioContext | null = null;
  private masterGain: GainNode | null = null;
  private compressor: DynamicsCompressorNode | null = null;
  private noiseBuffers: SynthNoiseBuffers | null = null;
  private engineRig: EngineAudioRig | null = null;
  private ambientRig: AmbientAudioRig | null = null;
  private heliRig: HelicopterAudioRig | null = null;

  private readonly buffers = new Map<SoundEvent, AudioBuffer>();
  private settings: AudioSettings;
  private disposed = false;
  private userUnlocked = false;

  private lastMgMs = 0;
  private lastExplosionMs = 0;
  private lastZombieIdleMs = 0;
  private lastZombieAggroMs = 0;
  private lastZombieDeathMs = 0;
  private lastBossRoarMs = 0;

  private readonly handleUnlockGesture = (): void => {
    this.userUnlocked = true;
    if (!this.settings.muted) {
      this.ensureContext();
    }
    this.removeUnlockListeners();
  };

  constructor() {
    this.settings = this.loadSettings();
    if (typeof window !== 'undefined') {
      window.addEventListener('pointerdown', this.handleUnlockGesture, { passive: true });
      window.addEventListener('touchstart', this.handleUnlockGesture, { passive: true });
      window.addEventListener('keydown', this.handleUnlockGesture, { passive: true });
    }
  }

  private removeUnlockListeners(): void {
    if (typeof window !== 'undefined') {
      window.removeEventListener('pointerdown', this.handleUnlockGesture);
      window.removeEventListener('touchstart', this.handleUnlockGesture);
      window.removeEventListener('keydown', this.handleUnlockGesture);
    }
  }

  private loadSettings(): AudioSettings {
    try {
      const raw = typeof localStorage !== 'undefined' ? localStorage.getItem(STORAGE_KEY) : null;
      if (!raw) return { ...DEFAULT_SETTINGS };
      const parsed = JSON.parse(raw) as Partial<AudioSettings>;
      return {
        muted: Boolean(parsed.muted ?? DEFAULT_SETTINGS.muted),
        engineVolume: clamp01(parsed.engineVolume ?? DEFAULT_SETTINGS.engineVolume),
        sfxVolume: clamp01(parsed.sfxVolume ?? DEFAULT_SETTINGS.sfxVolume),
        ambientVolume: clamp01(parsed.ambientVolume ?? DEFAULT_SETTINGS.ambientVolume)
      };
    } catch {
      return { ...DEFAULT_SETTINGS };
    }
  }

  private saveSettings(): void {
    try {
      if (typeof localStorage !== 'undefined') {
        localStorage.setItem(STORAGE_KEY, JSON.stringify(this.settings));
      }
    } catch {
      // Ignore storage errors
    }
  }

  public unlock(): void {
    this.userUnlocked = true;
    if (!this.settings.muted) {
      this.ensureContext();
    }
  }

  private ensureContext(): AudioContext | null {
    if (this.disposed || this.settings.muted) return null;
    if (!this.context && typeof window !== 'undefined') {
      const AudioCtx =
        window.AudioContext ||
        (window as unknown as { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
      if (AudioCtx) {
        const ctx = new AudioCtx();
        this.context = ctx;
        const comp = ctx.createDynamicsCompressor();
        comp.threshold.value = -14;
        comp.knee.value = 18;
        comp.ratio.value = 6;
        comp.attack.value = 0.005;
        comp.release.value = 0.16;

        const master = ctx.createGain();
        master.gain.value = 0.92;
        comp.connect(master);
        master.connect(ctx.destination);

        this.compressor = comp;
        this.masterGain = master;
        this.noiseBuffers = createSynthNoiseBuffers(ctx);
        this.engineRig = new EngineAudioRig(ctx, this.noiseBuffers, comp);
        this.ambientRig = new AmbientAudioRig(ctx, this.noiseBuffers, comp);
        this.heliRig = new HelicopterAudioRig(ctx, this.noiseBuffers, comp);
      }
    }
    if (this.context && this.context.state === 'suspended' && this.userUnlocked) {
      this.context.resume().catch(() => {});
    }
    return this.context;
  }

  public async setAudioAsset(event: SoundEvent, url: string): Promise<void> {
    const ctx = this.ensureContext();
    if (!ctx) return;
    const response = await fetch(url);
    const data = await response.arrayBuffer();
    const decoded = await ctx.decodeAudioData(data);
    if (!this.disposed) {
      this.buffers.set(event, decoded);
    }
  }

  private playBuffer(event: SoundEvent, volume = 1.0): boolean {
    if (this.settings.muted || this.disposed) return false;
    const buffer = this.buffers.get(event);
    if (!buffer) return false;
    const ctx = this.ensureContext();
    if (!ctx || !this.compressor) return false;

    const source = ctx.createBufferSource();
    source.buffer = buffer;
    const gain = ctx.createGain();
    gain.gain.value = Math.max(0, Math.min(1, volume * this.settings.sfxVolume));
    source.connect(gain);
    gain.connect(this.compressor);
    source.start(0);
    return true;
  }

  public playCannonFire(isAutocannon = false): void {
    if (this.settings.muted || this.settings.sfxVolume <= 0.01) return;
    if (this.playBuffer('cannon_fire', 0.95)) return;
    const ctx = this.ensureContext();
    if (!ctx || !this.noiseBuffers || !this.compressor) return;
    triggerWeaponBlast(
      ctx,
      this.noiseBuffers,
      this.compressor,
      isAutocannon ? 'autocannon' : 'cannon',
      this.settings.sfxVolume
    );
  }

  public playProjectileFly(): void {
    this.playBuffer('projectile_fly', 0.5);
  }

  public playExplosion(intensity = 1.0): void {
    if (this.settings.muted || this.settings.sfxVolume <= 0.01) return;
    const nowMs = performance.now();
    if (nowMs - this.lastExplosionMs < 75) return;
    this.lastExplosionMs = nowMs;

    if (this.playBuffer('explosion', Math.min(1.0, 0.55 + intensity * 0.45))) return;
    const ctx = this.ensureContext();
    if (!ctx || !this.noiseBuffers || !this.compressor) return;
    triggerWeaponBlast(
      ctx,
      this.noiseBuffers,
      this.compressor,
      'explosion',
      this.settings.sfxVolume * Math.min(1, 0.55 + intensity * 0.45)
    );
  }

  public playMgShot(isPkm = false, intensityScale = 1.0): void {
    if (this.settings.muted || this.settings.sfxVolume <= 0.01) return;
    const nowMs = performance.now();
    if (nowMs - this.lastMgMs < 62) return;
    this.lastMgMs = nowMs;

    const ctx = this.ensureContext();
    if (!ctx || !this.noiseBuffers || !this.compressor) return;
    triggerWeaponBlast(
      ctx,
      this.noiseBuffers,
      this.compressor,
      isPkm ? 'pkm' : 'mg',
      this.settings.sfxVolume * clamp01(intensityScale)
    );
  }

  public playCrushThud(intensity = 0.5): void {
    if (this.settings.muted || this.settings.sfxVolume <= 0.01) return;
    const ctx = this.ensureContext();
    if (!ctx || !this.noiseBuffers || !this.compressor) return;
    triggerWeaponBlast(
      ctx,
      this.noiseBuffers,
      this.compressor,
      'crush',
      this.settings.sfxVolume * clamp01(0.45 + intensity * 0.55)
    );
  }

  public playReloadStart(): void {
    if (this.playBuffer('reload_start', 0.65)) return;
    const ctx = this.ensureContext();
    if (!ctx || !this.noiseBuffers || !this.compressor || this.settings.muted) return;
    triggerWeaponBlast(ctx, this.noiseBuffers, this.compressor, 'reload_start', this.settings.sfxVolume);
  }

  public playReloadComplete(): void {
    if (this.playBuffer('reload_complete', 0.75)) return;
    const ctx = this.ensureContext();
    if (!ctx || !this.noiseBuffers || !this.compressor || this.settings.muted) return;
    triggerWeaponBlast(ctx, this.noiseBuffers, this.compressor, 'reload_done', this.settings.sfxVolume);
  }

  public playEmptyClick(): void {
    if (this.playBuffer('empty_click', 0.6)) return;
    const ctx = this.ensureContext();
    if (!ctx || !this.noiseBuffers || !this.compressor || this.settings.muted) return;
    triggerWeaponBlast(ctx, this.noiseBuffers, this.compressor, 'empty', this.settings.sfxVolume);
  }

  public playZombieSound(kind: ZombieVocalKind): void {
    if (this.settings.muted || this.settings.sfxVolume <= 0.01 || !this.userUnlocked) return;
    const nowMs = performance.now();
    if (kind === 'idle') {
      if (nowMs - this.lastZombieIdleMs < 2400) return;
      this.lastZombieIdleMs = nowMs;
    } else if (kind === 'aggro') {
      if (nowMs - this.lastZombieAggroMs < 1300) return;
      this.lastZombieAggroMs = nowMs;
    } else if (kind === 'death') {
      if (nowMs - this.lastZombieDeathMs < 380) return;
      this.lastZombieDeathMs = nowMs;
    } else if (kind === 'boss_roar') {
      if (nowMs - this.lastBossRoarMs < 2600) return;
      this.lastBossRoarMs = nowMs;
    }

    const ctx = this.ensureContext();
    if (!ctx || !this.noiseBuffers || !this.compressor) return;
    triggerZombieVocal(ctx, this.noiseBuffers, this.compressor, kind, this.settings.sfxVolume);
  }

  public updateContinuous(state: ContinuousAudioState): void {
    if (this.disposed || this.settings.muted || !this.userUnlocked) {
      if (this.masterGain && this.context) {
        this.masterGain.gain.setTargetAtTime(0, this.context.currentTime, 0.08);
      }
      return;
    }

    const ctx = this.ensureContext();
    if (!ctx) return;

    if (this.masterGain) {
      this.masterGain.gain.setTargetAtTime(0.92, ctx.currentTime, 0.08);
    }
    this.engineRig?.update(
      state.engineActive,
      state.speedNorm,
      state.vehicleType,
      this.settings.engineVolume,
      state.dt
    );
    this.ambientRig?.update(
      state.ambientActive,
      state.fireProximity,
      state.combatTension,
      this.settings.ambientVolume
    );
    this.heliRig?.update(state.heliActive, this.settings.engineVolume * 0.9);
  }

  public setMuted(muted: boolean): void {
    this.settings.muted = muted;
    this.saveSettings();
    if (!muted && this.userUnlocked) {
      this.ensureContext();
    }
    if (this.masterGain && this.context) {
      this.masterGain.gain.setTargetAtTime(muted ? 0 : 0.92, this.context.currentTime, 0.06);
    }
  }

  public isMuted(): boolean {
    return this.settings.muted;
  }

  public getSettings(): AudioSettings {
    return { ...this.settings };
  }

  public setVolumes(partial: Partial<Omit<AudioSettings, 'muted'>>): void {
    if (partial.engineVolume !== undefined) this.settings.engineVolume = clamp01(partial.engineVolume);
    if (partial.sfxVolume !== undefined) this.settings.sfxVolume = clamp01(partial.sfxVolume);
    if (partial.ambientVolume !== undefined) this.settings.ambientVolume = clamp01(partial.ambientVolume);
    this.saveSettings();
  }

  public dispose(): void {
    if (this.disposed) return;
    this.disposed = true;
    this.removeUnlockListeners();
    this.engineRig?.dispose();
    this.ambientRig?.dispose();
    this.heliRig?.dispose();
    this.buffers.clear();
    if (this.context) {
      this.context.close().catch(() => {});
      this.context = null;
    }
  }
}

function clamp01(v: number): number {
  return Math.max(0, Math.min(1, Number.isFinite(v) ? v : 0.8));
}
