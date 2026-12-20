import { Check, Settings, X } from 'lucide-react'
import { useEffect, useState } from 'react'
import { PALETTES, type PaletteId } from '../lib/palettes'
import { type Theme, getPalette, getTheme, setPalette, setTheme } from '../lib/theme'

const MODES: { v: Theme; label: string }[] = [
  { v: 'auto', label: 'Theo máy' },
  { v: 'light', label: 'Sáng' },
  { v: 'dark', label: 'Tối' },
]

/** Gear button → sheet with light/dark mode and the background palette. Saved on this device. */
export function SettingsButton() {
  const [open, setOpen] = useState(false)
  return (
    <>
      <button className="icon-btn" aria-label="Cài đặt giao diện" title="Cài đặt giao diện" onClick={() => setOpen(true)}>
        <Settings size={20} />
      </button>
      {open && <SettingsSheet onClose={() => setOpen(false)} />}
    </>
  )
}

function SettingsSheet({ onClose }: { onClose: () => void }) {
  const [mode, setMode] = useState<Theme>(getTheme)
  const [pal, setPal] = useState<PaletteId>(getPalette)
  useEffect(() => {
    const k = (e: KeyboardEvent) => e.key === 'Escape' && onClose()
    addEventListener('keydown', k)
    return () => removeEventListener('keydown', k)
  }, [onClose])

  return (
    <div className="scrim bottom" onClick={onClose}>
      <div className="sheet settings" role="dialog" aria-modal="true" aria-label="Giao diện" onClick={(e) => e.stopPropagation()}>
        <div className="grab" />
        <div className="sheet-head">
          <h3>Giao diện</h3>
          <button className="icon-btn" aria-label="Đóng" onClick={onClose}><X size={20} /></button>
        </div>

        <p className="settings-label">Chế độ</p>
        <div className="seg" role="radiogroup" aria-label="Chế độ sáng tối">
          {MODES.map((m) => (
            <button key={m.v} role="radio" aria-checked={mode === m.v} className={mode === m.v ? 'on' : ''} onClick={() => { setTheme(m.v); setMode(m.v) }}>
              {m.label}
            </button>
          ))}
        </div>

        <p className="settings-label">Màu nền</p>
        <div className="swatches" role="radiogroup" aria-label="Màu nền">
          {PALETTES.map((p) => (
            <button key={p.id} role="radio" aria-checked={pal === p.id} className={`swatch ${pal === p.id ? 'on' : ''}`} onClick={() => { setPalette(p.id); setPal(p.id) }}>
              <span className="swatch-chip" aria-hidden="true">
                <span style={{ background: p.light.bg, color: p.light.fg }}>Aa</span>
                <span style={{ background: p.dark.bg, color: p.dark.fg }}>Aa</span>
                {pal === p.id && <i><Check size={14} strokeWidth={3} /></i>}
              </span>
              <span className="swatch-name">{p.name}</span>
            </button>
          ))}
        </div>
      </div>
    </div>
  )
}
