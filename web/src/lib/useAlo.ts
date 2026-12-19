import { useEffect, useSyncExternalStore } from 'react'
import { alo } from './alo'

export function useAlo() {
  useEffect(() => alo.connect(), [])
  return useSyncExternalStore(alo.subscribe, alo.getState)
}

export function flag(cc: string): string {
  if (!/^[A-Z]{2}$/.test(cc)) return '🌏'
  return String.fromCodePoint(...[...cc].map((c) => 0x1f1e6 + c.charCodeAt(0) - 65))
}

export function timeAgo(ts: number): string {
  const s = Math.floor((Date.now() - ts) / 1000)
  if (s < 60) return 'vừa xong'
  if (s < 3600) return `${Math.floor(s / 60)} phút trước`
  if (s < 86400) return `${Math.floor(s / 3600)} tiếng trước`
  return `${Math.floor(s / 86400)} ngày trước`
}
