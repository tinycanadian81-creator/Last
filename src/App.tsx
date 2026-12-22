import React, { useCallback, useEffect, useRef, useState } from 'react';
import { GameEngine } from './core/GameEngine';
import {
  AudioSettings,
  DiagnosticInfo,
  DiagnosticSceneMode,
  GameModeId,
  QualityPreset,
  TankTelemetry,
  WeatherMode
} from './core/types';
import { CommanderBriefingModal } from './ui/CommanderBriefingModal';
import { DiagnosticOverlay } from './ui/DiagnosticOverlay';
import { MainMenu } from './ui/MainMenu';
import { MilitaryHud } from './ui/MilitaryHud';
import { TouchControls } from './ui/TouchControls';

const INITIAL_TELEMETRY: TankTelemetry = {
  hp: 135,
  maxHp: 135,
  speedKmh: 0,
  hullHeadingDeg: 90,
  turretHeadingDeg: 90,
  zoomPercent: 60,
  fps: 60,
  isPaused: false,
  aimScreenX: 0,
  aimScreenY: 0,
  missionLabel: 'МИССИЯ 1: ЭВАКУАЦИЯ...',
  gameMode: 'mission_1',
  vehicleType: 'btr80',
  missionStage: 'briefing_modal',
  missionObjective: 'Ознакомьтесь с боевым приказом командира базы',
  commanderMessage: null,
  infantryAlive: 6,
  infantryMax: 6,
  mi8Status: 'standby',
  mi8CooldownSec: 0,
  tigrStatus: 'standby',
  tigrCooldownSec: 0,
  bossActive: false,
  bossName: '',
  bossHp: 0,
  bossMaxHp: 1,
  hordeTotal: 1000,
  factoryVipRescued: 0,
  outpostProgress: 0,
  ammo: 60,
  maxAmmo: 60,
  isReloading: false,
  reloadProgress: 1,
  reloadRemainingSec: 0,
  destroyedTargets: 0,
  zombiesAlive: 0,
  zombiesActive: 0,
  zombiesKilled: 0,
  lastTankDamage: 0,
  tankDamageFlash: false,
  quality: 'medium',
  weatherMode: 'rain',
  sceneMode: 'city_with_tank',
  testSceneActive: false,
  screenMode: 'menu'
};

const INITIAL_DIAGNOSTICS: DiagnosticInfo = {
  webglStatus: 'OK',
  rendererStatus: 'OK',
  gpuVendor: 'Initializing...',
  gpuRenderer: 'Initializing...',
  webglVersion: 'WebGL',
  webglBackend: 'WebGL',
  shadingLanguage: 'GLSL',
  renderHardwareMode: 'UNKNOWN',
  hardwareConcurrency: 0,
  canvasWidth: 0,
  canvasHeight: 0,
  containerWidth: 0,
  containerHeight: 0,
  pixelRatio: 1,
  sceneObjects: 0,
  triangles: 0,
  drawCalls: 0,
  cameraPos: [0, 0, 0],
  lightCount: 0,
  fps: 60,
  avgFps10s: 60,
  onePercentLowFps: 60,
  frameTimeMs: 16.6,
  cpuWorkMs: 1.0,
  gpuTimeMs: null,
  gpuTimerSupported: false,
  sampleWindowSec: 0,
  sampleCount10s: 0,
  quality: 'medium',
  sceneMode: 'city_with_tank',
  testSceneActive: false,
  benchmarkRunning: false,
  benchmarkMode: null,
  benchmarkPhase: 'idle',
  benchmarkRemainingSec: 0,
  benchmarkResults: [],
  errors: []
};

