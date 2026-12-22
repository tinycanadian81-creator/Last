import * as THREE from 'three';
import { QualityPreset, QualitySettings, RenderHardwareMode } from './types';

interface ExtDisjointTimerQueryWebGL2 {
  TIME_ELAPSED_EXT: number;
  GPU_DISJOINT_EXT: number;
}

export const QUALITY_PRESETS: Record<QualityPreset, QualitySettings> = {
  low: {
    preset: 'low',
    maxPixelRatio: 0.9,
    shadowsEnabled: false,
    shadowMapSize: 512,
    softShadows: false,
    effectsScale: 0.65,
    toneMappingEnabled: true
  },
  medium: {
    preset: 'medium',
    maxPixelRatio: 1.45,
    shadowsEnabled: true,
    shadowMapSize: 1024,
    softShadows: true,
    effectsScale: 0.85,
    toneMappingEnabled: true
  },
  high: {
    preset: 'high',
    maxPixelRatio: 2.0,
    shadowsEnabled: true,
    shadowMapSize: 2048,
    softShadows: true,
    effectsScale: 1.0,
    toneMappingEnabled: true
  }
};

export function classifyRenderHardware(
  gpuRenderer: string,
  gpuVendor: string,
  unmaskedAvailable: boolean
): RenderHardwareMode {
  const combined = `${gpuRenderer} ${gpuVendor}`.toLowerCase();
  const isSoftware =
    combined.includes('swiftshader') ||
    combined.includes('llvmpipe') ||
    combined.includes('softpipe') ||
    combined.includes('subzero') ||
    combined.includes('software') ||
    combined.includes('microsoft basic render') ||
    combined.includes('android emulator') ||
    combined.includes('ranchu') ||
    combined.includes('goldfish') ||
    combined.includes('gfxstream') ||
    combined.includes('virgl') ||
    combined.includes('crosvm') ||
    combined.includes('emulator');

  if (isSoftware) {
    return 'SOFTWARE_SWIFTSHADER';
  }

  const isGenericMasked =
    !unmaskedAvailable ||
    combined.trim() === '' ||
    combined.includes('webkit webgl') ||
    combined.includes('unknown');

  if (isGenericMasked) {
    return 'UNKNOWN';
  }

  return 'HARDWARE_GPU';
}

export function detectRecommendedQuality(
  gpuRenderer: string,
  gpuVendor = '',
  unmaskedAvailable = true
): QualityPreset {
  const ua = typeof navigator !== 'undefined' ? navigator.userAgent : '';
  const isAndroidOrMobile = /Android|Mobile|wv|Capacitor/i.test(ua);
  const hwMode = classifyRenderHardware(gpuRenderer, gpuVendor, unmaskedAvailable);

  if (hwMode === 'SOFTWARE_SWIFTSHADER') {
    return 'low';
  }
  if (isAndroidOrMobile) {
    if (hwMode === 'UNKNOWN') {
      return 'low';
    }
    if (hwMode === 'HARDWARE_GPU') {
      return 'medium';
    }
    const cores = typeof navigator !== 'undefined' ? navigator.hardwareConcurrency ?? 4 : 4;
    return cores >= 6 ? 'medium' : 'low';
  }
  return 'high';
}

const PIXEL_ART_HEIGHT: Record<QualityPreset, number> = {
  low: 360,
  medium: 600,
  high: 900
};

export class RendererManager {
  public readonly renderer: THREE.WebGLRenderer | null = null;
  public webglStatus: 'OK' | 'ERROR' = 'ERROR';
  public rendererStatus: 'OK' | 'ERROR' | 'CONTEXT_LOST' = 'ERROR';
  public gpuVendor = 'Unknown';
  public gpuRenderer = 'Unknown';
  public webglVersion = 'Unavailable';
  public webglBackend = 'Unavailable';
  public shadingLanguage = 'Unavailable';
  public renderHardwareMode: RenderHardwareMode = 'UNKNOWN';
  public gpuTimerSupported = false;
  public lastGpuTimeMs: number | null = null;
  public currentQuality: QualitySettings;
  public pixelArtEnabled = false;

  private maxPixelRatio = 1.0;
  private lastWidth = 1;
  private lastHeight = 1;
  private pixelRtHeight = 1;
  private readonly onError: (msg: string) => void;

  private timerExt: ExtDisjointTimerQueryWebGL2 | null = null;
  private pendingGpuQuery: WebGLQuery | null = null;
  private queryActiveThisFrame = false;

  private readonly handleContextLost = (e: Event): void => {
    e.preventDefault();
    this.rendererStatus = 'CONTEXT_LOST';
    this.cleanupPendingGpuQuery();
    this.onError('WebGL context lost');
  };

  private readonly handleContextRestored = (): void => {
    this.rendererStatus = 'OK';
    this.webglStatus = 'OK';
    if (this.renderer) {
      this.setSize(this.lastWidth, this.lastHeight);
    }
  };

