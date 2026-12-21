import { Ghost } from 'lucide-react'
import { useEffect, useRef, useState } from 'react'
import type { ChatLine } from '../lib/storage'
import { REACTIONS, STICKERS } from '../lib/alo'
import { LottieView } from './LottieView'

const hhmm = (ts: number) => new Date(ts).toLocaleTimeString('vi-VN', { hour: '2-digit', minute: '2-digit' })

type Peer = { name: string; avatar: React.ReactNode }
export const STRANGER: Peer = { name: 'Người lạ', avatar: <Ghost size={15} /> }

/** Messages as DM bubbles: mine on the right, theirs on the left with the avatar on the last bubble of a run. */
export function Thread({
  lines,
  peer,
  typing,
  top,
  bottom,
  onReact,
}: {
  /** Double-tap / double-click a message for ❤️, long-press / right-click for the others. Omit to make the thread read-only. */
  onReact?: (id: string, emoji: string) => void
  lines: ChatLine[]
  peer: Peer
  typing?: boolean
  top?: React.ReactNode
  bottom?: React.ReactNode
}) {
  const ref = useRef<HTMLDivElement>(null)
  const [picker, setPicker] = useState<string | null>(null)
  const tap = useRef<{ id: string; at: number }>({ id: '', at: 0 })
  const hold = useRef<ReturnType<typeof setTimeout> | undefined>(undefined)
  useEffect(() => {
    if (!picker) return
    const close = () => setPicker(null)
    window.addEventListener('pointerdown', close)
    return () => window.removeEventListener('pointerdown', close)
  }, [picker])
  // Our own double-tap: dblclick isn't reliable on phones.
  const gestures = (id: string) =>
    onReact
      ? {
          onPointerDown: (e: React.PointerEvent) => {
            if (e.pointerType !== 'mouse') hold.current = setTimeout(() => setPicker(id), 450)
          },
          onPointerUp: () => {
            clearTimeout(hold.current)
            const now = Date.now()
            if (tap.current.id === id && now - tap.current.at < 320) {
              tap.current = { id: '', at: 0 }
              onReact(id, REACTIONS[0])
            } else tap.current = { id, at: now }
          },
          onPointerLeave: () => clearTimeout(hold.current),
          onPointerCancel: () => clearTimeout(hold.current),
          onContextMenu: (e: React.MouseEvent) => {
            e.preventDefault()
            setPicker(id)
          },
        }
      : {}
  const count = useRef(lines.length)
  useEffect(() => {
    const el = ref.current
    if (el) el.scrollTo({ top: el.scrollHeight, behavior: lines.length - count.current > 3 ? 'auto' : 'smooth' })
    count.current = lines.length
  }, [lines.length, typing, bottom])

  // When the box gets shorter (the phone keyboard opens), stay pinned to the newest message.
  const atBottom = useRef(true)
  useEffect(() => {
    const el = ref.current
    if (!el || typeof ResizeObserver === 'undefined') return
    const onScroll = () => {
      atBottom.current = el.scrollHeight - el.scrollTop - el.clientHeight < 80
    }
    const ro = new ResizeObserver(() => {
      if (atBottom.current) el.scrollTop = el.scrollHeight
    })
    el.addEventListener('scroll', onScroll, { passive: true })
    ro.observe(el)
    return () => {
      el.removeEventListener('scroll', onScroll)
      ro.disconnect()
    }
  }, [])

  const GAP = 5 * 60_000
  const lastStickers = new Set(lines.filter((l) => l.sticker).slice(-3).map((l) => l.id))
  return (
    <div className="scroll dm" ref={ref} aria-live="polite">
      {top}
      {lines.map((l, i) => {
        if (l.from === 'sys') return <div key={l.id} className="sys">{l.text}</div>
        const prev = lines[i - 1]
        const next = lines[i + 1]
        const newTime = !prev || prev.from === 'sys' || l.ts - prev.ts > GAP
        const sameAsPrev = !newTime && prev?.from === l.from
        const sameAsNext = (!!next && next.from === l.from && next.ts - l.ts <= GAP) || (!next && !!typing && l.from === 'them')
        const me = l.from === 'me'
        const shape = `${sameAsPrev ? 'joinTop' : ''} ${sameAsNext ? 'joinBottom' : ''}`
        return (
          <div key={l.id}>
            {newTime && <div className="stamp">{hhmm(l.ts)}</div>}
            <div className={`brow ${me ? 'me' : 'them'} ${sameAsNext ? '' : 'last'}`}>
              {!me && <span className="av xs">{sameAsNext ? null : peer.avatar}</span>}
              <div className="bwrap" {...gestures(l.id)}>
              {picker === l.id && onReact && (
                <div className="react-pick" role="menu" aria-label="Thả cảm xúc" onPointerDown={(e) => e.stopPropagation()}>
                  {REACTIONS.map((r) => (
                    <button
                      key={r}
                      role="menuitem"
                      className={l.reacts?.me === r ? 'on' : ''}
                      onClick={() => {
                        onReact(l.id, r)
                        setPicker(null)
                      }}
                    >
                      {r}
                    </button>
                  ))}
                </div>
              )}
              {l.sticker ? (
                <div className="sticker" role="img" aria-label={`Sticker muffin: ${STICKERS.find((s) => s.id === l.sticker)?.name ?? ''}`}>
                  {/* only the newest few keep looping, so a long chat doesn't animate forever */}
                  <LottieView src={`/lottie/${l.sticker}.json`} size={120} loop={lastStickers.has(l.id)} />
                </div>
              ) : (
                <div className={`bubble ${shape} ${l.status === 'failed' ? 'failed' : ''}`}>{l.text}</div>
              )}
              {(l.reacts?.me || l.reacts?.them) && (
                <button
                  className="reacts"
                  aria-label={`Cảm xúc: ${[l.reacts.them, l.reacts.me].filter(Boolean).join(' ')}`}
                  onClick={() => l.reacts?.me && onReact?.(l.id, l.reacts.me)}
                  title={l.reacts.me ? 'Bấm để gỡ cảm xúc của bồ' : undefined}
                >
                  {l.reacts.them && <span>{l.reacts.them}</span>}
                  {l.reacts.me && l.reacts.me !== l.reacts.them && <span>{l.reacts.me}</span>}
                  {l.reacts.me && l.reacts.them && l.reacts.me === l.reacts.them && <small>2</small>}
                </button>
              )}
              </div>
            </div>
            {me && l.status === 'sending' && !sameAsNext && <div className="bnote">Đang gửi…</div>}
            {me && l.status === 'failed' && <div className="bnote err">Chưa gửi được</div>}
          </div>
        )
      })}
      {typing && (
        <div className="brow them last">
          <span className="av xs">{peer.avatar}</span>
          <div className="bubble"><span className="typing" aria-label={`${peer.name} đang gõ`}><i /><i /><i /></span></div>
        </div>
      )}
      {bottom}
    </div>
  )
}

