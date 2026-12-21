// Panel of animated muffin stickers, above the composer.
import { X } from 'lucide-react'
import { alo, STICKERS } from '../lib/alo'
import { LottieView } from './LottieView'

export function StickerPanel({ onClose }: { onClose: () => void }) {
  return (
    <div className="stickers" role="dialog" aria-label="Sticker muffin">
      <div className="hd">
        <b>Sticker muffin</b>
        <button className="icon-btn" aria-label="Đóng" onClick={onClose}><X size={18} /></button>
      </div>
      <div className="grid">
        {STICKERS.map((s) => (
          <button
            key={s.id}
            aria-label={s.name}
            title={s.name}
            onClick={() => {
              alo.sticker(s.id)
              onClose()
            }}
          >
            <LottieView src={`/lottie/${s.id}.json`} size={64} />
            <small>{s.name}</small>
          </button>
        ))}
      </div>
    </div>
  )
}
