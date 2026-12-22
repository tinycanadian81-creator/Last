import React, { useEffect, useState } from 'react';

interface CommanderBriefingModalProps {
  onConfirm: () => void;
}

const BRIEFING_STEPS = [
  'Выехать с военной базы на БТР-80А (30мм 2А72) с отделением пехоты',
  'Проехать по длинному шоссе и прикрыть эвакуацию посёлка на Урал-4320',
  'Отразить орду до 1000 зомби, АЛЬФА-МУТАНТА и спасти руководство завода УРАЛ',
  'Развернуть блокпост и встретить колонну КамАЗа и командирского «Тигра» с антеннами'
];

export const CommanderBriefingModal: React.FC<CommanderBriefingModalProps> = React.memo(
  ({ onConfirm }) => {
    const [mouthOpen, setMouthOpen] = useState(true);
    const [eyeBlink, setEyeBlink] = useState(false);
    const [waveTick, setWaveTick] = useState(0);

    useEffect(() => {
      const talkInterval = window.setInterval(() => {
        setMouthOpen((prev) => !prev);
        setWaveTick((prev) => (prev + 1) % 100);
      }, 165);

      const blinkInterval = window.setInterval(() => {
        setEyeBlink(true);
        window.setTimeout(() => setEyeBlink(false), 140);
      }, 3100);

      return () => {
        window.clearInterval(talkInterval);
        window.clearInterval(blinkInterval);
      };
    }, []);

    const barHeights = [6, 12, 9, 15, 7, 13, 8, 14, 10, 6];

    return (
      <div
        style={{
          position: 'fixed',
          inset: 0,
          background: 'rgba(6, 10, 8, 0.82)',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          overflowY: 'auto',
          padding:
            'max(10px, env(safe-area-inset-top)) max(14px, env(safe-area-inset-right)) max(10px, env(safe-area-inset-bottom)) max(14px, env(safe-area-inset-left))',
          pointerEvents: 'auto',
          zIndex: 35
        }}
      >
        <div
          style={{
            width: 'min(740px, 96vw)',
            maxHeight: 'calc(100dvh - 20px)',
            overflowY: 'auto',
            margin: 'auto',
            background: 'linear-gradient(155deg, rgba(16, 23, 19, 0.96) 0%, rgba(10, 14, 17, 0.97) 100%)',
            border: '1.5px solid rgba(118, 255, 3, 0.5)',
            borderRadius: '12px',
            boxShadow: '0 18px 46px rgba(0, 0, 0, 0.72)',
            padding: 'clamp(12px, 2.4dvh, 20px) clamp(14px, 2.4vw, 22px)',
            color: '#e2ebe5',
            display: 'grid',
            gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))',
            gap: 'clamp(12px, 2vw, 20px)',
            alignItems: 'center'
          }}
        >
          {/* Left: Animated Tactical Base Commander Portrait */}
          <div
            style={{
              display: 'flex',
              flexDirection: 'column',
              alignItems: 'center',
              background: 'rgba(255, 255, 255, 0.03)',
              border: '1px solid rgba(145, 168, 154, 0.25)',
              borderRadius: '10px',
              padding: '10px 12px',
              gap: '8px'
            }}
          >
            <div
              style={{
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'space-between',
                width: '100%',
                fontSize: '9.5px',
                fontWeight: 800,
                letterSpacing: '0.09em',
                color: '#76ff03'
              }}
            >
              <span>ШТАБ-1 // СВЯЗЬ</span>
              <span style={{ color: '#ffb300' }}>● В ЭФИРЕ</span>
            </div>

            {/* Animated Officer Portrait SVG */}
            <div
              style={{
                width: 'clamp(104px, 24dvh, 144px)',
                height: 'clamp(104px, 24dvh, 144px)',
                borderRadius: '10px',
                background: 'radial-gradient(circle at 50% 35%, #2a392c 0%, #131915 100%)',
                border: '1px solid rgba(118, 255, 3, 0.35)',
                position: 'relative',
                overflow: 'hidden',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center'
              }}
            >
              <svg viewBox="0 0 120 120" width="100%" height="100%" aria-label="Командир военной базы">
                {/* Subtle tactical grid background */}
                <line x1="0" y1="30" x2="120" y2="30" stroke="rgba(118,255,3,0.08)" strokeWidth="1" />
                <line x1="0" y1="60" x2="120" y2="60" stroke="rgba(118,255,3,0.08)" strokeWidth="1" />
                <line x1="0" y1="90" x2="120" y2="90" stroke="rgba(118,255,3,0.08)" strokeWidth="1" />
                <line x1="60" y1="0" x2="60" y2="120" stroke="rgba(118,255,3,0.08)" strokeWidth="1" />

                {/* Officer shoulders & uniform */}
                <path d="M16 120 L24 88 L46 80 L74 80 L96 88 L104 120 Z" fill="#465433" />
                <path d="M46 80 L60 98 L74 80 Z" fill="#2d3621" />
                {/* Gold shoulder boards (погоны) */}
                <rect x="23" y="83" width="17" height="7" rx="1.5" fill="#7d6422" stroke="#d4af37" strokeWidth="1.2" transform="rotate(-14 31 86)" />
                <rect x="80" y="83" width="17" height="7" rx="1.5" fill="#7d6422" stroke="#d4af37" strokeWidth="1.2" transform="rotate(14 88 86)" />
                <circle cx="31" cy="86" r="1.5" fill="#ffd54f" />
                <circle cx="88" cy="86" r="1.5" fill="#ffd54f" />

                {/* Neck & head */}
                <rect x="51" y="70" width="18" height="14" rx="4" fill="#c99b7a" />
                <rect x="39" y="34" width="42" height="42" rx="13" fill="#d9ab8a" />
                {/* Ears */}
                <rect x="35" y="48" width="5" height="12" rx="2.5" fill="#c39270" />
                <rect x="80" y="48" width="5" height="12" rx="2.5" fill="#c39270" />

                {/* Radio headset & boom mic */}
                <path d="M35 47 Q35 24 60 24 Q85 24 85 47" fill="none" stroke="#22272b" strokeWidth="3.5" />
                <rect x="32" y="45" width="7" height="15" rx="3" fill="#282d32" />
                <path d="M36 58 Q40 69 55 68" fill="none" stroke="#1e2226" strokeWidth="2.4" />
                <circle cx="56" cy="68" r="2.6" fill="#424a52" />

                {/* Officer peaked cap (фуражка) */}
                <path d="M32 34 L40 16 L80 16 L88 34 Z" fill="#4f5f38" />
                <rect x="35" y="32" width="50" height="7" rx="2" fill="#2b3321" />
                <path d="M37 38 Q60 44 83 38 L78 42 Q60 46 42 42 Z" fill="#17191b" />
                {/* Gold cockade emblem */}
                <ellipse cx="60" cy="24" rx="5.5" ry="4.5" fill="#d4af37" />
                <circle cx="60" cy="24" r="2.2" fill="#b71c1c" />

                {/* Eyebrows & Animated Eyes */}
                <rect x="45" y="45" width="10" height="2.6" rx="1" fill="#4b3b2c" />
                <rect x="65" y="45" width="10" height="2.6" rx="1" fill="#4b3b2c" />
                {eyeBlink ? (
                  <>
                    <line x1="46" y1="51" x2="54" y2="51" stroke="#261e18" strokeWidth="2.2" />
                    <line x1="66" y1="51" x2="74" y2="51" stroke="#261e18" strokeWidth="2.2" />
                  </>
                ) : (
                  <>
                    <circle cx="50" cy="51" r="2.6" fill="#1d2226" />
                    <circle cx="70" cy="51" r="2.6" fill="#1d2226" />
                    <circle cx="50.8" cy="50.2" r="0.8" fill="#ffffff" />
                    <circle cx="70.8" cy="50.2" r="0.8" fill="#ffffff" />
                  </>
                )}

                {/* Nose & Mustache */}
                <path d="M60 51 L58 59 L62 59" fill="none" stroke="#b78462" strokeWidth="1.8" strokeLinecap="round" />
                <path d="M51 62 Q60 59 69 62" fill="none" stroke="#5c4838" strokeWidth="2.5" strokeLinecap="round" />

                {/* Animated Talking Mouth */}
                <rect
                  x="53"
                  y={mouthOpen ? 65.5 : 66.8}
                  width="14"
                  height={mouthOpen ? 4.4 : 1.8}
                  rx="2"
                  fill="#401a1a"
                />
              </svg>
            </div>

            <div style={{ textAlign: 'center' }}>
              <div style={{ fontSize: '12px', fontWeight: 900, color: '#ffffff', letterSpacing: '0.04em' }}>
                ПОЛКОВНИК ГРОМОВ
              </div>
              <div style={{ fontSize: '10px', color: '#8ea396' }}>Командир западной базы</div>
            </div>

            {/* Live Audio Equalizer Bars */}
            <div style={{ display: 'flex', alignItems: 'center', gap: '3px', height: '16px' }}>
              {barHeights.map((baseH, idx) => {
                const mod = ((waveTick + idx * 3) % 5) * 2;
                const h = Math.max(4, Math.min(16, baseH - mod + (mouthOpen ? 3 : -2)));
                return (
                  <span
                    key={idx}
                    style={{
                      width: '4px',
                      height: `${h}px`,
                      borderRadius: '2px',
                      background: idx % 2 === 0 ? '#76ff03' : '#ffb300',
                      transition: 'height 0.12s ease'
                    }}
                  />
                );
              })}
            </div>
          </div>

          {/* Right: Mission Objective & Action Button */}
          <div style={{ display: 'flex', flexDirection: 'column', gap: '9px' }}>
            <div>
              <div
                style={{
                  fontSize: '10px',
                  fontWeight: 800,
                  letterSpacing: '0.14em',
                  color: '#ffb300',
                  marginBottom: '2px'
                }}
              >
                БОЕВОЙ ПРИКАЗ · МИССИЯ 1
              </div>
              <div
                style={{
                  fontSize: 'clamp(16px, 2.5vw, 22px)',
                  fontWeight: 900,
                  color: '#ffffff',
                  letterSpacing: '0.03em'
                }}
              >
                ОПЕРАЦИЯ «ЭВАКУАЦИЯ...»
              </div>
            </div>

            <div
              style={{
                background: 'rgba(118, 255, 3, 0.08)',
                borderLeft: '3px solid #76ff03',
                borderRadius: '0 6px 6px 0',
                padding: '7px 10px',
                fontSize: 'clamp(11px, 1.35vw, 12.5px)',
                color: '#d8e8dc',
                lineHeight: 1.4
              }}
            >
              «Боец, связь с Миассом прервалась! Выводи БТР-80А с пехотой на трассу, зачисти большой посёлок для эвакуации жителей на Урале, затем прорывайся в центр Миасса!»
            </div>

            <div style={{ display: 'flex', flexDirection: 'column', gap: '4px' }}>
              <div style={{ fontSize: '10px', fontWeight: 800, letterSpacing: '0.08em', color: '#8ea396' }}>
                ЦЕЛИ ЗАДАНИЯ:
              </div>
              {BRIEFING_STEPS.map((step, i) => (
                <div
                  key={i}
                  style={{
                    display: 'flex',
                    alignItems: 'center',
                    gap: '8px',
                    fontSize: 'clamp(10.5px, 1.25vw, 12px)',
                    color: '#e2ebe5'
                  }}
                >
                  <span
                    style={{
                      width: '18px',
                      height: '18px',
                      borderRadius: '4px',
                      background: 'rgba(255, 179, 0, 0.2)',
                      border: '1px solid rgba(255, 179, 0, 0.6)',
                      color: '#ffd54f',
                      fontSize: '10px',
                      fontWeight: 900,
                      display: 'inline-flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                      flexShrink: 0
                    }}
                  >
                    {i + 1}
                  </span>
                  <span>{step}</span>
                </div>
              ))}
            </div>

            <button
              type="button"
              onClick={onConfirm}
              aria-label="Подтвердить приказ и начать выезд с базы"
              style={{
                marginTop: '4px',
                minHeight: '48px',
                width: '100%',
                borderRadius: '8px',
                border: '1.5px solid #b9ff66',
                background: 'linear-gradient(135deg, #2e7d32 0%, #558b2f 100%)',
                color: '#ffffff',
                fontSize: 'clamp(13px, 1.6vw, 15px)',
                fontWeight: 900,
                letterSpacing: '0.08em',
                cursor: 'pointer',
                boxShadow: '0 6px 20px rgba(85, 139, 47, 0.45)'
              }}
            >
              ПРИНЯТО · ВЫЕЗД С БАЗЫ
            </button>
          </div>
        </div>
      </div>
    );
  }
);
