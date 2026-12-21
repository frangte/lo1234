import { ChevronLeft, Flag, Gamepad2, Sticker, X, Zap } from 'lucide-react'
import { useEffect, useRef, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { StartButton, TopBar } from '../components/Layout'
import { Mascot } from '../components/Mascot'
import { ProfileCard, profileLine } from '../components/Profile'
import { WaitWalk } from '../components/WaitWalk'
import { SettingsButton } from '../components/SettingsButton'
import { genderName } from '../../../shared/names'
import { regionName } from '../lib/regions'
import { Composer, STRANGER, Thread } from '../components/Thread'
import { GameBoard, GamePicker, gameName, gameStatus } from '../components/games/Games'
import { alo, type State } from '../lib/alo'
import { type ChatLine, loadLastChat } from '../lib/storage'
import { flag, useAlo } from '../lib/useAlo'
import { OnlineCount } from './Home'
import { FriendList, KeepAfterEnd, KeepButton } from '../components/Again'
import { PresetChips } from '../components/Presets'
import { StickerPanel } from '../components/Stickers'
import { RoomPanel } from '../components/PrivateRoom'
import { SOLO_GAMES } from '../lib/alo'
import { useKeyboardViewport } from '../lib/useKeyboardViewport'

const SEARCH_LINES = ['Đang tìm người lạ cho bồ…', 'Đợi xíu, sắp có người rồi…', 'Đang lùng khắp nơi…', 'Kiên nhẫn chút xíu nha…']

function endText(e: State['end']): string {
  if (!e) return ''
  if (e.by === 'you') {
    if (e.reason === 'report') return 'Đã báo cáo. Bồ sẽ không gặp lại người này nữa.'
    if (e.reason === 'block') return 'Đã chặn. Bồ sẽ không gặp lại người này nữa.'
    if (e.reason === 'disconnect') return 'Mất kết nối rồi.'
    return 'Bồ đã rời cuộc tám.'
  }
  if (e.reason === 'disconnect') return 'Người lạ rớt mạng mất tiêu.'
  return 'Người lạ đã té 🏃'
}

export default function Chat() {
  const s = useAlo()
  const nav = useNavigate()
  const [sheet, setSheet] = useState<'none' | 'games' | 'report'>('none')
  const [review, setReview] = useState<ChatLine[] | null>(null)
  const [quick, setQuick] = useState(false)
  const [stickers, setStickers] = useState(false)
  const soloGame = s.status === 'searching' && s.game?.solo ? s.game : null

  const inChat = s.status === 'chatting'
  const showThread = inChat || s.status === 'ended'

  // A new game opens the sheet; a finished chat closes it.
  const hadGame = useRef(false)
  useEffect(() => {
    if (s.game) setSheet('games')
    else if (hadGame.current) setSheet('none') // game quit: close the board
    hadGame.current = !!s.game
  }, [!!s.game, s.game?.kind]) // eslint-disable-line react-hooks/exhaustive-deps
  useEffect(() => {
    if (!inChat) setSheet('none')
  }, [inChat])

  const back = (
    <button className="icon-btn" aria-label="Về trang chủ" onClick={() => nav('/')}>
      <ChevronLeft size={26} />
    </button>
  )

  useKeyboardViewport()

  return (
    <div className="col chat-page">
      <TopBar
        left
        start={back}
        title={
          showThread ? (
            <>
              <span className="peer-name">{s.peerName || (s.peerPair ? alo.friendName(s.peerPair) : 'Người lạ')}</span>{' '}
              {s.peerPair && <span className="tag">bồ quen</span>}{' '}
              {!s.peerRegion && s.peerCountry && flag(s.peerCountry)}{' '}
              {inChat && <span className="dot" aria-label="đang on" />}
            </>
          ) : review ? (
            'Cuộc tám trước'
          ) : (
            'Tám'
          )
        }
        end={inChat ? <ChatActions s={s} onGames={() => setSheet('games')} onReport={() => setSheet('report')} /> : <><OnlineCount /><SettingsButton /></>}
      />
      <main className="panel">
        {inChat && <StatusBar s={s} onOpen={() => setSheet('games')} />}

        {s.status === 'connecting' && (
          <div className="center">
            <Mascot mood="ngu" size={104} bob />
            <p>Đang kết nối…</p>
          </div>
        )}
        {s.status === 'idle' && !review && <Idle onReview={setReview} />}
        {s.status === 'idle' && review && (
          <>
            <Thread lines={review} peer={STRANGER} top={<div className="sys">Lưu trên máy bồ trong 1 ngày</div>} />
            <div className="composer" style={{ gridTemplateColumns: '1fr', justifyItems: 'center' }}>
              <button className="btn" onClick={() => setReview(null)}>Đóng</button>
            </div>
          </>
        )}
        {s.status === 'searching' && <Searching />}
        {s.status === 'banned' && (
          <div className="center">
            <Mascot mood="gian" size={112} />
            <h2>Bồ đang bị tạm khoá</h2>
            <p>Bồ bị báo cáo vì làm phiền người khác. Hết hạn khoá thì quay lại tám tử tế nha.</p>
            <button className="btn" onClick={() => nav('/')}>Về trang chủ</button>
          </div>
        )}

        {showThread && (
          <Thread
            lines={s.lines}
            onReact={inChat ? (id, e) => alo.react(id, e) : undefined}
            peer={{
              name: s.peerName || STRANGER.name,
              avatar: s.peerAvatar ? <img src={`/mascot/${s.peerAvatar}.svg`} alt="" className="av-img" /> : STRANGER.avatar,
            }}
            typing={s.peerTyping && inChat}
            top={
              <div className="sys">
                {s.peerPair ? <>Tám lại với bồ quen <b>{alo.friendName(s.peerPair)}</b>{s.peerName && <> ({s.peerName})</>}</> : s.privateChat ? <>Phòng riêng · đang tám với <b>{s.peerName || 'bạn của bồ'}</b></> : <>Đã ghép với <b>{s.peerName || 'một người lạ'}</b></>}
                {(s.peerGender || s.peerRegion) && <> · {[genderName(s.peerGender), regionName(s.peerRegion)].filter(Boolean).join(' · ')}</>}
                {!s.peerRegion && s.peerCountry && <> {flag(s.peerCountry)}</>}
                <br />
                Chào hỏi đi bồ. Đừng chia sẻ số điện thoại hay địa chỉ nha.
              </div>
            }
            bottom={
              s.status === 'ended' ? (
                <div className="sys" style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 6 }}>
                  <Mascot mood={s.end?.by === 'peer' ? 'buon' : s.end?.reason === 'report' || s.end?.reason === 'block' ? 'gian' : 'nhay'} size={72} />
                  <b>{endText(s.end)}</b>
                  <KeepAfterEnd s={s} />
                </div>
              ) : undefined
            }
          />
        )}
        {inChat && stickers && <StickerPanel onClose={() => setStickers(false)} />}
        {inChat && !stickers && <PresetChips s={s} quick={quick} />}
        {inChat && (
          <Composer
            placeholder={s.peerPair ? 'Nhắn cho bồ quen…' : s.privateChat ? 'Nhắn cho bạn…' : 'Nhắn cho người lạ…'}
            onSend={(t) => alo.say(t)}
            onTyping={(on) => alo.typing(on)}
            autoFocus
            leading={
              <>
                <button type="button" className={`lead ${stickers ? 'on' : ''}`} aria-label="Sticker muffin" aria-pressed={stickers} title="Sticker muffin" onClick={() => setStickers((v) => !v)}>
                  <Sticker size={18} />
                </button>
                {s.lines.some((l) => l.from === 'me') && s.presets.tra_loi_nhanh.length > 0 && (
                  <button type="button" className={`lead ${quick ? 'on' : ''}`} aria-label="Trả lời nhanh" aria-pressed={quick} title="Trả lời nhanh" onClick={() => setQuick((q) => !q)}>
                    <Zap size={18} />
                  </button>
                )}
              </>
            }
          />
        )}
        {s.status === 'ended' && (
          <div className="composer" style={{ gridTemplateColumns: '1fr 1fr', alignItems: 'center' }}>
            <button className="btn lg" onClick={() => nav('/')}>Về nhà</button>
            <button className="btn solid lg" onClick={() => alo.find()}>Tìm người mới</button>
          </div>
        )}
      </main>

      {sheet === 'games' && inChat && (
        <Sheet onClose={() => setSheet('none')} title={s.game ? gameName(s.game.kind) : 'Chơi game hông?'} end={s.game && <button className="btn" onClick={() => alo.quitGame()}>Thôi</button>}>
          {s.game ? <GameBoard kind={s.game.kind} state={s.game.state} /> : <GamePicker disabled={!!s.gameInvite} onPick={() => setSheet('none')} />}
        </Sheet>
      )}
      {sheet === 'report' && inChat && <ReportDialog onClose={() => setSheet('none')} />}
      {soloGame && (
        <Sheet onClose={() => alo.quitGame()} title={`Muffin · ${gameName(soloGame.kind)}`} end={<span className="mut" style={{ fontSize: 13 }}>vẫn đang tìm người…</span>}>
          <GameBoard kind={soloGame.kind} state={soloGame.state} />
        </Sheet>
      )}
    </div>
  )
}

