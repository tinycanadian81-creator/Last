import { ControlInputState } from './types';

export class InputManager {
  private readonly keysDown = new Set<string>();
  private pointerNdcX = 0;
  private pointerNdcY = 0;
  private aimClientX = 0;
  private aimClientY = 0;
  private hasMouseAim = false;

  private joyX = 0;
  private joyY = 0;
  private hasJoystick = false;

  private pendingTurretDelta = 0;
  private pendingTurretRangeDelta = 0;
  private turretButtonDir = 0;
  private pendingZoomDelta = 0;
  private pendingOrbitDelta = 0;
  private pendingFireRequested = false;
  private isRightMouseDown = false;
  private isTouchMgHeld = false;

  private readonly targetElement: HTMLElement;
  private readonly onPauseToggle: () => void;

  private readonly handleKeyDown = (e: KeyboardEvent): void => {
    const code = e.code;
    this.keysDown.add(code);
    if (code === 'Escape' || code === 'KeyP') {
      this.onPauseToggle();
    } else if (code === 'Space') {
      this.pendingFireRequested = true;
    }
  };

  private readonly handleKeyUp = (e: KeyboardEvent): void => {
    this.keysDown.delete(e.code);
  };

  private readonly handleBlur = (): void => {
    this.keysDown.clear();
    this.turretButtonDir = 0;
    this.hasJoystick = false;
    this.isRightMouseDown = false;
    this.isTouchMgHeld = false;
  };

  private readonly handleMouseMove = (e: MouseEvent): void => {
    const rect = this.targetElement.getBoundingClientRect();
    if (rect.width <= 0 || rect.height <= 0) return;
    this.aimClientX = e.clientX - rect.left;
    this.aimClientY = e.clientY - rect.top;
    this.pointerNdcX = (this.aimClientX / rect.width) * 2 - 1;
    this.pointerNdcY = -(this.aimClientY / rect.height) * 2 + 1;
    this.hasMouseAim = true;
  };

  private readonly handleMouseDown = (e: MouseEvent): void => {
    if (e.button === 0) {
      this.handleMouseMove(e);
      this.pendingFireRequested = true;
    } else if (e.button === 2) {
      this.handleMouseMove(e);
      this.isRightMouseDown = true;
    }
  };

  private readonly handleMouseUp = (e: MouseEvent): void => {
    if (e.button === 2) {
      this.isRightMouseDown = false;
    }
  };

  private readonly handleContextMenu = (e: MouseEvent): void => {
    e.preventDefault();
  };

  private readonly handleWheel = (e: WheelEvent): void => {
    e.preventDefault();
    this.pendingZoomDelta += Math.sign(e.deltaY) * 2.2;
  };

  constructor(targetElement: HTMLElement, onPauseToggle: () => void) {
    this.targetElement = targetElement;
    this.onPauseToggle = onPauseToggle;

    const rect = targetElement.getBoundingClientRect();
    this.aimClientX = rect.width * 0.5;
    this.aimClientY = rect.height * 0.42;

    window.addEventListener('keydown', this.handleKeyDown);
    window.addEventListener('keyup', this.handleKeyUp);
    window.addEventListener('blur', this.handleBlur);
    window.addEventListener('mouseup', this.handleMouseUp);
    targetElement.addEventListener('mousemove', this.handleMouseMove);
    targetElement.addEventListener('mousedown', this.handleMouseDown);
    targetElement.addEventListener('contextmenu', this.handleContextMenu);
    targetElement.addEventListener('wheel', this.handleWheel, { passive: false });
  }

  public setJoystick(x: number, y: number, active: boolean): void {
    this.joyX = x;
    this.joyY = y;
    this.hasJoystick = active;
  }

  public addTurretYawDelta(deltaRad: number): void {
    this.pendingTurretDelta += deltaRad;
    this.hasMouseAim = false;
  }

  public addTurretRangeDelta(deltaMeters: number): void {
    this.pendingTurretRangeDelta += deltaMeters;
    this.hasMouseAim = false;
  }

  public setTurretButtonDir(dir: number): void {
    this.turretButtonDir = Math.max(-1, Math.min(1, dir));
    if (this.turretButtonDir !== 0) {
      this.hasMouseAim = false;
    }
  }

  public requestFire(): void {
    this.pendingFireRequested = true;
  }

  public setMgFireHeld(held: boolean): void {
    this.isTouchMgHeld = held;
  }

  public addZoomDelta(delta: number): void {
    this.pendingZoomDelta += delta;
  }

  public addCameraOrbitDelta(deltaRad: number): void {
    this.pendingOrbitDelta += deltaRad;
  }

  public getAimScreenPosition(): { x: number; y: number; active: boolean } {
    return {
      x: this.aimClientX,
      y: this.aimClientY,
      active: this.hasMouseAim
    };
  }

  public sampleAndResetDeltas(): ControlInputState {
    let throttle = 0;
    let steer = 0;

    if (this.keysDown.has('KeyW') || this.keysDown.has('ArrowUp')) throttle += 1;
    if (this.keysDown.has('KeyS') || this.keysDown.has('ArrowDown')) throttle -= 1;
    if (this.keysDown.has('KeyA') || this.keysDown.has('ArrowLeft')) steer += 1;
    if (this.keysDown.has('KeyD') || this.keysDown.has('ArrowRight')) steer -= 1;

    if (this.keysDown.has('KeyQ')) this.pendingOrbitDelta += 0.028;
    if (this.keysDown.has('KeyE')) this.pendingOrbitDelta -= 0.028;

    let turretBtn = this.turretButtonDir;
    if (this.keysDown.has('KeyZ')) turretBtn += 1;
    if (this.keysDown.has('KeyC')) turretBtn -= 1;
    turretBtn = Math.max(-1, Math.min(1, turretBtn));
    if (turretBtn !== 0) {
      this.hasMouseAim = false;
    }

    const mgFireHeld =
      this.isTouchMgHeld ||
      this.isRightMouseDown ||
      this.keysDown.has('KeyF') ||
      this.keysDown.has('ShiftLeft') ||
      this.keysDown.has('ShiftRight');

    const state: ControlInputState = {
      throttle,
      steer,
      joyX: this.joyX,
      joyY: this.joyY,
      hasJoystick: this.hasJoystick,
      pointerNdcX: this.pointerNdcX,
      pointerNdcY: this.pointerNdcY,
      hasMouseAim: this.hasMouseAim,
      turretDeltaYaw: this.pendingTurretDelta,
      turretDeltaRange: this.pendingTurretRangeDelta,
      turretButtonDir: turretBtn,
      fireRequested: this.pendingFireRequested,
      mgFireHeld,
      cameraOrbitDelta: this.pendingOrbitDelta,
      zoomDelta: this.pendingZoomDelta
    };

    this.pendingTurretDelta = 0;
    this.pendingTurretRangeDelta = 0;
    this.pendingZoomDelta = 0;
    this.pendingOrbitDelta = 0;
    this.pendingFireRequested = false;
    return state;
  }

  public dispose(): void {
    window.removeEventListener('keydown', this.handleKeyDown);
    window.removeEventListener('keyup', this.handleKeyUp);
    window.removeEventListener('blur', this.handleBlur);
    window.removeEventListener('mouseup', this.handleMouseUp);
    this.targetElement.removeEventListener('mousemove', this.handleMouseMove);
    this.targetElement.removeEventListener('mousedown', this.handleMouseDown);
    this.targetElement.removeEventListener('contextmenu', this.handleContextMenu);
    this.targetElement.removeEventListener('wheel', this.handleWheel);
  }
}
