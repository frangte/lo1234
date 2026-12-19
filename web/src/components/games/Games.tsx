/* eslint-disable @typescript-eslint/no-explicit-any */
import { Circle, Grid3x3, Hand, Scale, X } from 'lucide-react'
import { alo, type GameKind } from '../../lib/alo'

export const GAMES: { kind: GameKind; name: string; desc: string; icon: React.ReactNode }[] = [
  { kind: 'ttt', name: 'Cờ ca-rô', desc: 'Ba ô thẳng hàng là thắng', icon: <Grid3x3 size={22} /> },
  { kind: 'c4', name: 'Thả 4', desc: 'Thả quân, nối 4 viên', icon: <Circle size={22} /> },
  { kind: 'rps', name: 'Oẳn tù tì', desc: 'Búa, bao, kéo. Ra cùng lúc', icon: <Hand size={22} /> },
  { kind: 'wyr', name: 'Bạn chọn cái nào?', desc: 'Xem hai bồ hợp nhau cỡ nào', icon: <Scale size={22} /> },
]

export const gameName = (k: GameKind) => GAMES.find((g) => g.kind === k)?.name ?? k

/** Short status line for the bar above the chat. */
export function gameStatus(kind: GameKind, s: any): string {
  if (kind === 'ttt' || kind === 'c4') {
    if (s.winner === 2) return 'Hoà rồi'
    if (s.winner === s.you) return 'Bồ thắng rồi 🏆'
    if (s.winner >= 0) return 'Bồ thua mất tiêu'
    return s.turn === s.you ? 'Tới lượt bồ' : 'Người lạ đang nghĩ…'
  }
  if (kind === 'rps') return `${s.score[s.you]} : ${s.score[1 - s.you]} · ${s.myChoice ? 'chờ người lạ' : 'tới bồ ra tay'}`
  return s.myChoice ? 'Chờ người lạ chọn…' : `Câu ${s.num} · tới bồ chọn`
}

export function GamePicker({ disabled, onPick }: { disabled: boolean; onPick: () => void }) {
  return (
    <div className="list">
      {GAMES.map((g) => (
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

export function GameBoard({ kind, state }: { kind: GameKind; state: any }) {
  return (
    <>
      {kind === 'ttt' && <TicTacToe s={state} />}
      {kind === 'c4' && <ConnectFour s={state} />}
      {kind === 'rps' && <RockPaper s={state} />}
      {kind === 'wyr' && <WouldRather s={state} />}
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
        <div>{s.score[1 - s.you]}<small>Người lạ</small></div>
      </div>
      <div className={`turn ${s.myChoice ? '' : 'mine'}`}>
        {s.myChoice ? 'Chờ người lạ ra tay…' : `Ván ${s.round}: ra cái gì nè?`}
      </div>
      <div className="rps">
        {Object.entries(RPS).map(([k, v]) => (
          <button key={k} className={s.myChoice === k ? 'sel' : ''} disabled={!!s.myChoice} onClick={() => alo.move({ choice: k })}>
            {v.e}
            <small>{v.n}</small>
          </button>
        ))}
      </div>
      {!s.myChoice && s.peerChose && <p className="mut" style={{ textAlign: 'center', fontSize: 13 }}>Người lạ chọn rồi đó</p>}
      {last && (
        <div className="reveal">
          <p className="mut">Ván trước</p>
          <p>
            Bồ {RPS[last.choices[s.you]].e} · Người lạ {RPS[last.choices[1 - s.you]].e} ·{' '}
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
        {s.myChoice ? 'Chờ người lạ chọn…' : s.peerChose ? 'Người lạ chọn rồi, tới bồ' : 'Chọn xong mới thấy của nhau'}
      </p>
      {last && (
        <div className="reveal">
          <p><b>{last.choices[0] === last.choices[1] ? 'Hợp nhau ghê 💞' : 'Khác nhau rồi'}</b></p>
          <p className="mut">Bồ: {last.choices[s.you] === 'a' ? last.q.a : last.q.b}</p>
          <p className="mut">Người lạ: {last.choices[1 - s.you] === 'a' ? last.q.a : last.q.b}</p>
        </div>
      )}
    </>
  )
}
