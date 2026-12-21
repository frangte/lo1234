// Moderator page: read reports, ban or dismiss, lift bans. Needs the server's ADMIN_TOKEN.
import { useCallback, useEffect, useState } from 'react'
import { apiBase } from '../lib/alo'

type Line = { from: 'reporter' | 'reported'; text: string; at: string }
type Report = { id: string; at: string; reason?: string; reportedCid: string; reportedIp: string; transcript: Line[] | null }
type Item = { report: Report; times: number; banned: boolean; done?: { action: string; at: string } }
type Ban = { key: string; until: string; reason?: string; at: string }

const TOKEN_KEY = 'alo.adminToken'
const readToken = () => {
  try {
    return localStorage.getItem(TOKEN_KEY) ?? ''
  } catch {
    return ''
  }
}
const time = (s: string) => new Date(s).toLocaleString('vi-VN', { dateStyle: 'short', timeStyle: 'short' })
const forever = (s: string) => new Date(s).getFullYear() > new Date().getFullYear() + 50

export default function Admin() {
  const [token, setToken] = useState(readToken)
  const [draft, setDraft] = useState('')
  const [items, setItems] = useState<Item[]>([])
  const [bans, setBans] = useState<Ban[]>([])
  const [showDone, setShowDone] = useState(false)
  const [err, setErr] = useState('')
  const [busy, setBusy] = useState('')

  const call = useCallback(
    async (path: string, body?: unknown) => {
      const r = await fetch(`${apiBase()}${path}`, {
        method: body ? 'POST' : 'GET',
        headers: { Authorization: `Bearer ${token}`, ...(body ? { 'Content-Type': 'application/json' } : {}) },
        body: body ? JSON.stringify(body) : undefined,
      })
      if (r.status === 401) throw new Error('Sai mã quản trị')
      if (!r.ok) throw new Error(`Lỗi ${r.status}`)
      return r.json()
    },
    [token],
  )

  const load = useCallback(async () => {
    if (!token) return
    try {
      setErr('')
      const [it, bn] = await Promise.all([call('/api/admin/reports?limit=500'), call('/api/admin/bans')])
      setItems(it ?? [])
      setBans(bn ?? [])
    } catch (e) {
      setErr((e as Error).message)
    }
  }, [token, call])

  useEffect(() => {
    void load()
  }, [load])

  const act = async (id: string, action: 'ignore' | 'ban', days = 0) => {
    setBusy(id)
    try {
      await call('/api/admin/resolve', { report: id, action, days })
      await load()
    } catch (e) {
      setErr((e as Error).message)
    }
    setBusy('')
  }
  const unban = async (key: string) => {
    try {
      await call('/api/admin/unban', { key })
      await load()
    } catch (e) {
      setErr((e as Error).message)
    }
  }

  if (!token)
    return (
      <main className="admin">
        <h1>Kiểm duyệt</h1>
        <form
          className="nt-form"
          onSubmit={(e) => {
            e.preventDefault()
            try {
              localStorage.setItem(TOKEN_KEY, draft)
            } catch {
              /* private mode: keep it in memory only */
            }
            setToken(draft)
          }}
        >
          <input type="password" placeholder="Mã quản trị (ADMIN_TOKEN)" value={draft} onChange={(e) => setDraft(e.target.value)} autoFocus />
          <button className="btn solid" disabled={!draft}>Vào</button>
        </form>
      </main>
    )

  const open = items.filter((i) => !i.done)
  const list = showDone ? items : open
  return (
    <main className="admin">
      <header>
        <h1>Kiểm duyệt</h1>
        <span className="mut">{open.length} báo cáo chờ xử lý</span>
        <span style={{ flex: 1 }} />
        <button className="btn" onClick={() => void load()}>Tải lại</button>
        <button
          className="btn"
          onClick={() => {
            try {
              localStorage.removeItem(TOKEN_KEY)
            } catch {
              /* ignore */
            }
            setToken('')
          }}
        >
          Thoát
        </button>
      </header>
      {err && <p className="admin-err">{err}</p>}

      <label className="admin-toggle">
        <input type="checkbox" checked={showDone} onChange={(e) => setShowDone(e.target.checked)} /> Hiện cả báo cáo đã xử lý
      </label>
      {list.length === 0 && <p className="mut">Không có báo cáo nào {showDone ? '' : 'chờ xử lý'} 🎉</p>}

      {list.map(({ report: r, times, banned, done }) => (
        <article key={r.id} className={`admin-card ${done ? 'done' : ''}`}>
          <div className="meta">
            <b>{r.reason || 'Không ghi lý do'}</b>
            <span className="mut">{time(r.at)}</span>
            <span className="mut">· bị báo cáo {times} lần</span>
            {banned && <span className="tag">đang bị khoá</span>}
            {done && <span className="tag">{done.action === 'ban' ? 'đã khoá' : 'đã bỏ qua'}</span>}
          </div>
          <div className="transcript">
            {(r.transcript ?? []).length === 0 && <p className="mut">Chưa ai nhắn gì.</p>}
            {(r.transcript ?? []).map((l, i) => (
              <p key={i} className={l.from}>
                <b>{l.from === 'reported' ? 'Bị báo cáo' : 'Người báo'}:</b> {l.text}
              </p>
            ))}
          </div>
          {!done && (
            <div className="acts">
              <button className="btn" disabled={busy === r.id} onClick={() => void act(r.id, 'ignore')}>Bỏ qua</button>
              <button className="btn" disabled={busy === r.id} onClick={() => void act(r.id, 'ban', 1)}>Khoá 1 ngày</button>
              <button className="btn" disabled={busy === r.id} onClick={() => void act(r.id, 'ban', 7)}>Khoá 7 ngày</button>
              <button className="btn danger" disabled={busy === r.id} onClick={() => void act(r.id, 'ban', 0)}>Khoá vĩnh viễn</button>
            </div>
          )}
          <small className="mut">Thiết bị {r.reportedCid.slice(0, 8)}… · IP {r.reportedIp || '?'}</small>
        </article>
      ))}

      <h2>Đang bị khoá ({bans.length})</h2>
      {bans.map((b) => (
        <div key={b.key} className="admin-ban">
          <span>
            <b>{b.key.startsWith('ip:') ? 'IP ' + b.key.slice(3) : 'Thiết bị ' + b.key.slice(4, 12) + '…'}</b>
            <span className="mut"> · {forever(b.until) ? 'vĩnh viễn' : 'tới ' + time(b.until)}</span>
          </span>
          <button className="btn" onClick={() => void unban(b.key)}>Gỡ khoá</button>
        </div>
      ))}
    </main>
  )
}