  constructor(container: HTMLElement, onError: (msg: string) => void, initialPreset?: QualityPreset) {
    this.onError = onError;
    this.currentQuality = QUALITY_PRESETS[initialPreset ?? 'medium'];

    const ua = typeof navigator !== 'undefined' ? navigator.userAgent : '';
    const isMobile = /Android|Mobile|wv/i.test(ua);

    let created: THREE.WebGLRenderer | null = null;
    try {
      created = new THREE.WebGLRenderer({
        antialias: true,
        powerPreference: isMobile ? 'default' : 'high-performance',
        alpha: false,
        stencil: false
      });
    } catch (firstErr) {
      this.onError(`WebGL primary init failed, trying fallback: ${String(firstErr)}`);
      try {
        created = new THREE.WebGLRenderer({
          antialias: false,
          powerPreference: 'default',
          alpha: false,
          stencil: false,
          failIfMajorPerformanceCaveat: false
        });
      } catch (fallbackErr) {
        this.onError(`WebGL unavailable: ${String(fallbackErr)}`);
      }
    }

    this.renderer = created;
    if (!this.renderer) {
      return;
    }

    const gl = this.renderer.getContext();
    this.webglStatus = gl ? 'OK' : 'ERROR';
    this.rendererStatus = gl ? 'OK' : 'ERROR';

    let unmaskedAvailable = false;
    if (gl) {
      this.webglVersion = String(gl.getParameter(gl.VERSION) || 'WebGL');
      this.shadingLanguage = String(gl.getParameter(gl.SHADING_LANGUAGE_VERSION) || 'GLSL');
      const isWebGL2 =
        this.renderer.capabilities.isWebGL2 ||
        (typeof WebGL2RenderingContext !== 'undefined' && gl instanceof WebGL2RenderingContext);
      this.webglBackend = isWebGL2 ? 'WebGL 2 (WebGL2RenderingContext)' : 'WebGL 1 (WebGLRenderingContext)';

      const debugExt = gl.getExtension('WEBGL_debug_renderer_info');
      if (debugExt) {
        unmaskedAvailable = true;
        this.gpuVendor = String(gl.getParameter(debugExt.UNMASKED_VENDOR_WEBGL) || 'Unknown');
        this.gpuRenderer = String(gl.getParameter(debugExt.UNMASKED_RENDERER_WEBGL) || 'Unknown');
      } else {
        this.gpuVendor = String(gl.getParameter(gl.VENDOR) || 'Unknown');
        this.gpuRenderer = String(gl.getParameter(gl.RENDERER) || 'WebGL Renderer');
      }

      this.renderHardwareMode = classifyRenderHardware(
        this.gpuRenderer,
        this.gpuVendor,
        unmaskedAvailable
      );

      if (isWebGL2) {
        const ext = gl.getExtension('EXT_disjoint_timer_query_webgl2') as ExtDisjointTimerQueryWebGL2 | null;
        if (ext) {
          this.timerExt = ext;
          this.gpuTimerSupported = true;
        }
      }
    }

    const recommended =
      initialPreset ?? detectRecommendedQuality(this.gpuRenderer, this.gpuVendor, unmaskedAvailable);
    this.currentQuality = QUALITY_PRESETS[recommended];
    this.maxPixelRatio = this.currentQuality.maxPixelRatio;

    this.renderer.outputColorSpace = THREE.SRGBColorSpace;
    this.applyQuality(recommended);

    this.renderer.domElement.addEventListener('webglcontextlost', this.handleContextLost);
    this.renderer.domElement.addEventListener('webglcontextrestored', this.handleContextRestored);

    this.setSize(container.clientWidth, container.clientHeight);
    container.appendChild(this.renderer.domElement);
  }

  public applyQuality(preset: QualityPreset): QualitySettings {
    const settings = QUALITY_PRESETS[preset];
    this.currentQuality = settings;
    this.maxPixelRatio = settings.maxPixelRatio;

    if (this.renderer) {
      this.renderer.toneMapping = settings.toneMappingEnabled
        ? THREE.ACESFilmicToneMapping
        : THREE.NoToneMapping;
      this.renderer.toneMappingExposure = settings.toneMappingEnabled ? 1.12 : 1.0;

      this.renderer.shadowMap.enabled = settings.shadowsEnabled;
      this.renderer.shadowMap.type = settings.softShadows
        ? THREE.PCFSoftShadowMap
        : THREE.PCFShadowMap;
      // On medium quality we throttle shadow updates in GameEngine every 2nd frame
      this.renderer.shadowMap.autoUpdate = settings.shadowsEnabled && settings.preset === 'high';
      this.renderer.shadowMap.needsUpdate = settings.shadowsEnabled;

      this.setSize(this.lastWidth, this.lastHeight);
    }

    return settings;
  }

