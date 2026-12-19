import { Monitor, Moon, Sun } from 'lucide-react'
import { useState } from 'react'
import { type Theme, getTheme, setTheme } from '../lib/theme'

const NEXT: Record<Theme, Theme> = { auto: 'light', light: 'dark', dark: 'auto' }
const LABEL: Record<Theme, string> = { auto: 'Giao diện: theo máy', light: 'Giao diện: sáng', dark: 'Giao diện: tối' }

/** Cycles theo máy → sáng → tối. */
export function ThemeButton() {
  const [t, setT] = useState<Theme>(getTheme)
  const Icon = t === 'light' ? Sun : t === 'dark' ? Moon : Monitor
  return (
    <button
      className="icon-btn"
      aria-label={`${LABEL[t]}. Bấm để đổi`}
      title={LABEL[t]}
      onClick={() => {
        const n = NEXT[t]
        setTheme(n)
        setT(n)
      }}
    >
      <Icon size={20} />
    </button>
  )
}
