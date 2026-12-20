import '@fontsource/be-vietnam-pro/800.css'
import { Share2 } from 'lucide-react'
import { DanceHero } from '../components/DanceHero'
import { Mascot, type Mood } from '../components/Mascot'
import { SettingsButton } from '../components/SettingsButton'
import { useEffect, useRef, useState } from 'react'
import { Link } from 'react-router-dom'
import { StartButton } from '../components/Layout'
import { useAlo } from '../lib/useAlo'
import './landing.css'

function Mark() {
  return <img src="/mascot/vui.svg" alt="" width={34} height={34} />
}

const C4 = '.......' + '.......' + '...b...' + '..ab...' + '..aab..' + '.abba..'
const Board = () => (
  <div className="lp-attach" aria-label="Bàn cờ Thả 4">
    <div className="lp-c4">{[...C4].map((c, i) => <i key={i} className={c === '.' ? '' : c} />)}</div>
  </div>
)

type Topic = { q: string; mood: Mood; a: (string | 'board')[] }
const TOPICS: Topic[] = [
  {
    q: 'Kể nghe coi',
    mood: 'cuoi',
    a: [
      'dễ lắm: bấm Bắt đầu là tui ghép bồ với một người ngẫu nhiên đang online',
      'hợp thì tám tiếp, chán thì rủ chơi game, hông hợp thì bấm Next qua người khác',
    ],
  },
  {
    q: 'Có an toàn hông?',
    mood: 'nhay',
    a: [
      'không tên, không ảnh, không số điện thoại. người lạ chỉ thấy chữ bồ gõ thôi',
      'server không lưu tin nhắn, lịch sử nằm trên máy bồ',
      'gặp ai kỳ cục thì bấm lá cờ báo cáo, hai người không bao giờ bị ghép lại',
      'à, chỉ dành cho 18+ nha',
    ],
  },
  {
    q: 'Có game gì?',
    mood: 'yeu',
    a: ['4 trò chơi ngay trong khung chat: Cờ ca-rô, Thả 4, Oẳn tù tì, Bạn chọn cái nào', 'board', 'thua thì kể một bí mật, luật tự đặt 😏'],
  },
  { q: 'Có tốn tiền hông?', mood: 'ngacnhien', a: ['hông, hiện tại free hết nha'] },
]

type Msg = { id: number; from: 'bot' | 'me'; body: string }

export default function Landing() {
  useAlo() // open the socket early so the first match is quick
  const [msgs, setMsgs] = useState<Msg[]>([])
  const [asked, setAsked] = useState<string[]>([])
  const [typing, setTyping] = useState(false)
  const [mood, setMood] = useState<Mood>('vui')
  const [copied, setCopied] = useState(false)
  const end = useRef<HTMLDivElement>(null)
  const timers = useRef<number[]>([])

  useEffect(() => () => timers.current.forEach(clearTimeout), [])
  useEffect(() => {
    if (msgs.length) end.current?.scrollIntoView({ behavior: 'smooth', block: 'nearest' })
  }, [msgs.length, typing])

  const ask = (t: Topic) => {
    if (typing) return
    const base = Date.now()
    setAsked((a) => [...a, t.q])
    setMsgs((m) => [...m, { id: base, from: 'me', body: t.q }])
    setTyping(true)
    setMood('ngacnhien')
    t.a.forEach((body, i) => {
      timers.current.push(
        window.setTimeout(() => {
          setMsgs((m) => [...m, { id: base + i + 1, from: 'bot', body }])
          setMood(t.mood)
          if (i === t.a.length - 1) {
            setTyping(false)
            timers.current.push(window.setTimeout(() => setMood('vui'), 4000))
          }
        }, 650 + i * 750),
      )
    })
  }

  const share = async () => {
    const data = { title: 'lo1234', text: 'lô? gì đấy', url: location.origin }
    try {
      if (navigator.share) await navigator.share(data)
      else {
        await navigator.clipboard.writeText(data.url)
        setCopied(true)
        setTimeout(() => setCopied(false), 2000)
      }
    } catch {
      /* cancelled */
    }
  }

  const intro = ['sông sâu nước chảy đá mòn', 'khi xưa còn nhỏ, sau này lớn lên']
  const all: Msg[] = [...intro.map((body, i) => ({ id: -1 - i, from: 'bot' as const, body })), ...msgs]
  const left = TOPICS.filter((t) => !asked.includes(t.q))

  return (
    <div className="lp">
      <div className="lp-col">
        <header className="lp-nav">
          <Link to="/" className="lp-brand"><Mark />lo1234</Link>
          <div className="lp-nav-r">
            <SettingsButton />
            <button className="icon-btn" onClick={share} aria-label="Chia sẻ lo1234"><Share2 size={20} /></button>
          </div>
        </header>
      </div>

      <main className="lp-main lp-col">
        <div className="lp-hero">
          {mood === 'vui' ? <DanceHero size={132} className="lp-mascot" /> : <Mascot mood={mood} size={132} bob className="lp-mascot" />}
          <h1 className="lp-h1">
            <span className="alo">lô?</span>
            <span className="q">gì đấy</span>
          </h1>
        </div>

        <div className="lp-convo" aria-live="polite">
          {all.map((m, i) => {
            const next = all[i + 1]
            const lastOfRun = !(next && next.from === m.from) && !(typing && m.from === 'bot' && !next)
            const firstOfRun = all[i - 1]?.from !== m.from
            if (m.body === 'board') return <Board key={m.id} />
            return (
              <div
                key={m.id}
                className={`brow ${m.from === 'me' ? 'me' : 'them'} ${lastOfRun ? 'last' : ''} in`}
                style={m.id < 0 ? { animationDelay: `${150 + -(m.id + 1) * 350}ms` } : undefined}
              >
                {m.from === 'bot' && <span className="av xs lp-bot">{lastOfRun ? <img src="/mascot/vui.svg" alt="" /> : null}</span>}
                <div className={`bubble ${firstOfRun ? '' : 'joinTop'} ${lastOfRun ? '' : 'joinBottom'}`}>{m.body}</div>
              </div>
            )
          })}
          {typing && (
            <div className="brow them last in">
              <span className="av xs lp-bot"><img src="/mascot/ngacnhien.svg" alt="" /></span>
              <div className="bubble"><span className="typing" aria-label="đang gõ"><i /><i /><i /></span></div>
            </div>
          )}
          <div ref={end} />
        </div>

        <div className="lp-replies">
          {left.map((t) => (
            <button key={t.q} className="lp-chip" onClick={() => ask(t)} disabled={typing}>{t.q}</button>
          ))}
          <span onMouseEnter={() => !typing && setMood('yeu')} onMouseLeave={() => !typing && setMood('vui')} style={{ display: 'contents' }}>
            <StartButton className="lp-chip go" label="Bắt đầu">Bắt đầu</StartButton>
          </span>
        </div>
      </main>

      <div className="lp-col">
        <footer className="lp-foot">
          <Link to="/dieu-khoan">Điều khoản</Link>
          <Link to="/rieng-tu">Quyền riêng tư</Link>
          <a href="mailto:hotro@lo1234.vn">Hỗ trợ</a>
          <span>© {new Date().getFullYear()} lo1234 · 18+</span>
        </footer>
      </div>
      {copied && <div className="lp-toast" role="status">Đã copy link</div>}
    </div>
  )
}