export const App: React.FC = () => {
  const containerRef = useRef<HTMLDivElement | null>(null);
  const engineRef = useRef<GameEngine | null>(null);

  const [telemetry, setTelemetry] = useState<TankTelemetry>(INITIAL_TELEMETRY);
  const [diagnostics, setDiagnostics] = useState<DiagnosticInfo>(INITIAL_DIAGNOSTICS);
  const [showDiagnostics, setShowDiagnostics] = useState<boolean>(false);
  const [audioSettings, setAudioSettings] = useState<AudioSettings>({
    muted: false,
    engineVolume: 0.85,
    sfxVolume: 0.85,
    ambientVolume: 0.8
  });

  useEffect(() => {
    const container = containerRef.current;
    if (!container) return;

    const engine = new GameEngine(
      container,
      (nextTelemetry) => setTelemetry(nextTelemetry),
      (nextDiag) => setDiagnostics(nextDiag),
      (paused) => setTelemetry((prev) => ({ ...prev, isPaused: paused }))
    );
    engineRef.current = engine;
    setAudioSettings(engine.getAudioSettings());

    return () => {
      engine.dispose();
      engineRef.current = null;
    };
  }, []);

  const handleTogglePause = useCallback((): void => {
    engineRef.current?.togglePause();
  }, []);

  const handleToggleMute = useCallback((): void => {
    const nextMuted = !(engineRef.current?.isAudioMuted() ?? false);
    engineRef.current?.setAudioMuted(nextMuted);
    if (engineRef.current) {
      setAudioSettings(engineRef.current.getAudioSettings());
    }
  }, []);

  const handleAudioVolumesChange = useCallback(
    (partial: Partial<Omit<AudioSettings, 'muted'>>): void => {
      engineRef.current?.setAudioVolumes(partial);
      if (engineRef.current) {
        setAudioSettings(engineRef.current.getAudioSettings());
      }
    },
    []
  );

  const handleToggleDiagnostics = useCallback((): void => {
    const next = engineRef.current?.toggleDiagnostics() ?? false;
    setShowDiagnostics(next);
  }, []);

  const handleCloseDiagnostics = useCallback((): void => {
    setShowDiagnostics(false);
    engineRef.current?.setDiagnosticsEnabled(false);
  }, []);

  const handleQualityChange = useCallback((preset: QualityPreset): void => {
    engineRef.current?.setQualityPreset(preset);
  }, []);

  const handleWeatherChange = useCallback((mode: WeatherMode): void => {
    engineRef.current?.setWeatherMode(mode);
  }, []);

  const handleSelectMode = useCallback((mode: GameModeId): void => {
    engineRef.current?.setSelectedMode(mode);
  }, []);

  const handleSelectSceneMode = useCallback((mode: DiagnosticSceneMode): void => {
    engineRef.current?.setDiagnosticSceneMode(mode);
  }, []);

  const handleStartBenchmark = useCallback((): void => {
    engineRef.current?.startBenchmarkSuite();
  }, []);

  const handleStopBenchmark = useCallback((): void => {
    engineRef.current?.stopBenchmarkSuite(true);
  }, []);

  const handleZoomIn = useCallback((): void => {
    engineRef.current?.inputManager.addZoomDelta(-4.5);
  }, []);

  const handleZoomOut = useCallback((): void => {
    engineRef.current?.inputManager.addZoomDelta(4.5);
  }, []);

  const handleJoystickChange = useCallback((x: number, y: number, active: boolean): void => {
    engineRef.current?.inputManager.setJoystick(x, y, active);
  }, []);

  const handleTurretAimDelta = useCallback((deltaYawRad: number, deltaRangeMeters: number): void => {
    engineRef.current?.inputManager.addTurretYawDelta(deltaYawRad);
    engineRef.current?.inputManager.addTurretRangeDelta(deltaRangeMeters);
  }, []);

  const handleTurretRotateHold = useCallback((dir: -1 | 0 | 1): void => {
    engineRef.current?.inputManager.setTurretButtonDir(dir);
  }, []);

  const handleFirePress = useCallback((): void => {
    engineRef.current?.inputManager.requestFire();
  }, []);

  const handleMgFireChange = useCallback((held: boolean): void => {
    engineRef.current?.inputManager.setMgFireHeld(held);
  }, []);

  const handleRepairArmor = useCallback((): void => {
    engineRef.current?.repairTankArmor();
  }, []);

  const handleCallMi8 = useCallback((): void => {
    engineRef.current?.callMi8Reinforcement();
  }, []);

  const handleCallTigr = useCallback((): void => {
    engineRef.current?.callTigrReinforcement();
  }, []);

  const handleStartGame = useCallback((): void => {
    try {
      const orient = screen.orientation as ScreenOrientation & {
        lock?: (o: string) => Promise<void>;
      };
      orient?.lock?.('landscape')?.catch(() => {});
    } catch {
      // Ignore if orientation lock requires fullscreen or isn't supported
    }
    engineRef.current?.startNewGame();
  }, []);

  const handleConfirmBriefing = useCallback((): void => {
    engineRef.current?.confirmBriefing();
  }, []);

  const handleReturnToMenu = useCallback((): void => {
    engineRef.current?.returnToMainMenu();
  }, []);

  const inMenu = telemetry.screenMode === 'menu';

  return (
    <div style={{ position: 'fixed', inset: 0, overflow: 'hidden', backgroundColor: '#1b232e' }}>
      <div
        ref={containerRef}
        style={{ position: 'absolute', inset: 0, width: '100%', height: '100%' }}
      />
      <div
        style={{
          position: 'absolute',
          inset: 0,
          pointerEvents: 'none',
          background:
            'radial-gradient(ellipse at center, rgba(0,0,0,0) 56%, rgba(8,12,8,0.42) 100%)',
          zIndex: 4
        }}
      />

      {inMenu ? (
        <MainMenu
          selectedMode={telemetry.gameMode}
          quality={telemetry.quality}
          weatherMode={telemetry.weatherMode}
          isMuted={audioSettings.muted}
          audioSettings={audioSettings}
          showDiagnostics={showDiagnostics}
          fps={telemetry.fps}
          onSelectMode={handleSelectMode}
          onStartGame={handleStartGame}
          onQualityChange={handleQualityChange}
          onWeatherChange={handleWeatherChange}
          onToggleMute={handleToggleMute}
          onAudioVolumesChange={handleAudioVolumesChange}
          onToggleDiagnostics={handleToggleDiagnostics}
        />
      ) : (
        <>
          {!telemetry.isPaused &&
            telemetry.missionStage !== 'briefing_modal' &&
            telemetry.missionStage !== 'village_rescue' &&
            telemetry.missionStage !== 'build_outpost' &&
            telemetry.missionStage !== 'convoy_arrival' &&
            telemetry.missionStage !== 'victory' && (
              <TouchControls
                disabled={telemetry.isPaused || telemetry.testSceneActive}
                vehicleType={telemetry.vehicleType}
                ammo={telemetry.ammo}
                maxAmmo={telemetry.maxAmmo}
                isReloading={telemetry.isReloading}
                reloadProgress={telemetry.reloadProgress}
                onJoystickChange={handleJoystickChange}
                onTurretAimDelta={handleTurretAimDelta}
                onTurretRotateHold={handleTurretRotateHold}
                onFirePress={handleFirePress}
                onMgFireChange={handleMgFireChange}
              />
            )}

          {telemetry.missionStage === 'briefing_modal' && !telemetry.isPaused && (
            <CommanderBriefingModal onConfirm={handleConfirmBriefing} />
          )}

          <MilitaryHud
            telemetry={telemetry}
            isMuted={audioSettings.muted}
            audioSettings={audioSettings}
            showDiagnostics={showDiagnostics}
            onTogglePause={handleTogglePause}
            onToggleMute={handleToggleMute}
            onAudioVolumesChange={handleAudioVolumesChange}
            onToggleDiagnostics={handleToggleDiagnostics}
            onZoomIn={handleZoomIn}
            onZoomOut={handleZoomOut}
            onQualityChange={handleQualityChange}
            onWeatherChange={handleWeatherChange}
            onRepairArmor={handleRepairArmor}
            onCallMi8={handleCallMi8}
            onCallTigr={handleCallTigr}
            onRestartMission={handleStartGame}
            onReturnToMenu={handleReturnToMenu}
          />
        </>
      )}

      <DiagnosticOverlay
        visible={showDiagnostics}
        diagnostics={diagnostics}
        onSelectQuality={handleQualityChange}
        onSelectSceneMode={handleSelectSceneMode}
        onStartBenchmark={handleStartBenchmark}
        onStopBenchmark={handleStopBenchmark}
        onClose={handleCloseDiagnostics}
      />
    </div>
  );
};

export default App;
