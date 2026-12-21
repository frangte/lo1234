/* eslint-disable @typescript-eslint/no-explicit-any */
import { Anchor, Circle, Grid3x3, Hand, Hash, Link2, Scale, VenetianMask, X, Zap } from 'lucide-react'
import { useEffect, useRef, useState } from 'react'
import { playSound } from '../../lib/sound'
import { LottieView } from '../LottieView'
import { alo, type GameKind } from '../../lib/alo'

/** hidden: no longer offered, but still shown if a game of it is running (older apps can still invite). */
export const GAMES: { kind: GameKind; name: string; desc: string; icon: React.ReactNode; hidden?: boolean }[] = [
  { kind: 'caro', name: 'Ca-rô 15×15', desc: 'Năm con thẳng hàng là thắng', icon: <Hash size={22} /> },
  { kind: 'ttt', name: 'Ca-rô 3×3', desc: 'Ba ô thẳng hàng là thắng', icon: <Grid3x3 size={22} /> },
  { kind: 'c4', name: 'Thả 4', desc: 'Thả quân, nối 4 viên', icon: <Circle size={22} /> },
  { kind: 'rps', name: 'Oẳn tù tì', desc: 'Búa, bao, kéo. Ra cùng lúc', icon: <Hand size={22} />, hidden: true },
  { kind: 'ttl', name: 'Hai thật một xạo', desc: 'Kể 3 điều về mình, 1 điều bịa. Đoán xem câu nào xạo', icon: <VenetianMask size={22} /> },
  { kind: 'wyr', name: 'Bạn chọn cái nào?', desc: 'Xem hai bồ hợp nhau cỡ nào', icon: <Scale size={22} /> },
  { kind: 'noitu', name: 'Nối từ', desc: 'Tiếng cuối của từ trước là tiếng đầu từ sau', icon: <Link2 size={22} /> },
  { kind: 'doanso', name: 'Đoán số', desc: 'Số bí mật từ 1 tới 100, ai trúng trước thắng', icon: <Hash size={22} />, hidden: true },
  { kind: 'nhanh', name: 'Ai nhanh hơn', desc: 'Màn hình xanh là bấm liền, 3 điểm thắng', icon: <Zap size={22} /> },
  { kind: 'tau', name: 'Bắn tàu', desc: 'Bắn chìm hết tàu đối thủ trước', icon: <Anchor size={22} /> },
]

/** Who the other player is: the stranger, or the muffin while waiting for one. */
const P = () => (alo.state.game?.solo ? 'Muffin' : 'Người lạ')
const p = () => (alo.state.game?.solo ? 'muffin' : 'người lạ')

export const gameName = (k: GameKind) => GAMES.find((g) => g.kind === k)?.name ?? k

/** Short status line for the bar above the chat. */
export function gameStatus(kind: GameKind, s: any): string {
  if (kind === 'ttt' || kind === 'c4' || kind === 'caro') {
    if (s.winner === 2) return 'Hoà rồi'
    if (s.winner === s.you) return 'Bồ thắng rồi 🏆'
    if (s.winner >= 0) return 'Bồ thua mất tiêu'
    return s.turn === s.you ? 'Tới lượt bồ' : `${P()} đang nghĩ…`
  }
  if (kind === 'noitu' || kind === 'doanso') {
    if (s.winner >= 0) return s.winner === s.you ? 'Bồ thắng ván này 🏆' : `${P()} thắng ván này`
    return s.turn === s.you ? 'Tới lượt bồ' : `${P()} đang nghĩ…`
  }
  if (kind === 'nhanh') {
    if (s.winner >= 0) return s.winner === s.you ? 'Bồ nhanh hơn 🏆' : `${P()} nhanh hơn`
    return `${s.score[s.you]} : ${s.score[1 - s.you]} · ván ${s.round}`
  }
  if (kind === 'tau') {
    if (s.winner >= 0) return s.winner === s.you ? 'Bồ bắn chìm hết rồi 🏆' : 'Tàu bồ chìm hết rồi'
    if (!s.playing) return s.ready ? `Chờ ${p()} xếp tàu…` : 'Xếp tàu rồi bấm Sẵn sàng'
    return s.turn === s.you ? 'Tới lượt bồ bắn' : `${P()} đang ngắm…`
  }
  if (kind === 'ttl') {
    if (s.phase === 'done') return s.winner === 2 ? 'Hoà rồi' : s.winner === s.you ? 'Bồ đoán trúng 🏆' : `${P()} đoán trúng`
    if (s.phase === 'write') return s.mine ? `Chờ ${p()} viết…` : 'Viết 3 câu về bồ, 1 câu xạo'
    return s.myGuess >= 0 ? `Chờ ${p()} đoán…` : 'Đoán câu nào xạo'
  }
  if (kind === 'rps') return `${s.score[s.you]} : ${s.score[1 - s.you]} · ${s.myChoice ? `chờ ${p()}` : 'tới bồ ra tay'}`
  return s.myChoice ? `Chờ ${p()} chọn…` : `Câu ${s.num} · tới bồ chọn`
}

