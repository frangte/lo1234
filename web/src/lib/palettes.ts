// Background palettes. Colors live in palettes.css; this list drives the settings sheet and the theme-color meta.
export type PaletteId = 'bot-mi' | 'suong-mai' | 'matcha' | 'khoai-mon' | 'den-trang'
export const PALETTES: { id: PaletteId; name: string; light: { bg: string; fg: string }; dark: { bg: string; fg: string } }[] = [
  { id: 'bot-mi', name: 'Bột mì', light: { bg: '#F6F1E8', fg: '#1E1A15' }, dark: { bg: '#1A1714', fg: '#F3EDE4' } },
  { id: 'suong-mai', name: 'Sương mai', light: { bg: '#F1F4F7', fg: '#141A21' }, dark: { bg: '#12161C', fg: '#EEF2F6' } },
  { id: 'matcha', name: 'Matcha sữa', light: { bg: '#F0F3EC', fg: '#1A2018' }, dark: { bg: '#141813', fg: '#EEF2EA' } },
  { id: 'khoai-mon', name: 'Khoai môn', light: { bg: '#F4F1F8', fg: '#1D1924' }, dark: { bg: '#17141C', fg: '#F1EDF6' } },
  { id: 'den-trang', name: 'Đen trắng', light: { bg: '#ffffff', fg: '#000000' }, dark: { bg: '#101010', fg: '#f3f5f7' } },
]
export const DEFAULT_PALETTE: PaletteId = 'bot-mi'
