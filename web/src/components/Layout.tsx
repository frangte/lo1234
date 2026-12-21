import { useState } from 'react'
import { Link, Outlet, useNavigate } from 'react-router-dom'
import { alo } from '../lib/alo'
import { ageOk, setAgeOk } from '../lib/storage'
import { useAlo } from '../lib/useAlo'

export default function Layout() {
  const s = useAlo()
  // No tab bar: like a messenger, the inbox is home and every screen has a back button.
  return (
    <div className="shell">
      <div className="main">
        <Outlet />
      </div>
      {s.toast && <div className="toast" role="status">{s.toast}</div>}
    </div>
  )
}

/** Any "start chatting" control: shows the 18+ dialog the first time, then goes to /chat and searches. */
export function StartButton({
  className,
  children,
  label,
  action,
}: {
  className: string
  children: React.ReactNode
  label?: string
  /** What to do after the 18+ check; default: look for a stranger. */
  action?: () => void
}) {
  const nav = useNavigate()
  const [gate, setGate] = useState(false)
  const go = () => {
    nav('/chat')
    if (action) action()
    else alo.find()
  }
  return (
    <>
      <button className={className} aria-label={label} title={label} onClick={() => (ageOk() ? go() : setGate(true))}>
        {children}
      </button>
      {gate && (
        <div className="scrim" onClick={() => setGate(false)}>
          <div className="dialog" role="dialog" aria-modal="true" aria-labelledby="age-t" onClick={(e) => e.stopPropagation()}>
            <div className="hd">
              <h2 id="age-t">Bồ đủ 18 tuổi chưa?</h2>
              <p>
                lo1234 chỉ dành cho người từ 18 tuổi. Bấm tiếp là bồ đồng ý với{' '}
                <Link to="/dieu-khoan" style={{ textDecoration: 'underline' }} onClick={() => setGate(false)}>Điều khoản</Link> và{' '}
                <Link to="/rieng-tu" style={{ textDecoration: 'underline' }} onClick={() => setGate(false)}>Quyền riêng tư</Link>.
              </p>
            </div>
            <div className="opts">
              <button
                onClick={() => {
                  setAgeOk()
                  setGate(false)
                  go()
                }}
              >
                Đủ 18 rồi, vô thôi
              </button>
              <button className="quiet" onClick={() => setGate(false)}>Chưa đủ</button>
            </div>
          </div>
        </div>
      )}
    </>
  )
}

export function TopBar({ start, title, end, left }: { start?: React.ReactNode; title: React.ReactNode; end?: React.ReactNode; left?: boolean }) {
  return (
    <header className={`topbar ${left ? 'left' : ''}`}>
      <div>{start}</div>
      <div className="title">{title}</div>
      <div className="end">{end}</div>
    </header>
  )
}