export function GamePicker({ disabled, onPick, only }: { disabled: boolean; onPick: () => void; only?: GameKind[] }) {
  return (
    <div className="list">
      {GAMES.filter((g) => !g.hidden && (!only || only.includes(g.kind))).map((g) => (
        <button
          key={g.kind}
          disabled={disabled}
          onClick={() => {
            alo.inviteGame(g.kind)
            onPick()
          }}
        >
          <span className="ic">{g.icon}</span>
          <span>
            <b>{g.name}</b>
            <small>{g.desc}</small>
          </span>
        </button>
      ))}
    </div>
  )
}

/** The muffin cheering or sulking for a few seconds when a game or round is won or lost. */
function ResultOverlay({ state }: { state: any }) {
  const [show, setShow] = useState<'win' | 'lose' | null>(null)
  const prev = useRef<number | undefined>(state.winner)
  useEffect(() => {
    const w = state.winner
    if (typeof w === 'number' && w >= 0 && w !== 2 && w !== prev.current) {
      setShow(w === state.you ? 'win' : 'lose')
      const t = setTimeout(() => setShow(null), 3200)
      prev.current = w
      return () => clearTimeout(t)
    }
    prev.current = w
  }, [state.winner, state.you])
  if (!show) return null
  return (
    <button className={`game-result ${show}`} onClick={() => setShow(null)} aria-label="Đóng">
      <LottieView src={`/lottie/${show}.json`} size={190} />
      <b>{show === 'win' ? 'Bồ thắng rồi!' : 'Thua mất tiêu…'}</b>
      <span>{show === 'win' ? 'đỉnh của chóp 🏆' : 'ván sau gỡ lại nha'}</span>
    </button>
  )
}

export function GameBoard({ kind, state }: { kind: GameKind; state: any }) {
  return (
    <>
      <ResultOverlay state={state} />
      {kind === 'ttt' && <TicTacToe s={state} />}
      {kind === 'c4' && <ConnectFour s={state} />}
      {kind === 'caro' && <Caro s={state} />}
      {kind === 'rps' && <RockPaper s={state} />}
      {kind === 'wyr' && <WouldRather s={state} />}
      {kind === 'ttl' && <HaiThat key={state.phase === 'write' && !state.mine ? 'form' : 'play'} s={state} />}
      {kind === 'noitu' && <NoiTu s={state} />}
      {kind === 'doanso' && <DoanSo s={state} />}
      {kind === 'nhanh' && <Nhanh s={state} />}
      {kind === 'tau' && <BanTau s={state} />}
    </>
  )
}

function TurnBar({ s }: { s: any }) {
  const mine = s.winner === -1 && s.turn === s.you
  return <div className={`turn ${mine || s.winner === s.you ? 'mine' : ''}`}>{gameStatus('ttt', s)}</div>
}

function Rematch({ kind, s }: { kind: GameKind; s: any }) {
  if (s.winner < 0) return null
  return (
    <div style={{ display: 'flex', justifyContent: 'center', marginTop: 16 }}>
      <button className="btn solid" onClick={() => alo.inviteGame(kind)}>Phục thù</button>
    </div>
  )
}

