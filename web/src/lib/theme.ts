import { DEFAULT_PALETTE, PALETTES, type PaletteId } from './palettes'

export type Theme = 'auto' | 'light' | 'dark'
const KEY = 'alo.theme'
const PKEY = 'alo.palette'

export function getTheme(): Theme {
  try {
    const t = localStorage.getItem(KEY)
    return t === 'light' || t === 'dark' ? t : 'auto'
  } catch {
    return 'auto'
  }
}

export function getPalette(): PaletteId {
  try {
    const p = localStorage.getItem(PKEY)
    return PALETTES.some((x) => x.id === p) ? (p as PaletteId) : DEFAULT_PALETTE
  } catch {
    return DEFAULT_PALETTE
  }
}

/** Sets data-theme / data-palette on <html> and the browser bar color. */
export function applyTheme(t: Theme = getTheme(), p: PaletteId = getPalette()) {
  const el = document.documentElement
  if (t === 'auto') el.removeAttribute('data-theme')
  else el.setAttribute('data-theme', t)
  if (p === 'den-trang') el.removeAttribute('data-palette')
  else el.setAttribute('data-palette', p)
  const dark = t === 'dark' || (t === 'auto' && matchMedia('(prefers-color-scheme: dark)').matches)
  const pal = PALETTES.find((x) => x.id === p) ?? PALETTES[0]
  document.querySelectorAll('meta[name="theme-color"]').forEach((m) => m.setAttribute('content', dark ? pal.dark.bg : pal.light.bg))
}

export function setTheme(t: Theme) {
  try {
    if (t === 'auto') localStorage.removeItem(KEY)
    else localStorage.setItem(KEY, t)
  } catch {
    /* storage blocked */
  }
  applyTheme(t)
}

export function setPalette(p: PaletteId) {
  try {
    localStorage.setItem(PKEY, p)
  } catch {
    /* storage blocked */
  }
  applyTheme(getTheme(), p)
}
