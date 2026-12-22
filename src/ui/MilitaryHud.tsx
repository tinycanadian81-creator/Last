import React, { useEffect, useState } from 'react';
import { AudioSettings, QualityPreset, TankTelemetry, WeatherMode } from '../core/types';
import { AudioSliders } from './AudioSliders';

interface MilitaryHudProps {
  telemetry: TankTelemetry;
  isMuted: boolean;
  audioSettings: AudioSettings;
  showDiagnostics: boolean;
  onTogglePause: () => void;
  onToggleMute: () => void;
  onAudioVolumesChange: (partial: Partial<Omit<AudioSettings, 'muted'>>) => void;
  onToggleDiagnostics: () => void;
  onZoomIn: () => void;
  onZoomOut: () => void;
  onQualityChange: (preset: QualityPreset) => void;
  onWeatherChange: (mode: WeatherMode) => void;
  onRepairArmor: () => void;
  onCallMi8: () => void;
  onCallTigr: () => void;
  onRestartMission: () => void;
  onReturnToMenu: () => void;
}

const panelStyle: React.CSSProperties = {
  background: 'rgba(11, 15, 19, 0.86)',
  border: '1px solid rgba(145, 168, 154, 0.28)',
  borderRadius: '8px',
  color: '#dce4df',
  pointerEvents: 'auto'
};