  public setPixelRatioLimit(limit: number): void {
    this.maxPixelRatio = Math.max(0.75, Math.min(2.0, limit));
    if (!this.renderer) return;
    this.setSize(this.lastWidth, this.lastHeight);
  }

  public getAppliedPixelRatio(): number {
    if (!this.renderer) return 1;
    if (this.pixelArtEnabled && this.lastHeight > 0) {
      return Number((this.pixelRtHeight / this.lastHeight).toFixed(2));
    }
    return this.renderer.getPixelRatio();
  }

  public setSize(width: number, height: number): void {
    const safeW = Math.max(1, Math.floor(width));
    const safeH = Math.max(1, Math.floor(height));
    this.lastWidth = safeW;
    this.lastHeight = safeH;

    if (!this.renderer) return;
    const dpr = Math.min(typeof window !== 'undefined' ? window.devicePixelRatio || 1 : 1, this.maxPixelRatio);

    if (this.pixelArtEnabled) {
      const targetH = PIXEL_ART_HEIGHT[this.currentQuality.preset];
      const aspect = safeW / safeH;
      const rtH = Math.max(64, Math.min(Math.round(safeH * dpr), targetH));
      const rtW = Math.max(64, Math.round(rtH * aspect));
      this.pixelRtHeight = rtH;
      this.renderer.setPixelRatio(1);
      this.renderer.setSize(rtW, rtH, false);
    } else {
      this.pixelRtHeight = Math.round(safeH * dpr);
      this.renderer.setPixelRatio(dpr);
      this.renderer.setSize(safeW, safeH, false);
    }

    this.renderer.domElement.style.width = '100%';
    this.renderer.domElement.style.height = '100%';
    this.renderer.domElement.style.display = 'block';
    this.renderer.domElement.style.imageRendering = this.pixelArtEnabled ? 'pixelated' : 'auto';
  }

  private pollGpuTimer(): void {
    if (!this.renderer || !this.timerExt || !this.pendingGpuQuery) return;
    const gl = this.renderer.getContext() as WebGL2RenderingContext;
    const available = Boolean(gl.getQueryParameter(this.pendingGpuQuery, gl.QUERY_RESULT_AVAILABLE));
    if (!available) return;

    const disjoint = Boolean(gl.getParameter(this.timerExt.GPU_DISJOINT_EXT));
    if (!disjoint) {
      const timeElapsedNs = Number(gl.getQueryParameter(this.pendingGpuQuery, gl.QUERY_RESULT));
      if (Number.isFinite(timeElapsedNs) && timeElapsedNs >= 0) {
        this.lastGpuTimeMs = Number((timeElapsedNs / 1_000_000).toFixed(2));
      }
    }
    gl.deleteQuery(this.pendingGpuQuery);
    this.pendingGpuQuery = null;
  }

  private beginGpuTimer(): void {
    this.queryActiveThisFrame = false;
    if (!this.renderer || !this.timerExt) return;
    this.pollGpuTimer();
    if (this.pendingGpuQuery) return;

    const gl = this.renderer.getContext() as WebGL2RenderingContext;
    const query = gl.createQuery();
    if (query) {
      gl.beginQuery(this.timerExt.TIME_ELAPSED_EXT, query);
      this.pendingGpuQuery = query;
      this.queryActiveThisFrame = true;
    }
  }

  private endGpuTimer(): void {
    if (!this.renderer || !this.timerExt || !this.queryActiveThisFrame) return;
    const gl = this.renderer.getContext() as WebGL2RenderingContext;
    gl.endQuery(this.timerExt.TIME_ELAPSED_EXT);
    this.queryActiveThisFrame = false;
  }

  private cleanupPendingGpuQuery(): void {
    if (this.renderer && this.pendingGpuQuery) {
      const gl = this.renderer.getContext() as WebGL2RenderingContext;
      gl.deleteQuery(this.pendingGpuQuery);
    }
    this.pendingGpuQuery = null;
    this.queryActiveThisFrame = false;
  }

  public render(scene: THREE.Scene, camera: THREE.Camera): void {
    if (!this.renderer || this.rendererStatus === 'CONTEXT_LOST') return;
    this.beginGpuTimer();
    try {
      this.renderer.render(scene, camera);
    } finally {
      this.endGpuTimer();
    }
  }

  public dispose(): void {
    if (!this.renderer) return;
    this.cleanupPendingGpuQuery();
    this.renderer.domElement.removeEventListener('webglcontextlost', this.handleContextLost);
    this.renderer.domElement.removeEventListener('webglcontextrestored', this.handleContextRestored);
    this.renderer.dispose();
    const dom = this.renderer.domElement;
    if (dom.parentElement) {
      dom.parentElement.removeChild(dom);
    }
  }
}
