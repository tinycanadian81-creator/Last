import React, { useEffect, useState } from 'react';
import { AudioSettings, GameModeId, QualityPreset, WeatherMode } from '../core/types';
import { AudioSliders } from './AudioSliders';

interface MainMenuProps {
  selectedMode: GameModeId;
  quality: QualityPreset;
  weatherMode: WeatherMode;
  isMuted: boolean;
  audioSettings: AudioSettings;
  showDiagnostics: boolean;
  fps: number;
  onSelectMode: (mode: GameModeId) => void;
  onStartGame: () => void;
  onQualityChange: (preset: QualityPreset) => void;
  onWeatherChange: (mode: WeatherMode) => void;
  onToggleMute: () => void;
  onAudioVolumesChange: (partial: Partial<Omit<AudioSettings, 'muted'>>) => void;
  onToggleDiagnostics: () => void;
}

type MenuPanel = 'main' | 'missions' | 'settings';

export const MainMenu: React.FC<MainMenuProps> = React.memo(({
  selectedMode,
  quality,
  weatherMode,
  isMuted,
  audioSettings,
  showDiagnostics,
  fps,
  onSelectMode,
  onStartGame,
  onQualityChange,
  onWeatherChange,
  onToggleMute,
  onAudioVolumesChange,
  onToggleDiagnostics
}) => {
  const [panel, setPanel] = useState<MenuPanel>('main');
  const [viewport, setViewport] = useState<{ w: number; h: number }>({
    w: typeof window !== 'undefined' ? window.innerWidth : 960,
    h: typeof window !== 'undefined' ? window.innerHeight : 540
  });

  useEffect(() => {
    const onResize = (): void => {
      setViewport({ w: window.innerWidth, h: window.innerHeight });
    };
    window.addEventListener('resize', onResize);
    return () => window.removeEventListener('resize', onResize);
  }, []);

  const isCompactLandscape = viewport.h <= 480 && viewport.w >= 540;
  const isMission = selectedMode === 'mission_1';

  const handleChooseAndStart = (mode: GameModeId): void => {
    onSelectMode(mode);
    onStartGame();
  };

  return (
    <div
      style={{
        position: 'fixed',
        inset: 0,
        zIndex: 25,
        pointerEvents: 'none',
        display: 'flex',
        flexDirection: 'column',
        justifyContent: 'space-between',
        padding: isCompactLandscape
          ? 'max(8px, env(safe-area-inset-top)) max(14px, env(safe-area-inset-right)) max(8px, env(safe-area-inset-bottom)) max(14px, env(safe-area-inset-left))'
          : 'max(14px, env(safe-area-inset-top)) 18px max(14px, env(safe-area-inset-bottom)) 18px',
        background:
          panel === 'main'
            ? 'linear-gradient(90deg, rgba(10, 8, 8, 0.84) 0%, rgba(12, 10, 9, 0.42) 34%, rgba(0, 0, 0, 0.0) 68%)'
            : 'linear-gradient(90deg, rgba(10, 8, 8, 0.90) 0%, rgba(12, 10, 9, 0.72) 55%, rgba(10, 8, 8, 0.30) 100%)'
      }}
    >
      {/* Top Status Strip */}
      <div
        style={{
          display: 'flex',
          justifyContent: 'space-between',
          alignItems: 'center',
          gap: '8px',
          flexShrink: 0
        }}
      >
        <div
          style={{
            background: 'rgba(18, 13, 11, 0.82)',
            border: '1px solid rgba(255, 138, 61, 0.4)',
            borderRadius: '6px',
            padding: isCompactLandscape ? '4px 10px' : '6px 12px',
            color: '#ffd29d',
            fontSize: 'clamp(9.5px, 1.4vw, 11px)',
            fontWeight: 700,
            letterSpacing: '0.1em',
            whiteSpace: 'nowrap',
            overflow: 'hidden',
            textOverflow: 'ellipsis'
          }}
        >
          МИАСС · ПР. АВТОЗАВОДЦЕВ · ОЧАГ ЗАРАЖЕНИЯ
        </div>

        <div style={{ display: 'flex', gap: '6px', pointerEvents: 'auto', alignItems: 'center' }}>
          <div
            style={{
              background: 'rgba(18, 13, 11, 0.82)',
              border: '1px solid rgba(168, 152, 140, 0.28)',
              borderRadius: '6px',
              padding: isCompactLandscape ? '5px 8px' : '8px 10px',
              color: '#c4b8ae',
              fontSize: '11px',
              fontWeight: 700
            }}
          >
            {fps} FPS
          </div>
          <button
            type="button"
            onClick={onToggleDiagnostics}
            aria-label="Диагностика графики"
            style={{
              background: 'rgba(18, 13, 11, 0.84)',
              border: showDiagnostics
                ? '1px solid rgba(255, 179, 0, 0.75)'
                : '1px solid rgba(168, 152, 140, 0.3)',
              borderRadius: '6px',
              padding: isCompactLandscape ? '5px 10px' : '8px 12px',
              color: showDiagnostics ? '#ffb300' : '#ece4dd',
              fontSize: '11px',
              fontWeight: 700,
              cursor: 'pointer',
              minHeight: isCompactLandscape ? '34px' : '40px'
            }}
          >
            DIAG
          </button>
        </div>
      </div>

      {/* Center / Left Interactive Standard Menu */}
      <div
        style={{
          display: 'flex',
          alignItems: 'center',
          gap: '14px',
          flex: 1,
          minHeight: 0,
          margin: isCompactLandscape ? '4px 0' : '10px 0'
        }}
      >
        {panel === 'main' && (
          <div
            style={{
              pointerEvents: 'auto',
              width: isCompactLandscape ? 'min(265px, 100%)' : 'min(290px, 100%)',
              display: 'flex',
              flexDirection: 'column',
              gap: isCompactLandscape ? '7px' : '10px'
            }}
          >
            <div style={{ marginBottom: isCompactLandscape ? '2px' : '6px' }}>
              <div
                style={{
                  fontSize: isCompactLandscape ? '9.5px' : '11px',
                  fontWeight: 800,
                  letterSpacing: '0.2em',
                  color: '#ff8a3d',
                  textShadow: '0 2px 6px rgba(0,0,0,0.85)'
                }}
              >
                ZOMBIE APOCALYPSE
              </div>
              <h1
                style={{
                  margin: 0,
                  fontSize: isCompactLandscape ? '26px' : 'clamp(28px, 5vw, 38px)',
                  fontWeight: 900,
                  letterSpacing: '0.07em',
                  color: '#ffffff',
                  lineHeight: 1.02,
                  textShadow: '0 4px 14px rgba(0,0,0,0.9)'
                }}
              >
                LAST TANK
              </h1>
              <div
                style={{
                  marginTop: '5px',
                  display: 'inline-block',
                  background: 'rgba(20, 14, 12, 0.78)',
                  border: '1px solid rgba(255, 179, 0, 0.36)',
                  borderRadius: '5px',
                  padding: '3px 8px',
                  fontSize: '10px',
                  fontWeight: 800,
                  letterSpacing: '0.06em',
                  color: '#ffe082'
                }}
              >
                {isMission ? 'МИССИЯ 1: «ЭВАКУАЦИЯ...»' : 'СВОБОДНЫЙ БОЙ · M1A2 ABRAMS'}
              </div>
            </div>

            <button
              type="button"
              onClick={onStartGame}
              style={primaryButtonStyle(isCompactLandscape)}
            >
              ИГРАТЬ
            </button>

            <button
              type="button"
              onClick={() => setPanel('missions')}
              style={menuItemButtonStyle(isCompactLandscape)}
            >
              ВЫБОР МИССИИ
            </button>

            <button
              type="button"
              onClick={() => setPanel('settings')}
              style={menuItemButtonStyle(isCompactLandscape)}
            >
              НАСТРОЙКИ ({quality.toUpperCase()} · {isMuted ? 'ЗВУК ВЫКЛ' : 'ЗВУК ВКЛ'})
            </button>
          </div>
        )}

        {panel === 'missions' && (
          <div
            style={{
              pointerEvents: 'auto',
              width: isCompactLandscape ? 'min(620px, 100%)' : 'min(480px, 100%)',
              maxHeight: isCompactLandscape ? 'calc(100dvh - 58px)' : 'calc(100dvh - 104px)',
              overflowY: 'auto',
              background: 'rgba(15, 12, 11, 0.92)',
              border: '1px solid rgba(255, 145, 64, 0.45)',
              borderRadius: '10px',
              padding: isCompactLandscape ? '10px 14px' : '16px 18px',
              color: '#eee6df',
              boxShadow: '0 12px 32px rgba(0,0,0,0.65)'
            }}
          >
            <div
              style={{
                display: 'flex',
                justifyContent: 'space-between',
                alignItems: 'center',
                marginBottom: isCompactLandscape ? '8px' : '12px'
              }}
            >
              <div style={{ fontSize: '14px', fontWeight: 900, letterSpacing: '0.1em', color: '#ffb300' }}>
                ВЫБОР МИССИИ И РЕЖИМА
              </div>
              <button
                type="button"
                onClick={() => setPanel('main')}
                style={backButtonStyle(isCompactLandscape)}
              >
                НАЗАД
              </button>
            </div>

            <div
              style={{
                display: 'grid',
                gridTemplateColumns: isCompactLandscape ? '1fr 1fr' : '1fr',
                gap: isCompactLandscape ? '10px' : '10px'
              }}
            >
              {/* Mission 1 Card */}
              <div style={missionCardStyle(isMission, isCompactLandscape)}>
                <div>
                  <div style={{ fontSize: '10px', fontWeight: 800, color: '#ff8a3d', letterSpacing: '0.08em' }}>
                    СЮЖЕТНАЯ МИССИЯ 1
                  </div>
                  <div style={{ fontSize: '14px', fontWeight: 900, color: '#ffffff', marginTop: '2px' }}>
                    ЭВАКУАЦИЯ...
                  </div>
                  <div style={{ fontSize: '11px', color: '#bfb4aa', lineHeight: 1.38, marginTop: '5px' }}>
                    Старт с базы на БТР-80А с тактическим десантом. Зачистите посёлок для эвакуации жителей
                    на Урал-4320, отразите огромную орду Миасса, сразите АЛЬФА-МУТАНТА и возведите блокпост.
                  </div>
                </div>
                <div style={{ display: 'flex', gap: '8px', marginTop: '10px' }}>
                  <button
                    type="button"
                    onClick={() => onSelectMode('mission_1')}
                    style={secondarySmallBtn(isMission)}
                  >
                    {isMission ? 'ВЫБРАНО' : 'ВЫБРАТЬ'}
                  </button>
                  <button
                    type="button"
                    onClick={() => handleChooseAndStart('mission_1')}
                    style={startSmallBtn}
                  >
                    НАЧАТЬ
                  </button>
                </div>
              </div>

              {/* Free Patrol Card */}
              <div style={missionCardStyle(!isMission, isCompactLandscape)}>
                <div>
                  <div style={{ fontSize: '10px', fontWeight: 800, color: '#8bc34a', letterSpacing: '0.08em' }}>
                    СВОБОДНАЯ ОБОРОНА
                  </div>
                  <div style={{ fontSize: '14px', fontWeight: 900, color: '#ffffff', marginTop: '2px' }}>
                    МИАСС · АВТОЗАВОД
                  </div>
                  <div style={{ fontSize: '11px', color: '#bfb4aa', lineHeight: 1.38, marginTop: '5px' }}>
                    Танк M1A2 Abrams на проспекте Автозаводцев у ДК Автомобилестроителей и башен с часами.
                    Бесконечные волны заражённых, полное разрушение зданий и авто-пулемёт.
                  </div>
                </div>
                <div style={{ display: 'flex', gap: '8px', marginTop: '10px' }}>
                  <button
                    type="button"
                    onClick={() => onSelectMode('free_patrol')}
                    style={secondarySmallBtn(!isMission)}
                  >
                    {!isMission ? 'ВЫБРАНО' : 'ВЫБРАТЬ'}
                  </button>
                  <button
                    type="button"
                    onClick={() => handleChooseAndStart('free_patrol')}
                    style={startSmallBtn}
                  >
                    НАЧАТЬ
                  </button>
                </div>
              </div>
            </div>
          </div>
        )}

        {panel === 'settings' && (
          <div
            style={{
              pointerEvents: 'auto',
              width: 'min(780px, 95vw)',
              maxHeight: isCompactLandscape ? 'calc(100dvh - 54px)' : 'calc(100dvh - 96px)',
              overflowY: 'auto',
              background: 'rgba(14, 12, 11, 0.94)',
              border: '1.5px solid rgba(255, 145, 64, 0.5)',
              borderRadius: '12px',
              padding: isCompactLandscape ? '14px 18px' : '20px 24px',
              color: '#eee6df',
              boxShadow: '0 18px 46px rgba(0,0,0,0.72)'
            }}
          >
            <div
              style={{
                display: 'flex',
                justifyContent: 'space-between',
                alignItems: 'center',
                marginBottom: isCompactLandscape ? '12px' : '16px',
                borderBottom: '1px solid rgba(168, 152, 140, 0.2)',
                paddingBottom: '10px',
                gap: '12px'
              }}
            >
              <div>
                <div style={{ fontSize: '16px', fontWeight: 900, letterSpacing: '0.09em', color: '#ffb300' }}>
                  НАСТРОЙКИ ИГРЫ
                </div>
                <div style={{ fontSize: '11px', color: '#bfb4aa', marginTop: '2px' }}>
                  Графика, звук двигателя БТР, зомби, эмбиент и управление
                </div>
              </div>
              <button
                type="button"
                onClick={() => setPanel('main')}
                style={{
                  minHeight: '44px',
                  padding: '8px 18px',
                  borderRadius: '8px',
                  border: '1px solid rgba(168, 152, 140, 0.4)',
                  background: 'rgba(255, 255, 255, 0.08)',
                  color: '#ffffff',
                  fontSize: '12.5px',
                  fontWeight: 800,
                  cursor: 'pointer'
                }}
              >
                НАЗАД
              </button>
            </div>

            <div
              style={{
                display: 'grid',
                gridTemplateColumns: 'repeat(auto-fit, minmax(260px, 1fr))',
                gap: isCompactLandscape ? '14px' : '20px',
                alignItems: 'start'
              }}
            >
              {/* Left Column: Graphics Quality & Controls */}
              <div style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
                <div>
                  <div style={{ fontSize: '11px', fontWeight: 800, color: '#bfb4aa', letterSpacing: '0.08em', marginBottom: '7px' }}>
                    КАЧЕСТВО ГРАФИКИ И ОРДЫ
                  </div>
                  <div style={{ display: 'flex', gap: '8px' }}>
                    {([
                      { id: 'low' as QualityPreset, label: 'LOW', sub: 'Макс FPS' },
                      { id: 'medium' as QualityPreset, label: 'MEDIUM', sub: 'Баланс' },
                      { id: 'high' as QualityPreset, label: 'HIGH', sub: 'Детали' }
                    ]).map((p) => {
                      const active = quality === p.id;
                      return (
                        <button
                          key={p.id}
                          type="button"
                          onClick={() => onQualityChange(p.id)}
                          style={{
                            flex: 1,
                            minHeight: '50px',
                            padding: '6px 8px',
                            borderRadius: '8px',
                            border: active
                              ? '1.5px solid #76ff03'
                              : '1px solid rgba(168, 152, 140, 0.3)',
                            background: active ? 'rgba(118, 255, 3, 0.16)' : 'rgba(255, 255, 255, 0.05)',
                            color: active ? '#b9ff66' : '#eee6df',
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
                      );
                    })}
                  </div>
                </div>

                <div>
                  <div style={{ fontSize: '11px', fontWeight: 800, color: '#bfb4aa', letterSpacing: '0.08em', marginBottom: '7px' }}>
                    ПОГОДА И ВЕТЕР
                  </div>
                  <div style={{ display: 'flex', gap: '8px' }}>
                    {([
                      { id: 'rain' as WeatherMode, label: 'ДОЖДЬ', sub: 'Ливень' },
                      { id: 'ash_storm' as WeatherMode, label: 'ПЕПЕЛ', sub: 'Буря' },
                      { id: 'clear' as WeatherMode, label: 'ЯСНО', sub: 'Закат' }
                    ]).map((w) => {
                      const active = weatherMode === w.id;
                      return (
                        <button
                          key={w.id}
                          type="button"
                          onClick={() => onWeatherChange(w.id)}
                          style={{
                            flex: 1,
                            minHeight: '48px',
                            padding: '5px 8px',
                            borderRadius: '8px',
                            border: active
                              ? '1.5px solid #ffb300'
                              : '1px solid rgba(168, 152, 140, 0.3)',
                            background: active ? 'rgba(255, 179, 0, 0.18)' : 'rgba(255, 255, 255, 0.05)',
                            color: active ? '#ffe082' : '#eee6df',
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
                      );
                    })}
                  </div>
                </div>

                <div
                  style={{
                    background: 'rgba(255, 255, 255, 0.04)',
                    border: '1px solid rgba(168, 152, 140, 0.2)',
                    borderRadius: '8px',
                    padding: '10px 12px',
                    fontSize: '12px',
                    color: '#d4cbc3',
                    lineHeight: 1.5
                  }}
                >
                  <div style={{ fontSize: '10.5px', fontWeight: 800, color: '#ffb300', marginBottom: '4px' }}>
                    УПРАВЛЕНИЕ В БОЮ
                  </div>
                  <div>• Движение: левый стик или клавиши W / A / S / D</div>
                  <div>• Башня и огонь: правый экран или мышь + ЛКМ / Пробел</div>
                  <div style={{ color: '#9ef01a', marginTop: '3px' }}>
                    • Авто-пулемёт БТР-80А и танка сам ведёт огонь по зомби
                  </div>
                </div>
              </div>

              {/* Right Column: Full Audio Mixer */}
              <div>
                <div style={{ fontSize: '11px', fontWeight: 800, color: '#bfb4aa', letterSpacing: '0.08em', marginBottom: '7px' }}>
                  АУДИОСОПРОВОЖДЕНИЕ
                </div>
                <AudioSliders
                  settings={audioSettings}
                  onToggleMute={onToggleMute}
                  onChangeVolumes={onAudioVolumesChange}
                  compact={isCompactLandscape}
                />
              </div>
            </div>
          </div>
        )}
      </div>

      {/* Bottom Caption */}
      {!isCompactLandscape && (
        <div
          style={{
            fontSize: '11px',
            color: 'rgba(235, 224, 214, 0.72)',
            letterSpacing: '0.05em',
            textShadow: '0 1px 4px rgba(0,0,0,0.85)',
            flexShrink: 0
          }}
        >
          Горящий Миасс · Автозавод УРАЛ · БТР-80А · Урал-4320 · Вертолёт Ми-8
        </div>
      )}
    </div>
  );
});

const primaryButtonStyle = (compact: boolean): React.CSSProperties => ({
  width: '100%',
  minHeight: compact ? '44px' : '50px',
  padding: compact ? '10px 16px' : '12px 18px',
  borderRadius: '7px',
  border: '1px solid rgba(255, 213, 79, 0.7)',
  background: 'linear-gradient(135deg, #ff6d00 0%, #d84315 100%)',
  color: '#ffffff',
  fontSize: compact ? '14px' : '15px',
  fontWeight: 900,
  letterSpacing: '0.14em',
  textAlign: 'left',
  cursor: 'pointer',
  boxShadow: '0 6px 20px rgba(255, 87, 34, 0.4)'
});

const menuItemButtonStyle = (compact: boolean): React.CSSProperties => ({
  width: '100%',
  minHeight: compact ? '40px' : '46px',
  padding: compact ? '8px 14px' : '10px 16px',
  borderRadius: '7px',
  border: '1px solid rgba(255, 179, 0, 0.32)',
  background: 'rgba(20, 15, 13, 0.84)',
  color: '#f2e8df',
  fontSize: compact ? '12px' : '13px',
  fontWeight: 800,
  letterSpacing: '0.08em',
  textAlign: 'left',
  cursor: 'pointer'
});

const backButtonStyle = (compact: boolean): React.CSSProperties => ({
  minHeight: compact ? '34px' : '38px',
  padding: '6px 12px',
  borderRadius: '6px',
  border: '1px solid rgba(168, 152, 140, 0.35)',
  background: 'rgba(255, 255, 255, 0.08)',
  color: '#eee6df',
  fontSize: '11px',
  fontWeight: 800,
  cursor: 'pointer'
});

const missionCardStyle = (active: boolean, compact: boolean): React.CSSProperties => ({
  display: 'flex',
  flexDirection: 'column',
  justifyContent: 'space-between',
  padding: compact ? '10px' : '12px',
  borderRadius: '8px',
  border: active ? '1.5px solid #ffb300' : '1px solid rgba(168, 152, 140, 0.25)',
  background: active ? 'rgba(255, 145, 0, 0.12)' : 'rgba(255, 255, 255, 0.04)'
});

const secondarySmallBtn = (active: boolean): React.CSSProperties => ({
  flex: 1,
  minHeight: '38px',
  borderRadius: '6px',
  border: active ? '1px solid #ffb300' : '1px solid rgba(168, 152, 140, 0.35)',
  background: active ? 'rgba(255, 179, 0, 0.2)' : 'rgba(255, 255, 255, 0.06)',
  color: active ? '#ffe082' : '#eee6df',
  fontSize: '11px',
  fontWeight: 800,
  cursor: 'pointer'
});

const startSmallBtn: React.CSSProperties = {
  flex: 1,
  minHeight: '38px',
  borderRadius: '6px',
  border: '1px solid rgba(255, 213, 79, 0.6)',
  background: 'linear-gradient(135deg, #ff6d00 0%, #d84315 100%)',
  color: '#ffffff',
  fontSize: '11px',
  fontWeight: 900,
  letterSpacing: '0.08em',
  cursor: 'pointer'
};
