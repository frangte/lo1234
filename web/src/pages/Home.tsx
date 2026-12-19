import { useAlo } from '../lib/useAlo'

export function OnlineCount() {
  const s = useAlo()
  return (
    <span className="mut" style={{ fontSize: 13, display: 'inline-flex', alignItems: 'center', gap: 6, paddingRight: 8 }}>
      <span className={`dot ${s.connected ? '' : 'off'}`} /> {s.online.toLocaleString('vi-VN')}
      <span className="hide-sm">đang on</span>
    </span>
  )
}
