import React, { useRef, useState } from 'react';
import { VehicleType } from '../core/types';

interface TouchControlsProps {
  disabled: boolean;
  vehicleType: VehicleType;
  ammo: number;
  maxAmmo: number;
  isReloading: boolean;
  reloadProgress: number;
  onJoystickChange: (x: number, y: number, active: boolean) => void;
  onTurretAimDelta: (deltaYawRad: number, deltaRangeMeters: number) => void;
  onTurretRotateHold: (dir: -1 | 0 | 1) => void;
  onFirePress: () => void;
  onMgFireChange: (held: boolean) => void;
}

export const TouchControls: React.FC<TouchControlsProps> = React.memo(({
  disabled,
  vehicleType,
  ammo,
  maxAmmo,
  isReloading,
  reloadProgress,
  onJoystickChange,
  onTurretAimDelta,
  onTurretRotateHold,
  onFirePress,
  onMgFireChange
}) => {
  const [knobOffset, setKnobOffset] = useState<{ x: number; y: number }>({ x: 0, y: 0 });
  const [turretActive, setTurretActive] = useState(false);
  const [turretBtnDir, setTurretBtnDir] = useState<-1 | 0 | 1>(0);
  const [firePressed, setFirePressed] = useState(false);
  const [mgPressed, setMgPressed] = useState(false);

  const joyTouchIdRef = useRef<number | null>(null);
  const turretTouchIdRef = useRef<number | null>(null);
  const turretLastXRef = useRef<number>(0);
  const turretLastYRef = useRef<number>(0);
  const lastTouchFireMsRef = useRef<number>(0);
  const rotateBtnPointerIdRef = useRef<number | null>(null);
  const mgPointerIdRef = useRef<number | null>(null);

  if (disabled) return null;

  const updateJoystickFromTouch = (touch: React.Touch, target: HTMLDivElement): void => {
    const rect = target.getBoundingClientRect();
    const maxRadius = Math.max(24, rect.width * 0.36);
    const cx = rect.left + rect.width * 0.5;
    const cy = rect.top + rect.height * 0.5;
    let dx = touch.clientX - cx;
    let dy = touch.clientY - cy;
    const dist = Math.hypot(dx, dy);
    if (dist > maxRadius && dist > 0.001) {
      dx = (dx / dist) * maxRadius;
      dy = (dy / dist) * maxRadius;
    }
    setKnobOffset({ x: dx, y: dy });
    onJoystickChange(dx / maxRadius, dy / maxRadius, true);
  };

  const handleJoyStart = (e: React.TouchEvent<HTMLDivElement>): void => {
    if (joyTouchIdRef.current !== null) return;
    const touch = e.changedTouches[0];
    if (!touch) return;
    joyTouchIdRef.current = touch.identifier;
    updateJoystickFromTouch(touch, e.currentTarget);
  };

  const handleJoyMove = (e: React.TouchEvent<HTMLDivElement>): void => {
    if (joyTouchIdRef.current === null) return;
    for (let i = 0; i < e.changedTouches.length; i++) {
      const t = e.changedTouches[i];
      if (t.identifier === joyTouchIdRef.current) {
        updateJoystickFromTouch(t, e.currentTarget);
        break;
      }
    }
  };

  const handleJoyEnd = (e: React.TouchEvent<HTMLDivElement>): void => {
    if (joyTouchIdRef.current === null) return;
    for (let i = 0; i < e.changedTouches.length; i++) {
      if (e.changedTouches[i].identifier === joyTouchIdRef.current) {
        joyTouchIdRef.current = null;
        setKnobOffset({ x: 0, y: 0 });
        onJoystickChange(0, 0, false);
        break;
      }
    }
  };

  const handleTurretStart = (e: React.TouchEvent<HTMLDivElement>): void => {
    if (turretTouchIdRef.current !== null) return;
    const touch = e.changedTouches[0];
    if (!touch) return;
    turretTouchIdRef.current = touch.identifier;
    turretLastXRef.current = touch.clientX;
    turretLastYRef.current = touch.clientY;
    setTurretActive(true);
  };

  const handleTurretMove = (e: React.TouchEvent<HTMLDivElement>): void => {
    if (turretTouchIdRef.current === null) return;
    for (let i = 0; i < e.changedTouches.length; i++) {
      const t = e.changedTouches[i];
      if (t.identifier === turretTouchIdRef.current) {
        const dx = t.clientX - turretLastXRef.current;
        const dy = t.clientY - turretLastYRef.current;
        turretLastXRef.current = t.clientX;
        turretLastYRef.current = t.clientY;
        onTurretAimDelta(-dx * 0.011, -dy * 0.09);
        break;
      }
    }
  };

  const handleTurretEnd = (e: React.TouchEvent<HTMLDivElement>): void => {
    if (turretTouchIdRef.current === null) return;
    for (let i = 0; i < e.changedTouches.length; i++) {
      if (e.changedTouches[i].identifier === turretTouchIdRef.current) {
        turretTouchIdRef.current = null;
        setTurretActive(false);
        break;
      }
    }
  };

  const startRotateHold = (dir: -1 | 1, e: React.PointerEvent<HTMLButtonElement>): void => {
    e.stopPropagation();
    rotateBtnPointerIdRef.current = e.pointerId;
    try {
      e.currentTarget.setPointerCapture(e.pointerId);
    } catch {
      // ignore if capture unsupported
    }
    setTurretBtnDir(dir);
    onTurretRotateHold(dir);
  };

  const stopRotateHold = (e: React.PointerEvent<HTMLButtonElement>): void => {
    e.stopPropagation();
    if (rotateBtnPointerIdRef.current !== null && e.pointerId !== rotateBtnPointerIdRef.current) {
      return;
    }
    rotateBtnPointerIdRef.current = null;
    setTurretBtnDir(0);
    onTurretRotateHold(0);
  };

  const canFire = ammo > 0 && !isReloading;

  const handleFireTouchStart = (e: React.TouchEvent<HTMLButtonElement>): void => {
    e.stopPropagation();
    lastTouchFireMsRef.current = performance.now();
    setFirePressed(true);
    onFirePress();
  };

  const handleFireTouchEnd = (e: React.TouchEvent<HTMLButtonElement>): void => {
    e.stopPropagation();
    setFirePressed(false);
  };

  const startMgHold = (e: React.PointerEvent<HTMLButtonElement>): void => {
    e.stopPropagation();
    mgPointerIdRef.current = e.pointerId;
    try {
      e.currentTarget.setPointerCapture(e.pointerId);
    } catch {
      // ignore if capture unsupported
    }
    setMgPressed(true);
    onMgFireChange(true);
  };

  const stopMgHold = (e: React.PointerEvent<HTMLButtonElement>): void => {
    e.stopPropagation();
    if (mgPointerIdRef.current !== null && e.pointerId !== mgPointerIdRef.current) {
      return;
    }
    mgPointerIdRef.current = null;
    setMgPressed(false);
    onMgFireChange(false);
  };

  const mainGunShort = vehicleType === 'btr80' ? '2А72' : 'FIRE';

  return (
    <div
      style={{
        position: 'fixed',
        inset: 0,
        pointerEvents: 'none',
        zIndex: 15
      }}
    >
      {/* Left Virtual Joystick (Hull Drive & Steer) */}
      <div
        onTouchStart={handleJoyStart}
        onTouchMove={handleJoyMove}
        onTouchEnd={handleJoyEnd}
        onTouchCancel={handleJoyEnd}
        aria-label="Джойстик управления техникой"
        style={{
          position: 'fixed',
          left: 'max(12px, env(safe-area-inset-left))',
          bottom: 'max(10px, env(safe-area-inset-bottom))',
          width: 'clamp(86px, 27dvh, 122px)',
          height: 'clamp(86px, 27dvh, 122px)',
          borderRadius: '50%',
          background: 'rgba(11, 15, 19, 0.56)',
          border: '1.5px solid rgba(145, 168, 154, 0.38)',
          pointerEvents: 'auto',
          touchAction: 'none',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center'
        }}
      >
        <div
          style={{
            width: 'clamp(34px, 10.5dvh, 48px)',
            height: 'clamp(34px, 10.5dvh, 48px)',
            borderRadius: '50%',
            background: 'rgba(255, 109, 0, 0.84)',
            border: '2px solid #ffb300',
            transform: `translate(${knobOffset.x}px, ${knobOffset.y}px)`
          }}
        />
      </div>

      {/* Right Control Cluster: Aim Pad + Compact Weapon/Turret Row directly above it (safe on 965x340!) */}
      <div
        style={{
          position: 'fixed',
          right: 'max(12px, env(safe-area-inset-right))',
          bottom: 'max(10px, env(safe-area-inset-bottom))',
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'flex-end',
          gap: 'clamp(6px, 1.8dvh, 10px)',
          pointerEvents: 'none'
        }}
      >
        {/* Row above aim pad: Turret Rotate L/R + MG Hold + Primary FIRE */}
        <div
          style={{
            display: 'flex',
            alignItems: 'flex-end',
            gap: 'clamp(5px, 1.2vw, 9px)',
            pointerEvents: 'auto'
          }}
        >
          <button
            type="button"
            onPointerDown={(e) => startRotateHold(1, e)}
            onPointerUp={stopRotateHold}
            onPointerCancel={stopRotateHold}
            onMouseDown={(e) => e.stopPropagation()}
            aria-label="Повернуть башню влево"
            style={turretRotateBtnStyle(turretBtnDir === 1)}
          >
            ↺
          </button>
          <button
            type="button"
            onPointerDown={(e) => startRotateHold(-1, e)}
            onPointerUp={stopRotateHold}
            onPointerCancel={stopRotateHold}
            onMouseDown={(e) => e.stopPropagation()}
            aria-label="Повернуть башню вправо"
            style={turretRotateBtnStyle(turretBtnDir === -1)}
          >
            ↻
          </button>

          {/* Manual MG Override Button (Auto-MG always fires automatically!) */}
          <button
            type="button"
            onPointerDown={startMgHold}
            onPointerUp={stopMgHold}
            onPointerCancel={stopMgHold}
            onMouseDown={(e) => e.stopPropagation()}
            aria-label="Ручной огонь пулемёта"
            style={{
              width: 'clamp(46px, 14dvh, 62px)',
              height: 'clamp(46px, 14dvh, 62px)',
              borderRadius: '50%',
              border: mgPressed ? '2px solid #fff59d' : '1.6px solid rgba(255, 224, 130, 0.72)',
              background: mgPressed ? 'rgba(255, 193, 7, 0.92)' : 'rgba(32, 28, 16, 0.86)',
              boxShadow: mgPressed ? '0 0 14px rgba(255, 238, 88, 0.55)' : 'none',
              color: mgPressed ? '#14120a' : '#ffe082',
              fontWeight: 800,
              fontSize: 'clamp(9.5px, 2.8dvh, 11.5px)',
              letterSpacing: '0.05em',
              touchAction: 'none',
              userSelect: 'none',
              cursor: 'pointer',
              display: 'flex',
              flexDirection: 'column',
              alignItems: 'center',
              justifyContent: 'center',
              transform: mgPressed ? 'scale(0.93)' : 'scale(1)',
              transition: 'transform 0.06s ease'
            }}
          >
            <span>ПКТ</span>
            <span style={{ fontSize: '8px', opacity: 0.86 }}>АВТО</span>
          </button>

          {/* Primary FIRE Button */}
          <button
            type="button"
            onTouchStart={handleFireTouchStart}
            onTouchEnd={handleFireTouchEnd}
            onTouchCancel={handleFireTouchEnd}
            onMouseDown={(e) => e.stopPropagation()}
            onClick={(e) => {
              e.stopPropagation();
              if (performance.now() - lastTouchFireMsRef.current < 600) return;
              onFirePress();
            }}
            aria-label="Выстрел из основного орудия"
            style={{
              width: 'clamp(56px, 17dvh, 78px)',
              height: 'clamp(56px, 17dvh, 78px)',
              borderRadius: '50%',
              border: ammo <= 0
                ? '2px solid rgba(255, 59, 48, 0.7)'
                : isReloading
                ? '2px solid rgba(255, 179, 0, 0.7)'
                : '2.5px solid #ffb300',
              background: ammo <= 0
                ? 'rgba(60, 18, 18, 0.82)'
                : isReloading
                ? 'rgba(22, 26, 30, 0.86)'
                : firePressed
                ? 'rgba(255, 87, 34, 0.96)'
                : 'rgba(216, 67, 21, 0.88)',
              boxShadow: canFire ? '0 0 16px rgba(255, 109, 0, 0.45)' : 'none',
              color: '#ffffff',
              fontWeight: 800,
              fontSize: 'clamp(10.5px, 3dvh, 13px)',
              letterSpacing: '0.06em',
              touchAction: 'none',
              cursor: 'pointer',
              display: 'flex',
              flexDirection: 'column',
              alignItems: 'center',
              justifyContent: 'center',
              transform: firePressed ? 'scale(0.94)' : 'scale(1)',
              transition: 'transform 0.08s ease'
            }}
          >
            <span>{ammo <= 0 ? 'ПУСТО' : isReloading ? 'ЗАРЯД' : mainGunShort}</span>
            <span style={{ fontSize: '9px', opacity: 0.88, marginTop: '1px' }}>
              {isReloading ? `${Math.round(reloadProgress * 100)}%` : `${ammo}/${maxAmmo}`}
            </span>
          </button>
        </div>

        {/* Right Multi-Touch Aim Pad */}
        <div
          onTouchStart={handleTurretStart}
          onTouchMove={handleTurretMove}
          onTouchEnd={handleTurretEnd}
          onTouchCancel={handleTurretEnd}
          aria-label="Область прицеливания башни"
          style={{
            width: 'clamp(180px, 26vw, 240px)',
            height: 'clamp(56px, 18dvh, 96px)',
            borderRadius: '12px',
            background: turretActive ? 'rgba(118, 255, 3, 0.1)' : 'rgba(11, 15, 19, 0.36)',
            border: turretActive ? '1px solid rgba(118, 255, 3, 0.5)' : '1px dashed rgba(145, 168, 154, 0.3)',
            pointerEvents: 'auto',
            touchAction: 'none',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            color: 'rgba(220, 228, 223, 0.74)',
            fontSize: 'clamp(9.5px, 2.5dvh, 11px)',
            letterSpacing: '0.07em'
          }}
        >
          ПРИЦЕЛ ▲▼ ◄►
        </div>
      </div>
    </div>
  );
});

const turretRotateBtnStyle = (active: boolean): React.CSSProperties => ({
  width: 'clamp(40px, 12dvh, 52px)',
  height: 'clamp(40px, 12dvh, 50px)',
  padding: 0,
  borderRadius: '9px',
  border: active ? '1.5px solid #ffb300' : '1px solid rgba(145, 168, 154, 0.42)',
  background: active ? 'rgba(255, 179, 0, 0.28)' : 'rgba(13, 18, 23, 0.82)',
  color: active ? '#ffe082' : '#e0e7e3',
  fontSize: 'clamp(15px, 4dvh, 18px)',
  fontWeight: 800,
  touchAction: 'none',
  userSelect: 'none',
  cursor: 'pointer'
});