function TicTacToe({ s }: { s: any }) {
  const myTurn = s.winner === -1 && s.turn === s.you
  const mark = (v: number) => (v === 0 ? <X size={44} strokeWidth={1.75} /> : v === 1 ? <Circle size={36} strokeWidth={2} /> : null)
  return (
    <>
      <TurnBar s={s} />
      <p className="mut" style={{ margin: '-4px 0 12px', textAlign: 'center', fontSize: 13 }}>Bồ đánh {s.you === 0 ? 'X' : 'O'}</p>
      <div className="ttt">
        {s.board.map((v: number, i: number) => (
          <button key={i} className={s.line?.includes(i) ? 'win' : ''} disabled={!myTurn || v !== -1} onClick={() => alo.move({ cell: i })} aria-label={`Ô ${i + 1}`}>
            {mark(v)}
          </button>
        ))}
      </div>
      <Rematch kind="ttt" s={s} />
    </>
  )
}

function ConnectFour({ s }: { s: any }) {
  const myTurn = s.winner === -1 && s.turn === s.you
  const isWin = (r: number, c: number) => s.line?.some((p: number[]) => p[0] === r && p[1] === c)
  return (
    <>
      <TurnBar s={s} />
      <p className="mut" style={{ margin: '-4px 0 12px', textAlign: 'center', fontSize: 13 }}>
        Bồ là quân {s.you === 0 ? 'đặc' : 'rỗng'}. Bấm một cột để thả
      </p>
      <div className="c4">
        {s.board.map((row: number[], r: number) =>
          row.map((v, c) => (
            <button
              key={`${r}-${c}`}
              className={`${v >= 0 ? 'p' + v : ''} ${isWin(r, c) ? 'win' : ''} ${s.last[0] === r && s.last[1] === c ? 'last' : ''}`}
              disabled={!myTurn}
              onClick={() => alo.move({ col: c })}
              aria-label={`Cột ${c + 1}`}
            />
          )),
        )}
      </div>
      <Rematch kind="c4" s={s} />
    </>
  )
}

/** Caro 15×15. On touch the first tap only marks the cell, the second tap places, so a fat finger doesn't cost the game. */
function Caro({ s }: { s: any }) {
  const [pick, setPick] = useState<[number, number] | null>(null)
  const myTurn = s.winner === -1 && s.turn === s.you
  const isWin = (r: number, c: number) => s.line?.some((p: number[]) => p[0] === r && p[1] === c)
  const mark = (v: number) => (v === 0 ? 'X' : v === 1 ? 'O' : '')
  useEffect(() => setPick(null), [s.last?.[0], s.last?.[1], myTurn]) // eslint-disable-line react-hooks/exhaustive-deps
  const tap = (r: number, c: number, mouse: boolean) => {
    if (!myTurn || s.board[r][c] !== -1) return
    if (mouse || (pick && pick[0] === r && pick[1] === c)) {
      setPick(null)
      alo.move({ r, c })
    } else setPick([r, c])
  }
  return (
    <>
      <TurnBar s={s} />
      <p className="mut" style={{ margin: '-4px 0 12px', textAlign: 'center', fontSize: 13 }}>
        Bồ đánh {mark(s.you)}. {myTurn && pick ? 'Chạm lần nữa để đặt' : 'Năm con thẳng hàng là thắng'}
      </p>
      <div className="caro" role="grid" aria-label="Bàn ca-rô 15×15">
        {s.board.map((row: number[], r: number) =>
          row.map((v, c) => {
            const ghost = v === -1 && pick?.[0] === r && pick?.[1] === c
            return (
              <button
                key={`${r}-${c}`}
                className={`${v >= 0 ? 'p' + v : ''} ${isWin(r, c) ? 'win' : ''} ${s.last[0] === r && s.last[1] === c ? 'last' : ''} ${ghost ? 'ghost p' + s.you : ''}`}
                disabled={!myTurn || v !== -1}
                onPointerUp={(e) => tap(r, c, e.pointerType === 'mouse')}
                aria-label={`Hàng ${r + 1}, cột ${c + 1}${v >= 0 ? ', ' + mark(v) : ''}`}
              >
                {ghost ? mark(s.you) : mark(v)}
              </button>
            )
          }),
        )}
      </div>
      <Rematch kind="caro" s={s} />
    </>
  )
}

