// "Kết nối lại": becoming bồ quen with a stranger, and chatting with them again later.
import { HeartHandshake } from 'lucide-react'
import { useEffect, useState } from 'react'
import { useLocation, useNavigate } from 'react-router-dom'
import { alo, type State } from '../lib/alo'
import { useAlo } from '../lib/useAlo'

/** A friend invited me to chat again. Shown on every page. */
export function CallBanner() {
  const s = useAlo()
  const nav = useNavigate()
  const loc = useLocation()
  const c = s.call
  if (!c || c.from !== 'peer' || s.status === 'chatting') return null
  return (
    <div className="callbar" role="alertdialog" aria-label="Lời rủ tám lại">
      <span className="t">
        <b>{alo.friendName(c.pair)}</b> rủ tám lại
      </span>
      <span className="acts">
        <button className="btn" onClick={() => alo.declineCall()}>Thôi</button>
        <button
          className="btn solid"
          onClick={() => {
            if (loc.pathname !== '/chat') nav('/chat')
            alo.acceptCall()
          }}
        >
          Tám
        </button>
      </span>
    </div>
  )
}

/** The "bồ quen" list on the idle screen: who's online, and a button to chat again. */
export function FriendList() {
  const s = useAlo()
  const list = Object.values(s.friends).sort((a, b) => Number(!!s.friendOnline[b.pair]) - Number(!!s.friendOnline[a.pair]) || b.created - a.created)
  if (!list.length) return null
  return (
    <section className="friends" aria-label="Bồ quen">
      <h3>Bồ quen</h3>
      {list.map((f) => {
        const on = !!s.friendOnline[f.pair]
        const calling = s.call?.from === 'me' && s.call.pair === f.pair
        return (
          <div className="friend" key={f.pair}>
            <span className="em" aria-hidden>{f.emoji}</span>
            <span className="nm">
              <b>{f.name}</b>
              <small>
                <span className={`dot ${on ? '' : 'off'}`} /> {on ? 'đang on' : 'đang off'}
              </small>
            </span>
            {calling ? (
              <button className="btn" onClick={() => alo.declineCall()}>
                <span className="spinner" style={{ width: 14, height: 14, borderWidth: 2 }} /> Huỷ
              </button>
            ) : (
              <button className="btn solid" disabled={!on || !!s.call} onClick={() => alo.callFriend(f.pair)}>Rủ tám</button>
            )}
          </div>
        )
      })}
    </section>
  )
}

/** The "muốn tám tiếp" button in the chat header. Hidden when chatting with a friend. */
export function KeepButton({ s }: { s: State }) {
  if (s.peerPair) return null
  const done = s.keep === 'done' || s.keep === 'sent'
  return (
    <button
      className={`icon-btn ${done ? 'on' : ''}`}
      aria-label="Muốn tám tiếp"
      title={s.keep === 'done' ? 'Đã là bồ quen' : s.keep === 'sent' ? 'Đã rủ tám tiếp' : 'Muốn tám tiếp'}
      disabled={done}
      onClick={() => alo.keep()}
    >
      <HeartHandshake size={21} />
    </button>
  )
}

/** On the end screen: a last chance (2 minutes) to both say "muốn tám tiếp". */
export function KeepAfterEnd({ s }: { s: State }) {
  const [open, setOpen] = useState(true)
  useEffect(() => {
    const t = setTimeout(() => setOpen(false), 115_000)
    return () => clearTimeout(t)
  }, [])
  if (s.peerPair || s.end?.reason === 'report' || s.end?.reason === 'block' || s.keep === 'done') return null
  if (!open) return null
  if (s.keep === 'asked')
    return (
      <div className="keep-end">
        <span>Người lạ muốn tám tiếp với bồ 🤝</span>
        <button className="btn solid" onClick={() => alo.keep()}>Đồng ý</button>
      </div>
    )
  if (s.keep === 'sent') return <div className="keep-end mut">Đã rủ tám tiếp, chờ người lạ đồng ý…</div>
  return (
    <div className="keep-end">
      <span>Hợp cạ hông? Hai bồ cùng bấm là lần sau tám lại được.</span>
      <button className="btn" onClick={() => alo.keep()}><HeartHandshake size={18} /> Muốn tám tiếp</button>
    </div>
  )
}