export const MilitaryHud: React.FC<MilitaryHudProps> = React.memo(({
  telemetry,
  isMuted,
  audioSettings,
  showDiagnostics,
  onTogglePause,
  onToggleMute,
  onAudioVolumesChange,
  onToggleDiagnostics,
  onZoomIn,
  onZoomOut,
  onQualityChange,
  onWeatherChange,
  onRepairArmor,
  onCallMi8,
  onCallTigr,
  onRestartMission,
  onReturnToMenu
}) => {
  const [pauseTab, setPauseTab] = useState<'pause' | 'settings'>('pause');

  useEffect(() => {
    if (!telemetry.isPaused) {
      setPauseTab('pause');
    }
  }, [telemetry.isPaused]);

  const inCutscene =
    telemetry.missionStage === 'village_rescue' ||
    telemetry.missionStage === 'build_outpost' ||
    telemetry.missionStage === 'convoy_arrival';
  const hpPercent = Math.max(0, Math.min(100, (telemetry.hp / Math.max(1, telemetry.maxHp)) * 100));
  const reloadPercent = Math.round(Math.max(0, Math.min(1, telemetry.reloadProgress)) * 100);
  const bossHpPercent = Math.max(
    0,
    Math.min(100, (telemetry.bossHp / Math.max(1, telemetry.bossMaxHp)) * 100)
  );

  const reticleColor =
    telemetry.ammo <= 0
      ? '#ff3b30'
      : telemetry.isReloading
      ? '#ffb300'
      : '#76ff03';

  const weaponLabel = telemetry.vehicleType === 'btr80' ? '30мм 2А72' : '120мм ОРУДИЕ';
  const vehicleTitle = telemetry.vehicleType === 'btr80' ? 'БРОНЯ БТР-80А' : 'БРОНЯ M1A2';
  const squadColor =
    telemetry.infantryAlive === 0
      ? '#ff5252'
      : telemetry.infantryAlive <= 2
      ? '#ffb300'
      : '#76ff03';

  return (
    <div
      style={{
        position: 'fixed',
        inset: 0,
        pointerEvents: 'none',
        zIndex: 20,
        padding:
          'max(6px, env(safe-area-inset-top)) max(10px, env(safe-area-inset-right)) max(6px, env(safe-area-inset-bottom)) max(10px, env(safe-area-inset-left))',
        display: 'flex',
        flexDirection: 'column',
        justifyContent: 'space-between'
      }}
    >
      {/* Subtle Vehicle Hit Edge Flash */}
      {telemetry.tankDamageFlash && (
        <div
          style={{
            position: 'fixed',
            inset: 0,
            pointerEvents: 'none',
            boxShadow: 'inset 0 0 42px rgba(255, 59, 48, 0.55)'
          }}
        />
      )}

      {/* Cinematic Letterbox Bars during Finale Cutscene */}
      {inCutscene && !telemetry.isPaused && (
        <>
          <div
            style={{
              position: 'fixed',
              top: 0,
              left: 0,
              right: 0,
              height: '18px',
              background: '#050708',
              pointerEvents: 'none',
              zIndex: 19
            }}
          />
          <div
            style={{
              position: 'fixed',
              bottom: 0,
              left: 0,
              right: 0,
              height: '18px',
              background: '#050708',
              pointerEvents: 'none',
              zIndex: 19
            }}
          />
        </>
      )}

      {/* Top HUD Bar + Mission Alerts */}
      <div style={{ display: 'flex', flexDirection: 'column', gap: '5px', width: '100%' }}>
        {!inCutscene && (
        <div
          style={{
            display: 'flex',
            justifyContent: 'space-between',
            alignItems: 'flex-start',
            gap: '6px',
            flexWrap: 'wrap'
          }}
        >
          {/* Left: Vehicle Armor, Speed, Infantry Squad & Zombies */}
          <div
            style={{
              ...panelStyle,
              padding: 'clamp(5px, 1.5dvh, 9px) clamp(8px, 1.2vw, 12px)',
              minWidth: 'clamp(165px, 24vw, 232px)'
            }}
          >
            <div
              style={{
                display: 'flex',
                justifyContent: 'space-between',
                alignItems: 'center',
                fontSize: 'clamp(9px, 1.1vw, 10.5px)',
                letterSpacing: '0.07em',
                color: '#8ea396',
                marginBottom: '3px',
                gap: '6px'
              }}
            >
              <span>{vehicleTitle}</span>
              <span style={{ display: 'flex', alignItems: 'center', gap: '5px' }}>
                {telemetry.lastTankDamage > 0 && (
                  <span style={{ color: '#ff5252', fontWeight: 800 }}>
                    -{telemetry.lastTankDamage}
                  </span>
                )}
                <span style={{ color: hpPercent > 35 ? '#9ef01a' : '#ff3b30', fontWeight: 800 }}>
                  {telemetry.hp}/{telemetry.maxHp}
                </span>
              </span>
            </div>

            <div
              style={{
                width: '100%',
                height: '5px',
                background: 'rgba(255,255,255,0.1)',
                borderRadius: '3px',
                overflow: 'hidden',
                marginBottom: '5px'
              }}
            >
              <div
                style={{
                  width: `${hpPercent}%`,
                  height: '100%',
                  background: hpPercent > 35 ? '#76ff03' : '#ff3b30',
                  transition: 'width 0.15s ease'
                }}
              />
            </div>

            <div
              style={{
                display: 'flex',
                gap: 'clamp(7px, 1.1vw, 12px)',
                fontSize: 'clamp(10px, 1.2vw, 11.5px)',
                fontWeight: 700
              }}
            >
              <div>
                <span style={{ color: '#8ea396', fontSize: '8.5px', display: 'block' }}>СКР</span>
                <span>{telemetry.speedKmh}</span>
              </div>
              {telemetry.gameMode === 'mission_1' && (
                <div>
                  <span style={{ color: '#8ea396', fontSize: '8.5px', display: 'block' }}>ПЕХОТА</span>
                  <span style={{ color: squadColor }}>
                    {telemetry.infantryAlive}/{telemetry.infantryMax}
                  </span>
                </div>
              )}
              <div>
                <span style={{ color: '#8ea396', fontSize: '8.5px', display: 'block' }}>ЗОМБИ</span>
                <span>{telemetry.zombiesAlive}</span>
              </div>
              <div>
                <span style={{ color: '#8ea396', fontSize: '8.5px', display: 'block' }}>УБИТО</span>
                <span style={{ color: '#76ff03' }}>{telemetry.zombiesKilled}</span>
              </div>
            </div>
          </div>

          {/* Center: Mission Objective, Ammo & Mi-8 Reinforcement */}
          <div
            style={{
              ...panelStyle,
              padding: 'clamp(5px, 1.4dvh, 8px) clamp(8px, 1.2vw, 13px)',
              minWidth: 'clamp(175px, 26vw, 260px)',
              maxWidth: 'min(330px, 44vw)',
              textAlign: 'center',
              display: 'flex',
              flexDirection: 'column',
              gap: '3px'
            }}
          >
            <div style={{ fontSize: 'clamp(9px, 1.1vw, 10px)', fontWeight: 800, letterSpacing: '0.1em', color: '#ffb300' }}>
              {telemetry.missionLabel}
            </div>
            <div
              style={{
                fontSize: 'clamp(9.5px, 1.15vw, 11px)',
                color: '#dce4df',
                lineHeight: 1.22,
                whiteSpace: 'nowrap',
                overflow: 'hidden',
                textOverflow: 'ellipsis'
              }}
            >
              {telemetry.missionObjective}
            </div>

            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: '8px', marginTop: '1px' }}>
              <span style={{ fontSize: '9.5px', color: '#8ea396' }}>{weaponLabel}</span>
              <span
                style={{
                  fontSize: 'clamp(11px, 1.4vw, 14px)',
                  fontWeight: 800,
                  color: telemetry.ammo <= 0 ? '#ff3b30' : telemetry.ammo <= 5 ? '#ffb300' : '#dce4df'
                }}
              >
                {telemetry.ammo}/{telemetry.maxAmmo}
              </span>
            </div>
            <div style={{ width: '100%', height: '4px', background: 'rgba(255,255,255,0.1)', borderRadius: '2px', overflow: 'hidden' }}>
              <div
                style={{
                  width: `${telemetry.ammo <= 0 ? 0 : reloadPercent}%`,
                  height: '100%',
                  background: reticleColor,
                  transition: 'width 0.08s linear'
                }}
              />
            </div>

            {telemetry.gameMode === 'mission_1' &&
              (telemetry.mi8Status !== 'standby' || telemetry.tigrStatus !== 'standby') && (
              <div style={{ marginTop: '3px', display: 'flex', flexDirection: 'column', gap: '3px' }}>
                {telemetry.tigrStatus !== 'standby' && (
                  telemetry.tigrStatus === 'ready' ? (
                    <button
                      type="button"
                      onClick={onCallTigr}
                      aria-label="Вызвать бронеавтомобиль Тигр с пулемётом"
                      style={{
                        width: '100%',
                        minHeight: '32px',
                        padding: '4px 8px',
                        borderRadius: '5px',
                        border: '1.5px solid #ffd54f',
                        background: 'linear-gradient(135deg, #e65100 0%, #f57c00 100%)',
                        color: '#ffffff',
                        fontSize: '10.5px',
                        fontWeight: 900,
                        letterSpacing: '0.07em',
                        cursor: 'pointer',
                        boxShadow: '0 0 12px rgba(255, 179, 0, 0.4)'
                      }}
                    >
                      ВЫЗВАТЬ ТИГР · ПУЛЕМЁТ
                    </button>
                  ) : telemetry.tigrStatus === 'cooldown' ? (
                    <div
                      style={{
                        padding: '3px 6px',
                        borderRadius: '4px',
                        background: 'rgba(255, 152, 0, 0.16)',
                        border: '1px solid rgba(255, 152, 0, 0.45)',
                        color: '#ffcc80',
                        fontSize: '10px',
                        fontWeight: 800
                      }}
                    >
                      ТИГР ГОТОВ ЧЕРЕЗ {telemetry.tigrCooldownSec}с
                    </div>
                  ) : (
                    <div
                      style={{
                        padding: '3px 6px',
                        borderRadius: '4px',
                        background: 'rgba(118, 255, 3, 0.15)',
                        border: '1px solid rgba(118, 255, 3, 0.45)',
                        color: '#b9ff66',
                        fontSize: '10px',
                        fontWeight: 800
                      }}
                    >
                      БРОНЕВИК «ТИГР» В БОЮ
                    </div>
                  )
                )}

                {telemetry.mi8Status !== 'standby' && (
                  telemetry.mi8Status === 'ready' ? (
                    <button
                      type="button"
                      onClick={onCallMi8}
                      aria-label="Вызвать вертолёт МИ-8 с пехотой"
                      style={{
                        width: '100%',
                        minHeight: '32px',
                        padding: '4px 8px',
                        borderRadius: '5px',
                        border: '1.5px solid #b9ff66',
                        background: 'linear-gradient(135deg, #2e7d32 0%, #558b2f 100%)',
                        color: '#ffffff',
                        fontSize: '10.5px',
                        fontWeight: 900,
                        letterSpacing: '0.07em',
                        cursor: 'pointer',
                        boxShadow: '0 0 12px rgba(118, 255, 3, 0.4)'
                      }}
                    >
                      ВЫЗВАТЬ МИ-8 · ДЕСАНТ
                    </button>
                  ) : telemetry.mi8Status === 'cooldown' ? (
                    <div
                      style={{
                        padding: '3px 6px',
                        borderRadius: '4px',
                        background: 'rgba(255, 179, 0, 0.16)',
                        border: '1px solid rgba(255, 179, 0, 0.45)',
                        color: '#ffd54f',
                        fontSize: '10px',
                        fontWeight: 800
                      }}
                    >
                      МИ-8 ГОТОВ ЧЕРЕЗ {telemetry.mi8CooldownSec}с
                    </div>
                  ) : (
                    <div
                      style={{
                        padding: '3px 6px',
                        borderRadius: '4px',
                        background: 'rgba(0, 229, 255, 0.15)',
                        border: '1px solid rgba(0, 229, 255, 0.45)',
                        color: '#80deea',
                        fontSize: '10px',
                        fontWeight: 800
                      }}
                    >
                      МИ-8 В ПУТИ · ВЫСАДКА
                    </div>
                  )
                )}
              </div>
            )}
          </div>

          {/* Right: FPS, Zoom, DIAG, Mute & Pause */}
          <div style={{ display: 'flex', gap: '5px', alignItems: 'center', pointerEvents: 'auto' }}>
            <div
              style={{
                ...panelStyle,
                padding: '4px 7px',
                display: 'flex',
                alignItems: 'center',
                gap: '4px',
                fontSize: '10.5px'
              }}
            >
              <span style={{ color: '#8ea396', fontWeight: 700 }}>{telemetry.fps}</span>
              <button
                type="button"
                onClick={onZoomOut}
                aria-label="Отдалить камеру"
                style={miniBtnStyle}
              >
                −
              </button>
              <button
                type="button"
                onClick={onZoomIn}
                aria-label="Приблизить камеру"
                style={miniBtnStyle}
              >
                +
              </button>
            </div>

            <button
              type="button"
              onClick={onToggleDiagnostics}
              aria-label="Диагностика рендеринга"
              style={{
                ...panelStyle,
                padding: '0 8px',
                fontSize: '10.5px',
                fontWeight: 700,
                cursor: 'pointer',
                minHeight: 'clamp(32px, 9.5dvh, 42px)',
                color: showDiagnostics ? '#ffb300' : '#dce4df',
                borderColor: showDiagnostics ? 'rgba(255, 179, 0, 0.7)' : 'rgba(145, 168, 154, 0.28)'
              }}
            >
              DIAG
            </button>

            <button
              type="button"
              onClick={onToggleMute}
              aria-label={isMuted ? 'Включить звук' : 'Выключить звук'}
              style={{
                ...panelStyle,
                padding: '0 8px',
                fontSize: '10.5px',
                fontWeight: 700,
                cursor: 'pointer',
                minHeight: 'clamp(32px, 9.5dvh, 42px)',
                color: isMuted ? '#8ea396' : '#76ff03'
              }}
            >
              {isMuted ? 'ЗВУК ✕' : 'ЗВУК'}
            </button>

            <button
              type="button"
              onClick={onTogglePause}
              aria-label="Пауза"
              style={{
                ...panelStyle,
                padding: '0 10px',
                fontSize: '11px',
                fontWeight: 800,
                letterSpacing: '0.06em',
                cursor: 'pointer',
                minHeight: 'clamp(32px, 9.5dvh, 42px)'
              }}
            >
              {telemetry.isPaused ? 'ИГРАТЬ' : 'ПАУЗА'}
            </button>
          </div>
        </div>
        )}

        {/* City Horde Alert Bar (~1,000 zombies invading Miass) */}
        {telemetry.missionStage === 'city_horde' && !telemetry.isPaused && !inCutscene && (
          <div
            style={{
              alignSelf: 'center',
              width: 'min(460px, 88vw)',
              background: 'rgba(26, 12, 8, 0.9)',
              border: '1.5px solid rgba(255, 111, 0, 0.8)',
              borderRadius: '6px',
              padding: '5px 11px',
              pointerEvents: 'none'
            }}
          >
            <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: '10.5px', fontWeight: 900, color: '#ffab40', marginBottom: '3px', letterSpacing: '0.06em' }}>
              <span>МАССИРОВАННАЯ ОРДА В ЦЕНТРЕ МИАССА</span>
              <span>
                ОСТАЛОСЬ: {telemetry.hordeRemaining ?? telemetry.zombiesAlive} / {telemetry.hordeTotal ?? 1000}
              </span>
            </div>
            <div style={{ width: '100%', height: '6px', background: 'rgba(255,255,255,0.12)', borderRadius: '3px', overflow: 'hidden' }}>
              <div
                style={{
                  width: `${Math.min(100, Math.round(((telemetry.hordeRemaining ?? telemetry.zombiesAlive) / Math.max(1, telemetry.hordeTotal ?? 1000)) * 100))}%`,
                  height: '100%',
                  background: 'linear-gradient(90deg, #ff6d00, #d50000)'
                }}
              />
            </div>
          </div>
        )}

        {/* Boss HP Bar */}
        {telemetry.bossActive && !telemetry.isPaused && !inCutscene && (
          <div
            style={{
              alignSelf: 'center',
              width: 'min(420px, 84vw)',
              background: 'rgba(24, 8, 8, 0.88)',
              border: '1px solid rgba(255, 68, 68, 0.72)',
              borderRadius: '6px',
              padding: '4px 10px',
              pointerEvents: 'none'
            }}
          >
            <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: '10px', fontWeight: 900, color: '#ff8a80', marginBottom: '3px' }}>
              <span>БОСС ОРДЫ · {telemetry.bossName}</span>
              <span>{telemetry.bossHp} / {telemetry.bossMaxHp}</span>
            </div>
            <div style={{ width: '100%', height: '6px', background: 'rgba(255,255,255,0.12)', borderRadius: '3px', overflow: 'hidden' }}>
              <div style={{ width: `${bossHpPercent}%`, height: '100%', background: 'linear-gradient(90deg, #d50000, #ff6d00)' }} />
            </div>
          </div>
        )}

        {/* Factory Leadership Rescue Objective Bar */}
        {telemetry.missionStage === 'factory_rescue' && !telemetry.isPaused && !inCutscene && (
          <div
            style={{
              alignSelf: 'center',
              width: 'min(470px, 90vw)',
              background: 'rgba(18, 22, 12, 0.92)',
              border: '1.5px solid rgba(255, 193, 7, 0.75)',
              borderRadius: '6px',
              padding: '5px 11px',
              pointerEvents: 'none'
            }}
          >
            <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: '10.5px', fontWeight: 900, color: '#ffd54f', marginBottom: '3px', letterSpacing: '0.05em' }}>
              <span>СПАСЕНИЕ РУКОВОДСТВА ЗАВОДА «УРАЛ»</span>
              <span>{telemetry.factoryVipRescued ?? 0}/4</span>
            </div>
            <div style={{ width: '100%', height: '5px', background: 'rgba(255,255,255,0.12)', borderRadius: '3px', overflow: 'hidden', marginBottom: '3px' }}>
              <div
                style={{
                  width: `${Math.round(((telemetry.factoryVipRescued ?? 0) / 4) * 100)}%`,
                  height: '100%',
                  background: '#ffb300',
                  transition: 'width 0.15s linear'
                }}
              />
            </div>
            <div style={{ fontSize: '9.5px', color: '#dce4df' }}>
              Прорвитесь через северный мост во двор завода «УРАЛ» и прикройте посадку в «Тигр»
            </div>
          </div>
        )}

        {/* Cinematic Cutscene Banner: Village Evacuation / Outpost Construction / Convoy Arrival */}
        {inCutscene && !telemetry.isPaused && (
          <div
            style={{
              alignSelf: 'center',
              marginTop: '14px',
              width: 'min(520px, 90vw)',
              background: 'rgba(9, 16, 12, 0.92)',
              border: '1.5px solid rgba(118, 255, 3, 0.7)',
              borderRadius: '8px',
              padding: '7px 14px',
              pointerEvents: 'none',
              boxShadow: '0 8px 24px rgba(0,0,0,0.6)'
            }}
          >
            <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: '11px', fontWeight: 900, color: '#b9ff66', marginBottom: '4px', letterSpacing: '0.06em' }}>
              <span>
                {telemetry.missionStage === 'village_rescue'
                  ? 'КАТСЦЕНА · ЭВАКУАЦИЯ ГРАЖДАНСКИХ НА УРАЛ-4320'
                  : telemetry.missionStage === 'convoy_arrival'
                  ? 'КАТСЦЕНА 2/2 · ПРИБЫТИЕ КАМАЗА И ТИГРА С КОМАНДИРОМ'
                  : 'КАТСЦЕНА 1/2 · ПОСТРОЙКА БЛОКПОСТА (ВЫШКИ, ДОТЫ, ПАЛАТКА)'}
              </span>
              <span>
                {telemetry.missionStage === 'village_rescue'
                  ? `${telemetry.civiliansRescued ?? 0}/6`
                  : telemetry.missionStage === 'convoy_arrival'
                  ? '100%'
                  : `${telemetry.outpostProgress}%`}
              </span>
            </div>
            <div style={{ width: '100%', height: '7px', background: 'rgba(255,255,255,0.14)', borderRadius: '4px', overflow: 'hidden' }}>
              <div
                style={{
                  width: `${
                    telemetry.missionStage === 'village_rescue'
                      ? Math.round(((telemetry.civiliansRescued ?? 0) / 6) * 100)
                      : telemetry.missionStage === 'convoy_arrival'
                      ? 100
                      : telemetry.outpostProgress
                  }%`,
                  height: '100%',
                  background: '#76ff03',
                  transition: 'width 0.15s linear'
                }}
              />
            </div>
          </div>
        )}

        {/* Commander Tactical Radio Message */}
        {telemetry.commanderMessage && !telemetry.isPaused && telemetry.missionStage !== 'victory' && (
          <div
            style={{
              alignSelf: 'center',
              maxWidth: 'min(560px, 90vw)',
              background: 'rgba(12, 18, 16, 0.86)',
              border: '1px solid rgba(255, 179, 0, 0.45)',
              borderRadius: '6px',
              padding: '4px 11px',
              color: '#ffe082',
              fontSize: 'clamp(10px, 1.3vw, 11.5px)',
              fontWeight: 600,
              textAlign: 'center',
              pointerEvents: 'none'
            }}
          >
            {telemetry.commanderMessage}
          </div>
        )}
      </div>

      {/* Dynamic Tactical Aim Crosshair */}
      {!telemetry.isPaused &&
        !telemetry.testSceneActive &&
        !inCutscene &&
        telemetry.missionStage !== 'briefing_modal' &&
        telemetry.missionStage !== 'victory' && (
        <div
          style={{
            position: 'fixed',
            left: `${telemetry.aimScreenX}px`,
            top: `${telemetry.aimScreenY}px`,
            transform: 'translate(-50%, -50%)',
            width: '34px',
            height: '34px',
            pointerEvents: 'none'
          }}
        >
          <svg width="34" height="34" viewBox="0 0 38 38" fill="none">
            <circle
              cx="19"
              cy="19"
              r="12"
              stroke={reticleColor}
              strokeWidth="1.6"
              strokeOpacity="0.85"
              strokeDasharray={telemetry.isReloading ? '4 3' : undefined}
            />
            <line x1="19" y1="2" x2="19" y2="10" stroke={reticleColor} strokeWidth="1.6" />
            <line x1="19" y1="28" x2="19" y2="36" stroke={reticleColor} strokeWidth="1.6" />
            <line x1="2" y1="19" x2="10" y2="19" stroke={reticleColor} strokeWidth="1.6" />
            <line x1="28" y1="19" x2="36" y2="19" stroke={reticleColor} strokeWidth="1.6" />
            <circle cx="19" cy="19" r="2.2" fill={reticleColor} />
          </svg>
        </div>
      )}

      {/* Emergency Armor Repair Notice when HP reaches 0 */}
      {telemetry.hp <= 0 && !telemetry.isPaused && telemetry.missionStage !== 'victory' && (
        <div
          style={{
            position: 'fixed',
            left: '50%',
            bottom: 'max(14px, env(safe-area-inset-bottom))',
            transform: 'translateX(-50%)',
            pointerEvents: 'auto',
            zIndex: 25
          }}
        >
          <button
            type="button"
            onClick={onRepairArmor}
            style={{
              ...panelStyle,
              padding: '9px 16px',
              background: 'rgba(183, 28, 28, 0.92)',
              border: '1.5px solid #ff8a80',
              color: '#ffffff',
              fontSize: '12px',
              fontWeight: 800,
              letterSpacing: '0.08em',
              cursor: 'pointer'
            }}
          >
            БРОНЯ ПРОБИТА · РЕМОНТ
          </button>
        </div>
      )}

      {/* Mission 1 Victory Modal */}
      {telemetry.missionStage === 'victory' && (
        <div
          style={{
            position: 'fixed',
            inset: 0,
            background: 'rgba(6, 12, 8, 0.78)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            pointerEvents: 'auto',
            padding: '12px',
            zIndex: 30
          }}
        >
          <div
            style={{
              ...panelStyle,
              padding: '16px 20px',
              maxWidth: '440px',
              width: '100%',
              maxHeight: 'calc(100dvh - 24px)',
              overflowY: 'auto',
              borderColor: 'rgba(118, 255, 3, 0.65)'
            }}
          >
            <div style={{ fontSize: '11px', fontWeight: 800, color: '#76ff03', letterSpacing: '0.14em', marginBottom: '4px' }}>
              ЦЕНТР МИАССА ОЧИЩЕН · ПЛАЦДАРМ ГОТОВ
            </div>
            <div style={{ fontSize: 'clamp(17px, 2.5vw, 22px)', fontWeight: 900, color: '#ffffff', marginBottom: '8px' }}>
              МИССИЯ «ЭВАКУАЦИЯ...» ВЫПОЛНЕНА
            </div>
            <p style={{ margin: '0 0 12px 0', fontSize: '12px', color: '#b8c8be', lineHeight: 1.45 }}>
              Орда и АЛЬФА-МУТАНТ уничтожены, руководство завода «УРАЛ» спасено. Бойцы развернули укреплённый блокпост с вышками и пулемётными гнёздами, а колонна КамАЗа и командирского «Тигра» прибыла на площадь.
            </p>
            <div
              style={{
                display: 'grid',
                gridTemplateColumns: 'repeat(3, 1fr)',
                gap: '8px',
                marginBottom: '14px',
                background: 'rgba(255,255,255,0.04)',
                borderRadius: '6px',
                padding: '8px',
                textAlign: 'center'
              }}
            >
              <div>
                <div style={{ fontSize: '9.5px', color: '#8ea396' }}>ЗОМБИ УБИТО</div>
                <div style={{ fontSize: '15px', fontWeight: 900, color: '#76ff03' }}>{telemetry.zombiesKilled}</div>
              </div>
              <div>
                <div style={{ fontSize: '9.5px', color: '#8ea396' }}>ПЕХОТА</div>
                <div style={{ fontSize: '15px', fontWeight: 900, color: '#ffe082' }}>{telemetry.infantryAlive}/{telemetry.infantryMax}</div>
              </div>
              <div>
                <div style={{ fontSize: '9.5px', color: '#8ea396' }}>РАЗРУШЕНО</div>
                <div style={{ fontSize: '15px', fontWeight: 900, color: '#dce4df' }}>{telemetry.destroyedTargets}</div>
              </div>
            </div>
            <div style={{ display: 'flex', gap: '8px' }}>
              <button
                type="button"
                onClick={onRestartMission}
                style={{
                  flex: 1,
                  padding: '10px',
                  borderRadius: '7px',
                  border: 'none',
                  background: '#ff6d00',
                  color: '#ffffff',
                  fontSize: '13px',
                  fontWeight: 800,
                  cursor: 'pointer'
                }}
              >
                ИГРАТЬ СНОВА
              </button>
              <button
                type="button"
                onClick={onReturnToMenu}
                style={{
                  flex: 1,
                  padding: '10px',
                  borderRadius: '7px',
                  border: '1px solid rgba(145, 168, 154, 0.38)',
                  background: 'rgba(255, 255, 255, 0.06)',
                  color: '#dce4df',
                  fontSize: '13px',
                  fontWeight: 700,
                  cursor: 'pointer'
                }}
              >
                ГЛАВНОЕ МЕНЮ
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Spacious Tabbed Pause & Settings Modal */}
      {telemetry.isPaused && telemetry.missionStage !== 'briefing_modal' && (
        <div
          style={{
            position: 'fixed',
            inset: 0,
            background: 'rgba(6, 9, 12, 0.86)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            overflowY: 'auto',
            pointerEvents: 'auto',
            padding:
              'max(8px, env(safe-area-inset-top)) max(12px, env(safe-area-inset-right)) max(8px, env(safe-area-inset-bottom)) max(12px, env(safe-area-inset-left))',
            zIndex: 32
          }}
        >
          <div
            style={{
              ...panelStyle,
              padding: 'clamp(12px, 2.4dvh, 20px) clamp(14px, 2.6vw, 22px)',
              width: 'min(760px, 95vw)',
              maxHeight: 'calc(100dvh - 16px)',
              overflowY: 'auto',
              WebkitOverflowScrolling: 'touch',
              margin: 'auto',
              borderRadius: '12px',
              border: '1.5px solid rgba(255, 179, 0, 0.48)',
              boxShadow: '0 20px 50px rgba(0, 0, 0, 0.72)',
              display: 'block'
            }}
          >
            {/* Modal Header + Spacious Tab Switcher */}
            <div
              style={{
                display: 'flex',
                justifyContent: 'space-between',
                alignItems: 'center',
                gap: '10px',
                borderBottom: '1px solid rgba(145, 168, 154, 0.22)',
                paddingBottom: '10px',
                marginBottom: '12px',
                flexWrap: 'wrap'
              }}
            >
              <div>
                <div style={{ fontSize: '18px', fontWeight: 900, letterSpacing: '0.09em', color: '#ffb300' }}>
                  {pauseTab === 'pause' ? 'ПАУЗА // LAST TANK' : 'НАСТРОЙКИ ИГРЫ'}
                </div>
                <div style={{ fontSize: '11.5px', color: '#9eb3a6', fontWeight: 700 }}>
                  {telemetry.missionLabel}
                </div>
              </div>

              <div style={{ display: 'flex', gap: '8px' }}>
                <button
                  type="button"
                  onClick={() => setPauseTab('pause')}
                  style={{
                    minHeight: '42px',
                    padding: '8px 16px',
                    borderRadius: '8px',
                    border: pauseTab === 'pause' ? '1.5px solid #ffb300' : '1px solid rgba(145,168,154,0.32)',
                    background: pauseTab === 'pause' ? 'rgba(255, 179, 0, 0.2)' : 'rgba(255,255,255,0.05)',
                    color: pauseTab === 'pause' ? '#ffe082' : '#c4d2c9',
                    fontSize: '12.5px',
                    fontWeight: 800,
                    cursor: 'pointer'
                  }}
                >
                  МЕНЮ ПАУЗЫ
                </button>
                <button
                  type="button"
                  onClick={() => setPauseTab('settings')}
                  style={{
                    minHeight: '42px',
                    padding: '8px 16px',
                    borderRadius: '8px',
                    border: pauseTab === 'settings' ? '1.5px solid #76ff03' : '1px solid rgba(145,168,154,0.32)',
                    background: pauseTab === 'settings' ? 'rgba(118, 255, 3, 0.16)' : 'rgba(255,255,255,0.05)',
                    color: pauseTab === 'settings' ? '#b9ff66' : '#c4d2c9',
                    fontSize: '12.5px',
                    fontWeight: 800,
                    cursor: 'pointer'
                  }}
                >
                  НАСТРОЙКИ
                </button>
              </div>
            </div>

            {pauseTab === 'pause' ? (
              <div style={{ display: 'flex', flexDirection: 'column', gap: '14px' }}>
                {/* Objective + Live Stats */}
                <div
                  style={{
                    display: 'grid',
                    gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))',
                    gap: '10px',
                    background: 'rgba(255, 255, 255, 0.04)',
                    border: '1px solid rgba(145, 168, 154, 0.2)',
                    borderRadius: '9px',
                    padding: '11px 14px'
                  }}
                >
                  <div>
                    <div style={{ fontSize: '10px', color: '#8ea396', fontWeight: 800, letterSpacing: '0.08em', marginBottom: '3px' }}>
                      ТЕКУЩАЯ ЗАДАЧА
                    </div>
                    <div style={{ fontSize: '13px', fontWeight: 700, color: '#ffffff', lineHeight: 1.38 }}>
                      {telemetry.missionObjective}
                    </div>
                  </div>
                  <div
                    style={{
                      display: 'flex',
                      justifyContent: 'space-around',
                      alignItems: 'center',
                      borderLeft: '1px solid rgba(145,168,154,0.18)',
                      paddingLeft: '10px',
                      textAlign: 'center'
                    }}
                  >
                    <div>
                      <div style={{ fontSize: '10px', color: '#8ea396' }}>БРОНЯ</div>
                      <div style={{ fontSize: '15px', fontWeight: 900, color: '#76ff03' }}>
                        {telemetry.hp}/{telemetry.maxHp}
                      </div>
                    </div>
                    <div>
                      <div style={{ fontSize: '10px', color: '#8ea396' }}>ПЕХОТА</div>
                      <div style={{ fontSize: '15px', fontWeight: 900, color: '#ffe082' }}>
                        {telemetry.infantryAlive}/{telemetry.infantryMax}
                      </div>
                    </div>
                    <div>
                      <div style={{ fontSize: '10px', color: '#8ea396' }}>УБИТО</div>
                      <div style={{ fontSize: '15px', fontWeight: 900, color: '#dce4df' }}>
                        {telemetry.zombiesKilled}
                      </div>
                    </div>
                  </div>
                </div>

                {/* Big 2x2 Action Buttons */}
                <div
                  style={{
                    display: 'grid',
                    gridTemplateColumns: 'repeat(auto-fit, minmax(210px, 1fr))',
                    gap: '10px'
                  }}
                >
                  <button
                    type="button"
                    onClick={onTogglePause}
                    style={{
                      minHeight: '50px',
                      padding: '10px 16px',
                      borderRadius: '8px',
                      border: 'none',
                      background: 'linear-gradient(135deg, #ff7a00 0%, #e65100 100%)',
                      color: '#ffffff',
                      fontSize: '14px',
                      fontWeight: 900,
                      letterSpacing: '0.07em',
                      cursor: 'pointer'
                    }}
                  >
                    ПРОДОЛЖИТЬ БОЙ
                  </button>

                  <button
                    type="button"
                    onClick={() => setPauseTab('settings')}
                    style={{
                      minHeight: '50px',
                      padding: '10px 16px',
                      borderRadius: '8px',
                      border: '1px solid rgba(118, 255, 3, 0.45)',
                      background: 'rgba(118, 255, 3, 0.12)',
                      color: '#b9ff66',
                      fontSize: '13.5px',
                      fontWeight: 800,
                      cursor: 'pointer'
                    }}
                  >
                    НАСТРОЙКИ ГРАФИКИ И ЗВУКА
                  </button>

                  <button
                    type="button"
                    onClick={onRestartMission}
                    style={{
                      minHeight: '48px',
                      padding: '10px 16px',
                      borderRadius: '8px',
                      border: '1px solid rgba(255, 179, 0, 0.45)',
                      background: 'rgba(255, 179, 0, 0.12)',
                      color: '#ffe082',
                      fontSize: '13.5px',
                      fontWeight: 800,
                      cursor: 'pointer'
                    }}
                  >
                    НАЧАТЬ ЗАНОВО
                  </button>

                  <button
                    type="button"
                    onClick={onReturnToMenu}
                    style={{
                      minHeight: '48px',
                      padding: '10px 16px',
                      borderRadius: '8px',
                      border: '1px solid rgba(145, 168, 154, 0.42)',
                      background: 'rgba(255, 255, 255, 0.06)',
                      color: '#e2ebe6',
                      fontSize: '13.5px',
                      fontWeight: 800,
                      cursor: 'pointer'
                    }}
                  >
                    ГЛАВНОЕ МЕНЮ
                  </button>
                </div>
              </div>
            ) : (
              /* Spacious Settings Tab */
              <div
                style={{
                  display: 'grid',
                  gridTemplateColumns: 'repeat(auto-fit, minmax(250px, 1fr))',
                  gap: '16px',
                  alignItems: 'start'
                }}
              >
                <div style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
                  <div>
                    <div style={{ fontSize: '11px', color: '#8ea396', fontWeight: 800, marginBottom: '7px', letterSpacing: '0.08em' }}>
                      КАЧЕСТВО ГРАФИКИ
                    </div>
                    <div style={{ display: 'flex', gap: '8px' }}>
                      {([
                        { id: 'low' as QualityPreset, label: 'LOW', sub: 'Макс FPS' },
                        { id: 'medium' as QualityPreset, label: 'MEDIUM', sub: 'Баланс' },
                        { id: 'high' as QualityPreset, label: 'HIGH', sub: 'Детали' }
                      ]).map((p) => (
                        <button
                          key={p.id}
                          type="button"
                          onClick={() => onQualityChange(p.id)}
                          style={{
                            flex: 1,
                            minHeight: '48px',
                            padding: '6px 6px',
                            borderRadius: '8px',
                            border:
                              telemetry.quality === p.id
                                ? '1.5px solid #76ff03'
                                : '1px solid rgba(145,168,154,0.32)',
                            background:
                              telemetry.quality === p.id
                                ? 'rgba(118,255,3,0.18)'
                                : 'rgba(255,255,255,0.05)',
                            color: telemetry.quality === p.id ? '#ffffff' : '#dce4df',
                            cursor: 'pointer',
                            display: 'flex',
                            flexDirection: 'column',
                            alignItems: 'center',
                            justifyContent: 'center',
                            gap: '2px'
                          }}
                        >
                          <span style={{ fontSize: '12.5px', fontWeight: 900 }}>{p.label}</span>
                          <span style={{ fontSize: '10px', opacity: 0.78 }}>{p.sub}</span>
                        </button>
                      ))}
                    </div>
                  </div>

                  <div>
                    <div style={{ fontSize: '11px', color: '#8ea396', fontWeight: 800, marginBottom: '7px', letterSpacing: '0.08em' }}>
                      ПОГОДА И ВЕТЕР
                    </div>
                    <div style={{ display: 'flex', gap: '8px' }}>
                      {([
                        { id: 'rain' as WeatherMode, label: 'ДОЖДЬ', sub: 'Ливень' },
                        { id: 'ash_storm' as WeatherMode, label: 'ПЕПЕЛ', sub: 'Буря' },
                        { id: 'clear' as WeatherMode, label: 'ЯСНО', sub: 'Закат' }
                      ]).map((w) => (
                        <button
                          key={w.id}
                          type="button"
                          onClick={() => onWeatherChange(w.id)}
                          style={{
                            flex: 1,
                            minHeight: '46px',
                            padding: '5px 6px',
                            borderRadius: '8px',
                            border:
                              telemetry.weatherMode === w.id
                                ? '1.5px solid #ffb300'
                                : '1px solid rgba(145,168,154,0.32)',
                            background:
                              telemetry.weatherMode === w.id
                                ? 'rgba(255,179,0,0.2)'
                                : 'rgba(255,255,255,0.05)',
                            color: telemetry.weatherMode === w.id ? '#ffe082' : '#dce4df',
                            cursor: 'pointer',
                            display: 'flex',
                            flexDirection: 'column',
                            alignItems: 'center',
                            justifyContent: 'center',
                            gap: '2px'
                          }}
                        >
                          <span style={{ fontSize: '12px', fontWeight: 900 }}>{w.label}</span>
                          <span style={{ fontSize: '10px', opacity: 0.78 }}>{w.sub}</span>
                        </button>
                      ))}
                    </div>
                  </div>

                  <div
                    style={{
                      background: 'rgba(255, 255, 255, 0.04)',
                      border: '1px solid rgba(145, 168, 154, 0.18)',
                      borderRadius: '8px',
                      padding: '10px 12px',
                      fontSize: '11.5px',
                      color: '#b4c4ba',
                      lineHeight: 1.48
                    }}
                  >
                    <div style={{ fontSize: '10px', color: '#ffb300', fontWeight: 800, marginBottom: '4px' }}>
                      УПРАВЛЕНИЕ
                    </div>
                    <div>• Левый стик / WASD — езда техники</div>
                    <div>• Правая зона / мышь — башня и выстрел</div>
                    <div style={{ color: '#76ff03' }}>• Пулемёт ведёт огонь по зомби сам</div>
                  </div>

                  <button
                    type="button"
                    onClick={onTogglePause}
                    style={{
                      minHeight: '46px',
                      padding: '8px 14px',
                      borderRadius: '8px',
                      border: 'none',
                      background: '#ff6d00',
                      color: '#101418',
                      fontSize: '13.5px',
                      fontWeight: 900,
                      cursor: 'pointer'
                    }}
                  >
                    ВЕРНУТЬСЯ В БОЙ
                  </button>
                </div>

                <div>
                  <div style={{ fontSize: '11px', color: '#8ea396', fontWeight: 800, marginBottom: '7px', letterSpacing: '0.08em' }}>
                    ГРОМКОСТЬ И ЗВУКОВЫЕ ЭФФЕКТЫ
                  </div>
                  <AudioSliders
                    settings={audioSettings}
                    onToggleMute={onToggleMute}
                    onChangeVolumes={onAudioVolumesChange}
                    compact
                  />
                </div>
              </div>
            )}
          </div>
        </div>
      )}
    </div>
  );
});

const miniBtnStyle: React.CSSProperties = {
  width: '26px',
  height: '26px',
  borderRadius: '5px',
  border: '1px solid rgba(145, 168, 154, 0.35)',
  background: 'rgba(255,255,255,0.08)',
  color: '#dce4df',
  fontSize: '14px',
  fontWeight: 700,
  cursor: 'pointer'
};