/** Reply box: avatar, auto-growing textarea, send button. Enter sends, Shift+Enter makes a new line. */
export function Composer({
  placeholder,
  disabled,
  onSend,
  onTyping,
  autoFocus,
  leading,
}: {
  leading?: React.ReactNode
  placeholder: string
  disabled?: boolean
  onSend: (text: string) => void
  onTyping?: (on: boolean) => void
  autoFocus?: boolean
}) {
  const area = useRef<HTMLTextAreaElement>(null)
  const typingOn = useRef(false)
  const timer = useRef<number | undefined>(undefined)

  useEffect(() => {
    if (autoFocus && window.matchMedia('(pointer: fine)').matches) area.current?.focus()
  }, [autoFocus])

  const stop = () => {
    window.clearTimeout(timer.current)
    if (typingOn.current) {
      typingOn.current = false
      onTyping?.(false)
    }
  }
  const grow = () => {
    const el = area.current
    if (!el) return
    el.style.height = 'auto'
    el.style.height = Math.min(el.scrollHeight, 140) + 'px'
  }
  const send = () => {
    const el = area.current
    if (!el || !el.value.trim() || disabled) return
    onSend(el.value)
    el.value = ''
    grow()
    stop()
    el.focus()
  }

  return (
    <form className="composer" onSubmit={(e) => (e.preventDefault(), send())}>
      <div className={`pill ${leading ? 'has-lead' : ''}`}>
        {leading}
        <textarea
          ref={area}
          rows={1}
          maxLength={1000}
          placeholder={placeholder}
          aria-label={placeholder}
          onInput={(e) => {
            grow()
            if (!onTyping) return
            if (!typingOn.current && e.currentTarget.value) {
              typingOn.current = true
              onTyping(true)
            }
            window.clearTimeout(timer.current)
            timer.current = window.setTimeout(stop, 2000)
          }}
          onKeyDown={(e) => {
            if (e.key === 'Enter' && !e.shiftKey && !e.nativeEvent.isComposing) {
              e.preventDefault()
              send()
            }
          }}
        />
        <button className="send" type="submit" disabled={disabled} aria-label="Gửi">Gửi</button>
      </div>
    </form>
  )
}
