import React, { useState } from 'react';
import { DiagnosticInfo, DiagnosticSceneMode, QualityPreset } from '../core/types';

interface DiagnosticOverlayProps {
  visible: boolean;
  diagnostics: DiagnosticInfo;
  onSelectQuality: (preset: QualityPreset) => void;
  onSelectSceneMode: (mode: DiagnosticSceneMode) => void;
  onStartBenchmark: () => void;
  onStopBenchmark: () => void;
  onClose: () => void;
}

const SCENE_BUTTONS: { mode: DiagnosticSceneMode; label: string }[] = [
  { mode: 'cube', label: '1. КУБ' },
  { mode: 'city_only', label: '2. ГОРОД' },
  { mode: 'city_with_tank', label: '3. ГОРОД+ТАНК' },
  { mode: 'city_tank_effects', label: '4. +ЭФФЕКТЫ' }
];

export const DiagnosticOverlay: React.FC<DiagnosticOverlayProps> = React.memo(({
  visible,
  diagnostics,
  onSelectQuality,
  onSelectSceneMode,
  onStartBenchmark,
  onStopBenchmark,
  onClose
}) => {
  const [copied, setCopied] = useState(false);

  const hasCriticalFailure =
    diagnostics.webglStatus === 'ERROR' ||
    diagnostics.rendererStatus !== 'OK' ||
    diagnostics.errors.length > 0;

  if (!visible && !hasCriticalFailure && !diagnostics.benchmarkRunning) return null;

  const statusColor = (ok: boolean): string => (ok ? '#76ff03' : '#ff3b30');
  const fpsColor = (fps: number): string =>
    fps >= 45 ? '#76ff03' : fps >= 25 ? '#ffb300' : '#ff3b30';

  const hwBadge =
    diagnostics.renderHardwareMode === 'HARDWARE_GPU'
      ? { text: 'АППАРАТНЫЙ GPU', color: '#76ff03' }
      : diagnostics.renderHardwareMode === 'SOFTWARE_SWIFTSHADER'
      ? { text: 'ПРОГРАММНЫЙ (SwiftShader / CPU)', color: '#ff3b30' }
      : { text: 'МАСКИРОВАН / НЕ ОПРЕДЕЛЁН', color: '#ffb300' };

  const handleCopyReport = (): void => {
    const lines = [
      `WebGL Backend: ${diagnostics.webglBackend} (${diagnostics.webglVersion})`,
      `GPU Vendor: ${diagnostics.gpuVendor}`,
      `GPU Renderer: ${diagnostics.gpuRenderer}`,
      `Render Mode: ${hwBadge.text}`,
      `Quality: ${diagnostics.quality.toUpperCase()} | Canvas: ${diagnostics.canvasWidth}x${diagnostics.canvasHeight} @${diagnostics.pixelRatio.toFixed(2)}x | Cores: ${diagnostics.hardwareConcurrency}`,
      `Live (${diagnostics.sceneMode}): FPS=${diagnostics.fps}, Avg10s=${diagnostics.avgFps10s}, 1%Low=${diagnostics.onePercentLowFps}, FrameTime=${diagnostics.frameTimeMs}ms, WebGL_CPU=${diagnostics.cpuWorkMs}ms, GPU=${diagnostics.gpuTimeMs !== null ? `${diagnostics.gpuTimeMs}ms` : 'N/A'}, Calls=${diagnostics.drawCalls}, Tris=${diagnostics.triangles}`
    ];
    if (diagnostics.benchmarkResults.length > 0) {
      lines.push('--- 4x10s Benchmark ---');
      for (const r of diagnostics.benchmarkResults) {
        lines.push(
          `${r.label}: Avg=${r.avgFps} FPS, 1%Low=${r.onePercentLowFps} FPS, Frame=${r.avgFrameTimeMs}ms, WebGL_CPU=${r.avgCpuWorkMs}ms, GPU=${r.avgGpuTimeMs !== null ? `${r.avgGpuTimeMs}ms` : 'N/A'}, Calls=${r.drawCalls}, Tris=${r.triangles}`
        );
      }
    }
    navigator.clipboard?.writeText(lines.join('\n')).then(() => {
      setCopied(true);
      setTimeout(() => setCopied(false), 1800);
    }).catch(() => {});
  };

  return (
    <div
      style={{
        position: 'fixed',
        left: '12px',
        top: 'clamp(52px, 16dvh, 96px)',
        zIndex: 35,
        width: 'min(420px, calc(100vw - 24px))',
        maxHeight: 'calc(100dvh - clamp(62px, 18dvh, 108px))',
        overflowY: 'auto',
        background: 'rgba(9, 13, 18, 0.93)',
        border: hasCriticalFailure
          ? '1px solid rgba(255, 59, 48, 0.78)'
          : '1px solid rgba(118, 255, 3, 0.42)',
        borderRadius: '8px',
        padding: '10px 12px',
        color: '#dce4df',
        fontSize: '11px',
        lineHeight: 1.4,
        pointerEvents: 'auto'
      }}
    >
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '6px', gap: '6px' }}>
        <span style={{ fontWeight: 800, color: '#ffb300', letterSpacing: '0.08em' }}>
          GPU & PERF DIAGNOSTICS
        </span>
        <div style={{ display: 'flex', gap: '6px' }}>
          <button
            type="button"
            onClick={handleCopyReport}
            style={smallBtnStyle}
          >
            {copied ? 'СКОПИРОВАНО' : 'КОПИРОВАТЬ'}
          </button>
          {visible && (
            <button
              type="button"
              onClick={onClose}
              style={smallBtnStyle}
            >
              СКРЫТЬ
            </button>
          )}
        </div>
      </div>

      {/* GPU & WebGL Backend */}
      <div style={{ display: 'grid', gridTemplateColumns: 'auto 1fr', gap: '2px 8px', fontFamily: 'monospace', fontSize: '10.5px' }}>
        <span style={{ color: '#8ea396' }}>WebGL:</span>
        <span style={{ color: statusColor(diagnostics.webglStatus === 'OK'), fontWeight: 700 }}>
          {diagnostics.webglStatus} · {diagnostics.webglBackend}
        </span>

        <span style={{ color: '#8ea396' }}>GPU Mode:</span>
        <span style={{ color: hwBadge.color, fontWeight: 700 }}>
          {hwBadge.text}
        </span>

        <span style={{ color: '#8ea396' }}>GPU Renderer:</span>
        <span style={{ wordBreak: 'break-word' }}>{diagnostics.gpuRenderer}</span>

        <span style={{ color: '#8ea396' }}>GPU Vendor:</span>
        <span style={{ wordBreak: 'break-word' }}>{diagnostics.gpuVendor}</span>

        <span style={{ color: '#8ea396' }}>GL Version:</span>
        <span style={{ wordBreak: 'break-word' }}>{diagnostics.webglVersion}</span>

        <span style={{ color: '#8ea396' }}>Canvas/CPU:</span>
        <span>
          {diagnostics.canvasWidth}×{diagnostics.canvasHeight} @{diagnostics.pixelRatio.toFixed(2)}x · {diagnostics.hardwareConcurrency} cores
        </span>

        <span style={{ color: '#8ea396' }}>Draw / Tris:</span>
        <span style={{ fontWeight: 700, color: '#9ef01a' }}>
          {diagnostics.drawCalls} calls · {diagnostics.triangles} tris ({diagnostics.sceneObjects} obj, {diagnostics.lightCount} lights)
        </span>

        <span style={{ color: '#8ea396' }}>FPS / 10s Avg:</span>
        <span style={{ fontWeight: 700 }}>
          <span style={{ color: fpsColor(diagnostics.fps) }}>{diagnostics.fps}</span>
          {' · Avg(10с): '}
          <span style={{ color: fpsColor(diagnostics.avgFps10s) }}>{diagnostics.avgFps10s}</span>
          <span style={{ color: '#8ea396', fontWeight: 400 }}> ({diagnostics.sampleWindowSec}s)</span>
        </span>

        <span style={{ color: '#8ea396' }}>1% Low FPS:</span>
        <span style={{ color: fpsColor(diagnostics.onePercentLowFps), fontWeight: 700 }}>
          {diagnostics.onePercentLowFps} FPS
        </span>

        <span style={{ color: '#8ea396' }}>Frame Time:</span>
        <span>
          <strong style={{ color: '#dce4df' }}>{diagnostics.frameTimeMs} ms</strong>
          <span style={{ color: '#8ea396' }}> (rAF интервал)</span>
        </span>

        <span style={{ color: '#8ea396' }}>WebGL CPU Work:</span>
        <span>
          <strong style={{ color: '#76ff03' }}>{diagnostics.cpuWorkMs} ms</strong>
          <span style={{ color: '#8ea396' }}> (без ожидания rAF/стрима)</span>
        </span>

        <span style={{ color: '#8ea396' }}>GPU Timer:</span>
        <span>
          {diagnostics.gpuTimerSupported
            ? diagnostics.gpuTimeMs !== null
              ? <strong style={{ color: '#76ff03' }}>{diagnostics.gpuTimeMs} ms</strong>
              : 'измерение...'
            : 'N/A (EXT_disjoint_timer_query скрыт драйвером)'}
        </span>
      </div>

      {/* Quality Presets */}
      <div style={{ display: 'flex', gap: '5px', marginTop: '8px' }}>
        {(['low', 'medium', 'high'] as QualityPreset[]).map((preset) => (
          <button
            key={preset}
            type="button"
            onClick={() => onSelectQuality(preset)}
            style={{
              flex: 1,
              padding: '5px 4px',
              borderRadius: '4px',
              border: diagnostics.quality === preset
                ? '1px solid #76ff03'
                : '1px solid rgba(145,168,154,0.3)',
              background: diagnostics.quality === preset
                ? 'rgba(118,255,3,0.18)'
                : 'rgba(255,255,255,0.06)',
              color: '#dce4df',
              fontSize: '10px',
              fontWeight: 700,
              cursor: 'pointer'
            }}
          >
            {preset.toUpperCase()}
          </button>
        ))}
      </div>

      {/* 4 Isolated Scene Tests */}
      <div style={{ marginTop: '7px', fontSize: '10px', color: '#8ea396' }}>
        ТЕСТОВЫЕ СЦЕНЫ (сброс 10с окна при переключении):
      </div>
      <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '4px', marginTop: '4px' }}>
        {SCENE_BUTTONS.map((btn) => {
          const active = diagnostics.sceneMode === btn.mode;
          return (
            <button
              key={btn.mode}
              type="button"
              onClick={() => onSelectSceneMode(btn.mode)}
              style={{
                padding: '5px 6px',
                borderRadius: '4px',
                border: active
                  ? '1px solid #ffb300'
                  : '1px solid rgba(145,168,154,0.3)',
                background: active
                  ? 'rgba(255,179,0,0.2)'
                  : 'rgba(255,255,255,0.06)',
                color: active ? '#ffb300' : '#dce4df',
                fontSize: '10px',
                fontWeight: 700,
                cursor: 'pointer'
              }}
            >
              {btn.label}
            </button>
          );
        })}
      </div>

      {/* Automated 4x10s Benchmark Button */}
      <button
        type="button"
        onClick={diagnostics.benchmarkRunning ? onStopBenchmark : onStartBenchmark}
        style={{
          marginTop: '6px',
          width: '100%',
          padding: '7px 8px',
          borderRadius: '4px',
          border: diagnostics.benchmarkRunning
            ? '1px solid #ff3b30'
            : '1px solid rgba(118,255,3,0.55)',
          background: diagnostics.benchmarkRunning
            ? 'rgba(255,59,48,0.22)'
            : 'rgba(118,255,3,0.16)',
          color: diagnostics.benchmarkRunning ? '#ff8a80' : '#9ef01a',
          fontSize: '10.5px',
          fontWeight: 800,
          cursor: 'pointer'
        }}
      >
        {diagnostics.benchmarkRunning
          ? `СТОП БЕНЧМАРК (${diagnostics.benchmarkPhase === 'warmup' ? 'прогрев' : 'замер'} ${diagnostics.benchmarkRemainingSec}с)`
          : 'ЗАПУСТИТЬ АВТО-БЕНЧМАРК 4 СЦЕН (по 10с)'}
      </button>

      {/* Benchmark Results Table */}
      {diagnostics.benchmarkResults.length > 0 && (
        <div style={{ marginTop: '7px', borderTop: '1px solid rgba(145,168,154,0.2)', paddingTop: '6px' }}>
          <div style={{ color: '#ffb300', fontSize: '10px', fontWeight: 700, marginBottom: '4px' }}>
            РЕЗУЛЬТАТЫ ПРОГОНА (10с / сцена):
          </div>
          <div style={{ fontFamily: 'monospace', fontSize: '9.5px', display: 'flex', flexDirection: 'column', gap: '3px' }}>
            {diagnostics.benchmarkResults.map((r) => (
              <div
                key={r.mode}
                style={{
                  background: 'rgba(255,255,255,0.04)',
                  borderRadius: '4px',
                  padding: '4px 6px'
                }}
              >
                <div style={{ color: '#dce4df', fontWeight: 700 }}>{r.label}</div>
                <div style={{ color: '#9cb0a4' }}>
                  Avg: <strong style={{ color: fpsColor(r.avgFps) }}>{r.avgFps}</strong> | 1%Low:{' '}
                  <strong style={{ color: fpsColor(r.onePercentLowFps) }}>{r.onePercentLowFps}</strong> | Frame:{' '}
                  {r.avgFrameTimeMs}ms | WebGL:{r.avgCpuWorkMs}ms
                </div>
                <div style={{ color: '#8ea396' }}>
                  Calls: {r.drawCalls} | Tris: {r.triangles}
                  {r.avgGpuTimeMs !== null ? ` | GPU: ${r.avgGpuTimeMs}ms` : ''}
                </div>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* Live JS / WebGL Errors */}
      <div style={{ marginTop: '7px', borderTop: '1px solid rgba(145,168,154,0.2)', paddingTop: '6px' }}>
        <div style={{ color: '#8ea396', fontSize: '10px', marginBottom: '2px' }}>ОШИБКИ WEBGL / JS:</div>
        {diagnostics.errors.length === 0 ? (
          <div style={{ color: '#76ff03', fontSize: '10px' }}>Ошибок не обнаружено</div>
        ) : (
          diagnostics.errors.map((err, i) => (
            <div key={i} style={{ color: '#ff6b6b', fontSize: '10px', wordBreak: 'break-word' }}>
              • {err}
            </div>
          ))
        )}
      </div>
    </div>
  );
});

const smallBtnStyle: React.CSSProperties = {
  background: 'rgba(255,255,255,0.08)',
  border: '1px solid rgba(145,168,154,0.35)',
  color: '#dce4df',
  borderRadius: '4px',
  padding: '2px 7px',
  fontSize: '10px',
  cursor: 'pointer'
};
