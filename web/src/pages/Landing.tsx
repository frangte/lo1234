import '@fontsource/be-vietnam-pro/800.css'
import { Gamepad2, MessageSquare, Share2, SkipForward } from 'lucide-react'
import { DanceHero } from '../components/DanceHero'
import { Mascot, type Mood } from '../components/Mascot'
import { SettingsButton } from '../components/SettingsButton'
import { useState } from 'react'
import { Link } from 'react-router-dom'
import { StartButton } from '../components/Layout'
import { useAlo } from '../lib/useAlo'
import './landing.css'

function Mark() {
  return <img src="/mascot/vui.svg" alt="" width={34} height={34} />
}

type Msg = { id: number; from: 'bot' | 'me'; body: string }

const FEATURES = [
  { icon: MessageSquare, text: 'Chỉ nhắn chữ, hông cần đăng ký' },
  { icon: Gamepad2, text: 'Có game chơi chung' },
  { icon: SkipForward, text: 'Chán thì té, tìm người khác' },
]

export default function Landing() {
  useAlo() // open the socket early so the first match is quick
  const [mood, setMood] = useState<Mood>('vui')
  const [copied, setCopied] = useState(false)

  const share = async () => {
    const data = { title: 'lô1234', text: 'lô? chat random đại đại, phiến phiến với người lạ', url: location.origin }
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

  const intro = ['sông sâu nước chảy đá mòn', 'hồi xưa còn nhỏ, sau này lớn lên']
  const all: Msg[] = [...intro.map((body, i) => ({ id: -1 - i, from: 'bot' as const, body })), { id: -9, from: 'me', body: 'má, khùng...' }]

  return (
    <div className="lp">
      <div className="lp-col">
        <header className="lp-nav">
          <Link to="/" className="lp-brand"><Mark />lô1234</Link>
          <div className="lp-nav-r">
            <SettingsButton />
            <button className="icon-btn" onClick={share} aria-label="Chia sẻ lô1234"><Share2 size={20} /></button>
          </div>
        </header>
      </div>

      <main className="lp-main lp-col">
        <div className="lp-hero">
          {mood === 'vui' ? <DanceHero size={132} className="lp-mascot" /> : <Mascot mood={mood} size={132} bob className="lp-mascot" />}
          <h1 className="lp-h1">
            <span className="alo">lô?</span>
            <span className="q">chat random đại đại,<br />phiến phiến với người lạ</span>
          </h1>
        </div>

        <div className="lp-convo">
          {all.map((m, i) => {
            const firstOfRun = all[i - 1]?.from !== m.from
            const lastOfRun = all[i + 1]?.from !== m.from
            return (
              <div key={m.id} className={`brow ${m.from === 'me' ? 'me' : 'them'} ${lastOfRun ? 'last' : ''} in`} style={{ animationDelay: `${150 + i * 350 + (m.from === 'me' ? 350 : 0)}ms` }}>
                {m.from === 'bot' && <span className="av xs lp-bot">{lastOfRun ? <img src="/mascot/vui.svg" alt="" /> : null}</span>}
                <div className={`bubble ${firstOfRun ? '' : 'joinTop'} ${lastOfRun ? '' : 'joinBottom'}`}>{m.body}</div>
              </div>
            )
          })}
        </div>

        <div className="lp-start">
          <span onMouseEnter={() => setMood('yeu')} onMouseLeave={() => setMood('vui')} style={{ display: 'contents' }}>
            <StartButton className="lp-chip go" label="Bắt đầu">Bắt đầu</StartButton>
          </span>
          <p className="lp-agree">
            Bấm Bắt đầu là bồ đồng ý với <Link to="/dieu-khoan">Điều khoản</Link> và <Link to="/rieng-tu">Quyền riêng tư</Link>.
          </p>
          <ul className="lp-feats">
            {FEATURES.map(({ icon: Icon, text }) => (
              <li key={text}><Icon size={22} strokeWidth={1.8} aria-hidden="true" />{text}</li>
            ))}
          </ul>
        </div>
      </main>

      <div className="lp-col">
        <footer className="lp-foot">
          <Link to="/dieu-khoan">Điều khoản</Link>
          <Link to="/rieng-tu">Quyền riêng tư</Link>
          <a href="mailto:hotro@lo1234.vn">Hỗ trợ</a>
          <span>© {new Date().getFullYear()} lô1234 · 18+</span>
        </footer>
      </div>
      {copied && <div className="lp-toast" role="status">Đã copy link</div>}
    </div>
  )
}