function ChatActions({ s, onGames, onReport }: { s: State; onGames: () => void; onReport: () => void }) {
  const [confirmNext, setConfirmNext] = useState(false)
  useEffect(() => {
    if (!confirmNext) return
    const t = setTimeout(() => setConfirmNext(false), 3000)
    return () => clearTimeout(t)
  }, [confirmNext])
  return (
    <>
      <KeepButton s={s} />
      <button className="icon-btn" aria-label="Chơi game" title="Chơi game" onClick={onGames}>
        <Gamepad2 size={22} />
      </button>
      <button className="icon-btn" aria-label="Báo cáo" title="Báo cáo" onClick={onReport}>
        <Flag size={20} />
      </button>
      <button className={`btn ${confirmNext ? 'solid' : ''}`} style={{ marginLeft: 4 }} onClick={() => (confirmNext ? alo.find() : setConfirmNext(true))}>
        {confirmNext ? 'Chắc chưa?' : 'Next'}
      </button>
    </>
  )
}

/** One line under the header for whatever needs an answer: game invite, friend request, running game. */
function StatusBar({ s, onOpen }: { s: State; onOpen: () => void }) {
  const inv = s.gameInvite
  if (s.keep === 'asked' && !inv)
    return (
      <div className="gamebar">
        <div className="t"><span>Người lạ muốn tám tiếp với bồ 🤝</span></div>
        <button className="btn solid" onClick={() => alo.keep()}>Đồng ý</button>
      </div>
    )
  if (inv?.from === 'peer')
    return (
      <div className="gamebar">
        <div className="t"><Gamepad2 size={18} /><span>Người lạ rủ chơi <b>{gameName(inv.game)}</b></span></div>
        <div style={{ display: 'flex', gap: 6 }}>
          <button className="btn" onClick={() => alo.declineGame()}>Thôi</button>
          <button className="btn solid" onClick={() => alo.acceptGame()}>Chơi</button>
        </div>
      </div>
    )
  if (inv?.from === 'me')
    return (
      <div className="gamebar">
        <div className="t"><div className="spinner" style={{ width: 16, height: 16, borderWidth: 2 }} /><span className="mut">Chờ người lạ nhận lời chơi {gameName(inv.game)}…</span></div>
        <button className="btn" onClick={() => alo.declineGame()}>Huỷ</button>
      </div>
    )
  if (s.game)
    return (
      <button className="gamebar" style={{ width: '100%', textAlign: 'left' }} onClick={onOpen}>
        <div className="t"><Gamepad2 size={18} /><span><b>{gameName(s.game.kind)}</b> · {gameStatus(s.game.kind, s.game.state)}</span></div>
        <span className="mut" style={{ fontSize: 14 }}>Mở</span>
      </button>
    )
  return null
}