const RPS: Record<string, { e: string; n: string }> = {
  rock: { e: '✊', n: 'Búa' },
  paper: { e: '✋', n: 'Bao' },
  scissors: { e: '✌️', n: 'Kéo' },
}

function RockPaper({ s }: { s: any }) {
  const last = s.last
  return (
    <>
      <div className="score">
        <div>{s.score[s.you]}<small>Bồ</small></div>
        <div className="mut" style={{ fontSize: 20 }}>:</div>
        <div>{s.score[1 - s.you]}<small>{P()}</small></div>
      </div>
      <div className={`turn ${s.myChoice ? '' : 'mine'}`}>
        {s.myChoice ? `Chờ ${p()} ra tay…` : `Ván ${s.round}: ra cái gì nè?`}
      </div>
      <div className="rps">
        {Object.entries(RPS).map(([k, v]) => (
          <button key={k} className={s.myChoice === k ? 'sel' : ''} disabled={!!s.myChoice} onClick={() => alo.move({ choice: k })}>
            {v.e}
            <small>{v.n}</small>
          </button>
        ))}
      </div>
      {!s.myChoice && s.peerChose && <p className="mut" style={{ textAlign: 'center', fontSize: 13 }}>{P()} chọn rồi đó</p>}
      {last && (
        <div className="reveal">
          <p className="mut">Ván trước</p>
          <p>
            Bồ {RPS[last.choices[s.you]].e} · {P()} {RPS[last.choices[1 - s.you]].e} ·{' '}
            <b>{last.winner === 2 ? 'Hoà' : last.winner === s.you ? 'Bồ thắng' : 'Bồ thua'}</b>
          </p>
        </div>
      )}
    </>
  )
}

function WouldRather({ s }: { s: any }) {
  const last = s.last
  return (
    <>
      <div className="turn">Câu {s.num} · hợp nhau {s.same} câu</div>
      <div className="wyr">
        <button className={s.myChoice === 'a' ? 'sel' : ''} disabled={!!s.myChoice} onClick={() => alo.move({ choice: 'a' })}>{s.q.a}</button>
        <div className="mut" style={{ textAlign: 'center', fontSize: 13 }}>hay là</div>
        <button className={s.myChoice === 'b' ? 'sel' : ''} disabled={!!s.myChoice} onClick={() => alo.move({ choice: 'b' })}>{s.q.b}</button>
      </div>
      <p className="mut" style={{ fontSize: 13, textAlign: 'center' }}>
        {s.myChoice ? `Chờ ${p()} chọn…` : s.peerChose ? `${P()} chọn rồi, tới bồ` : 'Chọn xong mới thấy của nhau'}
      </p>
      {last && (
        <div className="reveal">
          <p><b>{last.choices[0] === last.choices[1] ? 'Hợp nhau ghê 💞' : 'Khác nhau rồi'}</b></p>
          <p className="mut">Bồ: {last.choices[s.you] === 'a' ? last.q.a : last.q.b}</p>
          <p className="mut">{P()}: {last.choices[1 - s.you] === 'a' ? last.q.a : last.q.b}</p>
        </div>
      )}
    </>
  )
}

