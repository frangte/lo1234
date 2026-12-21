// "Phòng riêng": make a link, send it to a friend, chat when they open it.
import { Copy, Share2 } from 'lucide-react'
import { useState } from 'react'
import { Navigate, useParams } from 'react-router-dom'
import { alo, type State } from '../lib/alo'
import { StartButton } from './Layout'
import { Mascot } from './Mascot'

export const roomLink = (code: string) => `${window.location.origin}/r/${code}`

/** Shown on the idle screen while my room waits for a friend. */
export function RoomPanel({ s }: { s: State }) {
  const [copied, setCopied] = useState(false)
  if (!s.room) return null
  const link = roomLink(s.room.code)
  const copy = async () => {
    try {
      await navigator.clipboard.writeText(link)
      setCopied(true)
      setTimeout(() => setCopied(false), 1800)
    } catch {
      /* clipboard blocked: the link is on screen to copy by hand */
    }
  }
  const canShare = typeof navigator.share === 'function'
  return (
    <div className="room-panel" aria-live="polite">
      <b>Phòng riêng đã sẵn sàng</b>
      <p className="mut">Gửi link này cho bạn. Bạn bấm vào là hai bồ vô tám liền. Link dùng một lần, mở trong 30 phút.</p>
      <div className="room-link">
        <span>{link.replace(/^https?:\/\//, '')}</span>
      </div>
      <p className="mut" style={{ fontSize: 13 }}>Mã phòng: <b className="room-code">{s.room.code}</b></p>
      <div className="room-acts">
        <button className="btn solid" onClick={() => void copy()}><Copy size={16} /> {copied ? 'Đã chép!' : 'Chép link'}</button>
        {canShare && (
          <button className="btn" onClick={() => void navigator.share({ title: 'lo1234', text: 'Vô tám với mình nè', url: link }).catch(() => {})}>
            <Share2 size={16} /> Gửi
          </button>
        )}
        <button className="btn" onClick={() => alo.cancelRoom()}>Huỷ phòng</button>
      </div>
      <p className="mut" style={{ fontSize: 13 }}>Đang chờ bạn vô…</p>
    </div>
  )
}

/** /r/:code — the page a friend lands on from the link. */
export function JoinRoom() {
  const { code = '' } = useParams()
  if (!/^[A-Za-z0-9]{6}$/.test(code)) return <Navigate to="/" replace />
  return (
    <div className="center">
      <Mascot mood="vui" size={112} bob />
      <h2>Có người rủ bồ vô phòng riêng</h2>
      <p>Vô là tám liền với người gửi link, không ghép người lạ.</p>
      <StartButton className="btn solid lg" action={() => alo.joinRoom(code)}>Vô phòng</StartButton>
    </div>
  )
}