function Sheet({ title, end, onClose, children }: { title: string; end?: React.ReactNode; onClose: () => void; children: React.ReactNode }) {
  return (
    <div className="scrim bottom" onClick={onClose}>
      <div className="sheet" role="dialog" aria-modal="true" aria-label={title} onClick={(e) => e.stopPropagation()}>
        <div className="grab" />
        <div className="sheet-head">
          <h3>{title}</h3>
          <div style={{ display: 'flex', gap: 6, alignItems: 'center' }}>
            {end}
            <button className="icon-btn" aria-label="Đóng" onClick={onClose}><X size={20} /></button>
          </div>
        </div>
        {children}
      </div>
    </div>
  )
}

function Searching() {
  const s = useAlo()
  const [i, setI] = useState(0)
  useEffect(() => {
    const t = setInterval(() => setI((x) => (x + 1) % SEARCH_LINES.length), 2500)
    return () => clearInterval(t)
  }, [])
  const { region, same } = s.prefs
  return (
    <div className="center">
      <WaitWalk size={160} />
      <h2>{same && region ? `Đang tìm người ở ${regionName(region)}…` : SEARCH_LINES[i]}</h2>
      <p>{same && region ? 'Hông có ai thì sau 10 giây sẽ tìm khắp nơi.' : 'Có người là ghép liền, bồ hổng cần làm gì hết.'}</p>
      <p className="mut" style={{ fontSize: 14 }}>Bồ đang là <b style={{ color: 'var(--fg)' }}>{profileLine(s.profile.name, s.profile.gender, s.prefs.hide ? '' : s.prefs.region)}</b></p>
      <button className="btn" style={{ marginTop: 8 }} onClick={() => alo.cancel()}>e đít rồ phai</button>
      <div className="solo-pick">
        <p><b>Chờ chán thì chơi với muffin nè</b><br /><span className="mut">Có người tới là chuyển qua tám liền</span></p>
        <GamePicker disabled={false} onPick={() => {}} only={SOLO_GAMES} />
      </div>
    </div>
  )
}

