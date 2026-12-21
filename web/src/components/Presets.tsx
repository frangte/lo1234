// Tap-to-send messages. The lists come from backend/internal/presets/presets.json.
import { Dices } from 'lucide-react'
import { useMemo, useState } from 'react'
import { alo, type State } from '../lib/alo'

function pick<T>(list: T[], n: number): T[] {
  const a = [...list]
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1))
    ;[a[i], a[j]] = [a[j], a[i]]
  }
  return a.slice(0, n)
}

/** Conversation starters until I've said something, then quick replies when toggled open. */
export function PresetChips({ s, quick }: { s: State; quick: boolean }) {
  const [seed, setSeed] = useState(0)
  const saidSomething = s.lines.some((l) => l.from === 'me')
  const openers = useMemo(() => pick(s.presets.goi_chuyen, 3), [s.presets.goi_chuyen, seed]) // eslint-disable-line react-hooks/exhaustive-deps
  const list = saidSomething ? (quick ? s.presets.tra_loi_nhanh : []) : openers
  if (!list.length) return null
  return (
    <div className="chips" role="group" aria-label={saidSomething ? 'Trả lời nhanh' : 'Gợi chuyện'}>
      {!saidSomething && (
        <button className="chip icon" aria-label="Đổi câu khác" title="Đổi câu khác" onClick={() => setSeed((x) => x + 1)}>
          <Dices size={16} />
        </button>
      )}
      {list.map((t) => (
        <button key={t} className="chip" onClick={() => alo.say(t)}>{t}</button>
      ))}
    </div>
  )
}