/** Hai thật một xạo: write 3 lines (mark the lie), then guess the other's lie. */
function HaiThat({ s }: { s: any }) {
  const [lines, setLines] = useState(['', '', ''])
  const [lie, setLie] = useState(-1)
  const ready = lines.every((l) => l.trim()) && lie >= 0
  if (s.phase === 'write' && !s.mine)
    return (
      <>
        <div className="turn mine">{gameStatus('ttl', s)}</div>
        <div className="ttl">
          {lines.map((l, i) => (
            <div key={i} className={`ttl-row ${lie === i ? 'lie' : ''}`}>
              <input
                value={l}
                maxLength={120}
                placeholder={['Ví dụ: Mình từng ăn 5 tô phở một bữa', 'Ví dụ: Mình biết chơi guitar', 'Ví dụ: Mình sợ con thằn lằn'][i]}
                onChange={(e) => setLines(lines.map((x, j) => (j === i ? e.target.value : x)))}
                aria-label={`Câu ${i + 1}`}
              />
              <button className={lie === i ? 'on' : ''} aria-pressed={lie === i} onClick={() => setLie(i)}>
                {lie === i ? 'Câu xạo' : 'Xạo?'}
              </button>
            </div>
          ))}
        </div>
        <p className="mut" style={{ fontSize: 13, textAlign: 'center' }}>{lie < 0 ? 'Bấm "Xạo?" ở câu bồ bịa' : `${P()} sẽ đoán câu nào xạo`}</p>
        <div style={{ display: 'flex', justifyContent: 'center' }}>
          <button className="btn solid" disabled={!ready} onClick={() => alo.move({ say: lines.map((x) => x.trim()), lie })}>Xong</button>
        </div>
      </>
    )
  if (s.phase === 'write')
    return (
      <>
        <div className="turn">{gameStatus('ttl', s)}</div>
        <Mine s={s} />
      </>
    )
  const done = s.phase === 'done'
  return (
    <>
      <div className={`turn ${!done && s.myGuess < 0 ? 'mine' : ''}`}>{gameStatus('ttl', s)}</div>
      <p className="mut" style={{ fontSize: 13, margin: '0 0 6px' }}>Của {p()}:</p>
      <div className="wyr">
        {(s.theirs as string[]).map((t, i) => {
          const cls = done ? (i === s.theirLie ? 'sel' : '') : s.myGuess === i ? 'sel' : ''
          return (
            <button key={i} className={cls} disabled={done || s.myGuess >= 0} onClick={() => alo.move({ guess: i })}>
              {t}
              {done && i === s.theirLie && <small className="ttl-tag"> · câu xạo{s.myGuess === i ? ', bồ đoán trúng' : ''}</small>}
              {done && i !== s.theirLie && s.myGuess === i && <small className="ttl-tag"> · bồ đoán câu này</small>}
            </button>
          )
        })}
      </div>
      {done && <Mine s={s} />}
      <Rematch kind="ttl" s={s} />
    </>
  )
}

function Mine({ s }: { s: any }) {
  return (
    <div className="reveal">
      <p className="mut">Của bồ:</p>
      {(s.mine as string[]).map((t, i) => (
        <p key={i}>
          {i === s.myLie ? '🤥 ' : '✅ '}
          {t}
          {s.peerGuess === i && <small className="mut"> · {p()} chọn câu này</small>}
        </p>
      ))}
    </div>
  )
}

function Score({ s }: { s: any }) {
  return (
    <div className="score">
      <div>{s.score[s.you]}<small>Bồ</small></div>
      <div className="mut" style={{ fontSize: 20 }}>:</div>
      <div>{s.score[1 - s.you]}<small>{P()}</small></div>
    </div>
  )
}

function NextRound({ s, label = 'Ván mới' }: { s: any; label?: string }) {
  if (s.winner < 0) return null
  return (
    <div style={{ display: 'flex', justifyContent: 'center', marginTop: 14 }}>
      <button className="btn solid" onClick={() => alo.move({ next: true })}>{label}</button>
    </div>
  )
}

