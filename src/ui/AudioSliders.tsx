import React from 'react';
import { AudioSettings } from '../core/types';

interface AudioSlidersProps {
  settings: AudioSettings;
  onToggleMute: () => void;
  onChangeVolumes: (partial: Partial<Omit<AudioSettings, 'muted'>>) => void;
  compact?: boolean;
}

export const AudioSliders: React.FC<AudioSlidersProps> = React.memo(
  ({ settings, onToggleMute, onChangeVolumes, compact = false }) => {
    const rows: Array<{
      key: keyof Omit<AudioSettings, 'muted'>;
      label: string;
      value: number;
      accent: string;
    }> = [
      { key: 'engineVolume', label: 'Двигатель БТР / танка', value: settings.engineVolume, accent: '#ffb300' },
      { key: 'sfxVolume', label: 'Зомби и стрельба', value: settings.sfxVolume, accent: '#ff7043' },
      { key: 'ambientVolume', label: 'Эмбиент и атмосфера', value: settings.ambientVolume, accent: '#76ff03' }
    ];

    return (
      <div style={{ display: 'flex', flexDirection: 'column', gap: compact ? '9px' : '11px' }}>
        <button
          type="button"
          onClick={onToggleMute}
          style={{
            width: '100%',
            minHeight: '44px',
            padding: '8px 14px',
            borderRadius: '8px',
            border: settings.muted
              ? '1px solid rgba(255, 82, 82, 0.55)'
              : '1.5px solid rgba(118, 255, 3, 0.55)',
            background: settings.muted
              ? 'rgba(255, 82, 82, 0.14)'
              : 'rgba(118, 255, 3, 0.14)',
            color: settings.muted ? '#ff8a80' : '#b9ff66',
            fontSize: '13px',
            fontWeight: 900,
            letterSpacing: '0.07em',
            cursor: 'pointer'
          }}
        >
          {settings.muted ? 'ОБЩИЙ ЗВУК: ВЫКЛЮЧЕН (ВКЛЮЧИТЬ)' : 'ОБЩИЙ ЗВУК: ВКЛЮЧЁН'}
        </button>

        {rows.map((row) => {
          const pct = Math.round(row.value * 100);
          return (
            <div
              key={row.key}
              style={{
                background: 'rgba(255, 255, 255, 0.04)',
                border: '1px solid rgba(145, 168, 154, 0.2)',
                borderRadius: '8px',
                padding: compact ? '7px 11px' : '9px 12px',
                opacity: settings.muted ? 0.5 : 1
              }}
            >
              <div
                style={{
                  display: 'flex',
                  justifyContent: 'space-between',
                  alignItems: 'center',
                  fontSize: '12px',
                  fontWeight: 700,
                  color: '#e3ebe6',
                  marginBottom: '4px'
                }}
              >
                <span>{row.label}</span>
                <span style={{ color: row.accent, fontWeight: 900 }}>{pct}%</span>
              </div>
              <input
                type="range"
                min={0}
                max={100}
                step={5}
                value={pct}
                disabled={settings.muted}
                aria-label={row.label}
                onChange={(e) => {
                  const next = Number(e.target.value) / 100;
                  onChangeVolumes({ [row.key]: next });
                }}
                style={{
                  width: '100%',
                  height: '22px',
                  accentColor: row.accent,
                  cursor: settings.muted ? 'not-allowed' : 'pointer'
                }}
              />
            </div>
          );
        })}
      </div>
    );
  }
);
