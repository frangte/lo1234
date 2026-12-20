import type { Sound } from '../../../shared/alo'

/** Notification sounds (public/sounds). On by default; the setting lives on this device. */
const KEY = 'alo.sound'
const cache: Partial<Record<Sound, HTMLAudioElement>> = {}

export function soundOn(): boolean {
  try {
    return localStorage.getItem(KEY) !== '0'
  } catch {
    return true
  }
}

export function setSoundOn(on: boolean) {
  try {
    localStorage.setItem(KEY, on ? '1' : '0')
  } catch {
    /* storage blocked */
  }
}

export function playSound(s: Sound) {
  if (!soundOn()) return
  const a = (cache[s] ??= new Audio(`/sounds/${s}.mp3`))
  a.volume = s === 'msg' ? 0.6 : 0.8
  a.currentTime = 0
  a.play().catch(() => {
    /* not allowed before the user interacts with the page */
  })
}