function Idle({ onReview }: { onReview: (l: ChatLine[]) => void }) {
  const last = loadLastChat()
  const s = useAlo()
  if (s.room)
    return (
      <div className="center">
        <Mascot mood="nhay" size={96} bob />
        <RoomPanel s={s} />
      </div>
    )
  return (
    <div className="center">
      <Mascot mood="vui" size={112} bob />
      <h2>Sẵn sàng tám chưa bồ?</h2>
      <p>Bấm cái là ghép với một người lạ đang online.</p>
      <ProfileCard />
      <StartButton className="btn solid lg" label="Bắt đầu">Bắt đầu</StartButton>
      <StartButton className="btn" action={() => alo.createRoom()}>Tạo phòng riêng rủ bạn</StartButton>
      {last && (
        <button className="btn" onClick={() => onReview(last)}>Xem lại cuộc tám trước</button>
      )}
      <FriendList />
    </div>
  )
}

const REASONS = ['Spam, quảng cáo', 'Nói tục, xúc phạm', 'Nội dung 18+ không mong muốn', 'Có vẻ dưới 18 tuổi', 'Lừa đảo', 'Lý do khác']

function ReportDialog({ onClose }: { onClose: () => void }) {
  const [reason, setReason] = useState(REASONS[0])
  return (
    <div className="scrim" onClick={onClose}>
      <div className="dialog" role="dialog" aria-modal="true" aria-labelledby="rep-t" onClick={(e) => e.stopPropagation()}>
        <div className="hd">
          <h2 id="rep-t">Báo cáo hay chặn</h2>
          <p>Cả hai đều dừng cuộc tám và bồ sẽ không bị ghép lại với người này. Báo cáo thì đoạn chat được gửi cho đội kiểm duyệt.</p>
        </div>
        <div className="reasons" role="radiogroup">
          {REASONS.map((r) => (
            <label key={r}>
              {r}
              <input type="radio" name="reason" checked={reason === r} onChange={() => setReason(r)} />
            </label>
          ))}
        </div>
        <div className="opts">
          <button
            className="danger"
            onClick={() => {
              alo.report(reason)
              onClose()
            }}
          >
            Báo cáo
          </button>
          <button
            onClick={() => {
              alo.block()
              onClose()
            }}
          >
            Chỉ chặn thôi
          </button>
          <button className="quiet" onClick={onClose}>Huỷ</button>
        </div>
      </div>
    </div>
  )
}