function NoiTu({ s }: { s: any }) {
  const myTurn = s.winner === -1 && s.turn === s.you
  const [word, setWord] = useState('')
  const list = useRef<HTMLDivElement>(null)
  useEffect(() => {
    setWord(myTurn ? `${s.need} ` : '')
  }, [myTurn, s.need])
  useEffect(() => {
    list.current?.scrollTo({ top: list.current.scrollHeight, behavior: 'smooth' })
  }, [s.words.length])
  const send = () => {
    if (word.trim().split(/\s+/).length === 2) alo.move({ word })
  }
  return (
    <>
      <Score s={s} />
      <div className={`turn ${myTurn ? 'mine' : ''}`}>{gameStatus('noitu', s)}</div>
      <div className="noitu" ref={list}>
        {s.words.map((w: string, i: number) => (
          <div key={i} className={`nt ${s.by[i] === -1 ? 'start' : s.by[i] === s.you ? 'me' : 'them'}`}>{w}</div>
        ))}
      </div>
      <p className="mut" style={{ textAlign: 'center', fontSize: 13, margin: '6px 0 10px' }}>
        {s.winner >= 0 ? `Nối được ${s.count} từ` : <>Từ tiếp theo bắt đầu bằng <b style={{ color: 'var(--fg)' }}>“{s.need}”</b></>}
      </p>
      {s.winner === -1 && (
        <form className="nt-form" onSubmit={(e) => { e.preventDefault(); send() }}>
          <input value={word} onChange={(e) => setWord(e.target.value)} disabled={!myTurn} maxLength={20} placeholder={myTurn ? '' : `Chờ ${p()}…`} aria-label="Từ của bồ" />
          <button className="btn solid" disabled={!myTurn}>Nối</button>
          <button type="button" className="btn" disabled={!myTurn} onClick={() => alo.move({ giveup: true })}>Chịu</button>
        </form>
      )}
      <NextRound s={s} />
    </>
  )
}

function DoanSo({ s }: { s: any }) {
  const myTurn = s.winner === -1 && s.turn === s.you
  const [n, setN] = useState('')
  const guesses: any[] = s.guesses ?? []
  useEffect(() => setN(""), [guesses.length, s.round])
  const v = Number(n)
  const ok = Number.isInteger(v) && v >= s.lo && v <= s.hi
  const hint = (h: string) => (h === 'up' ? 'lớn hơn ▲' : h === 'down' ? 'nhỏ hơn ▼' : 'trúng 🎯')
  return (
    <>
      <Score s={s} />
      <div className={`turn ${myTurn ? 'mine' : ''}`}>{gameStatus('doanso', s)}</div>
      <div className="ds-range">
        {s.winner >= 0 ? <b>{s.secret}</b> : <><b>{s.lo}</b><span className="mut">tới</span><b>{s.hi}</b></>}
      </div>
      {s.winner === -1 && (
        <form className="nt-form" onSubmit={(e) => { e.preventDefault(); if (ok) alo.move({ n: v }) }}>
          <input inputMode="numeric" value={n} onChange={(e) => setN(e.target.value.replace(/\D/g, '').slice(0, 3))} disabled={!myTurn} placeholder={myTurn ? `${s.lo} – ${s.hi}` : `Chờ ${p()}…`} aria-label="Số bồ đoán" />
          <button className="btn solid" disabled={!myTurn || !ok}>Đoán</button>
        </form>
      )}
      <div className="ds-list">
        {[...guesses].reverse().map((g: any, i: number) => (
          <div key={i} className={g.by === s.you ? 'me' : ''}>
            <span>{g.by === s.you ? 'Bồ' : `${P()}`}</span><b>{g.n}</b><span className="mut">{hint(g.hint)}</span>
          </div>
        ))}
      </div>
      <NextRound s={s} />
    </>
  )
}

function Nhanh({ s }: { s: any }) {
  const [phase, setPhase] = useState<'wait' | 'go' | 'sent'>(s.tapped ? 'sent' : 'wait')
  const goAt = useRef(0)
  useEffect(() => {
    if (s.winner >= 0 || s.tapped) return
    setPhase('wait')
    const t = setTimeout(() => {
      goAt.current = performance.now()
      setPhase('go')
      playSound('go')
    }, s.delay)
    return () => clearTimeout(t)
  }, [s.round]) // eslint-disable-line react-hooks/exhaustive-deps
  const tap = () => {
    if (phase === 'sent' || s.winner >= 0) return
    if (phase === 'wait') alo.move({ round: s.round, early: true })
    else alo.move({ round: s.round, ms: Math.round(performance.now() - goAt.current) })
    setPhase('sent')
  }
  const last = s.last
  const ms = (x: number) => (x < 0 ? 'bấm sớm' : `${x} ms`)
  return (
    <>
      <Score s={s} />
      {s.winner >= 0 ? (
        <div className="turn mine">{gameStatus('nhanh', s)}</div>
      ) : (
        <button className={`nh-pad ${phase}`} onPointerDown={tap}>
          {phase === 'wait' && 'Chờ màu xanh…'}
          {phase === 'go' && 'BẤM!'}
          {phase === 'sent' && (s.peerTapped ? '…' : `Chờ ${p()}…`)}
        </button>
      )}
      {last && (
        <div className="reveal">
          <p className="mut">Ván trước</p>
          <p>Bồ {ms(last.ms[s.you])} · {P()} {ms(last.ms[1 - s.you])} · <b>{last.winner === 2 ? 'Hoà' : last.winner === s.you ? 'Bồ thắng' : 'Bồ thua'}</b></p>
        </div>
      )}
      <Rematch kind="nhanh" s={s} />
    </>
  )
}

function Sea({ cells, size, onFire, last, small }: { cells: string[]; size: number; onFire?: (i: number) => void; last?: number; small?: boolean }) {
  return (
    <div className={`sea ${small ? 'small' : ''}`} style={{ gridTemplateColumns: `repeat(${size}, 1fr)` }}>
      {cells.map((c, i) => (
        <button
          key={i}
          className={`${c ? 'c-' + c : ''} ${last === i ? 'last' : ''}`}
          disabled={!onFire || c === 'x' || c === 'o' || c === 'k'}
          onClick={() => onFire?.(i)}
          aria-label={`Ô ${String.fromCharCode(65 + Math.floor(i / size))}${(i % size) + 1}`}
        >
          {c === 'o' ? '•' : c === 'x' || c === 'k' ? '✕' : ''}
        </button>
      ))}
    </div>
  )
}

function BanTau({ s }: { s: any }) {
  const myTurn = s.playing && s.winner === -1 && s.turn === s.you
  const last = s.last
  const lastMsg = last && (last.by === s.you
    ? (last.result === 'miss' ? 'Bồ bắn trượt' : last.result === 'sunk' ? 'Bồ bắn chìm một tàu 💥' : 'Trúng rồi, bắn tiếp đi')
    : (last.result === 'miss' ? `${P()} bắn trượt` : last.result === 'sunk' ? `${P()} bắn chìm tàu của bồ` : `${P()} bắn trúng tàu bồ`))
  if (!s.playing) {
    return (
      <>
        <div className={`turn ${s.ready ? '' : 'mine'}`}>{gameStatus('tau', s)}</div>
        <Sea cells={s.mine} size={s.size} />
        <p className="mut" style={{ textAlign: 'center', fontSize: 13 }}>
          4 tàu: dài 4, 3, 2, 2 ô. {s.peerReady ? `${P()} sẵn sàng rồi.` : `${P()} đang xếp tàu.`}
        </p>
        {!s.ready && (
          <div style={{ display: 'flex', gap: 8, justifyContent: 'center' }}>
            <button className="btn" onClick={() => alo.move({ shuffle: true })}>Xếp lại</button>
            <button className="btn solid" onClick={() => alo.move({ ready: true })}>Sẵn sàng</button>
          </div>
        )}
      </>
    )
  }
  return (
    <>
      <div className={`turn ${myTurn || s.winner === s.you ? 'mine' : ''}`}>{gameStatus('tau', s)}</div>
      {lastMsg && s.winner === -1 && <p className="mut" style={{ textAlign: 'center', fontSize: 13, margin: '-4px 0 10px' }}>{lastMsg}</p>}
      <p className="sea-label">Biển {p()} · còn {s.left}/{s.ships} tàu</p>
      <Sea cells={s.theirs} size={s.size} onFire={myTurn ? (i) => alo.move({ cell: i }) : undefined} last={last && last.by === s.you ? last.cell : undefined} />
      <p className="sea-label">Biển của bồ</p>
      <Sea cells={s.mine} size={s.size} small last={last && last.by !== s.you ? last.cell : undefined} />
      <Rematch kind="tau" s={s} />
    </>
  )
}
