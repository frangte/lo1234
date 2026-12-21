// AloClient: the whole app state + the WebSocket connection, in plain TypeScript.
// No React and no DOM in here: the web app and the mobile app both use this file.
import {
  type ChatLine,
  type Prefs,
  loadPrefs,
  savePrefs,
  type Friend,
  deviceId,
  loadFriends,
  newFriend,
  randomId,
  saveFriends,
  saveLastChat,
  type Profile,
  loadProfile,
  saveProfile,
  loadNameLists,
  saveNameLists,
  type Presets,
  loadPresets,
  savePresets,
} from './storage'
import { DEFAULT_NAMES, type NameLists, isAvatar, pickAvatar, pickName } from './names'

export type GameKind = 'ttt' | 'c4' | 'rps' | 'wyr' | 'noitu' | 'doanso' | 'nhanh' | 'tau' | 'caro' | 'ttl'

export type Status = 'connecting' | 'idle' | 'searching' | 'chatting' | 'ended' | 'banned'

export type EndInfo = { reason: string; by: 'you' | 'peer' }

/** Reactions on a message (same list on the server). Double-tap = the first one. */
export const REACTIONS = ['❤️', '😂', '😮', '😢', '👍', '😡']

/** Muffin stickers: Lottie files in web/public/lottie and mobile/assets/lottie (same list on the server). */
export const STICKERS: { id: string; name: string }[] = [
  { id: 'vui', name: 'Vui' },
  { id: 'cuoi', name: 'Cười' },
  { id: 'yeu', name: 'Thương' },
  { id: 'ngacnhien', name: 'Ngạc nhiên' },
  { id: 'buon', name: 'Buồn' },
  { id: 'gian', name: 'Giận' },
  { id: 'ngu', name: 'Buồn ngủ' },
  { id: 'nhay', name: 'Nhảy cẫng' },
  { id: 'cho', name: 'Đi dạo' },
  { id: 'win', name: 'Ăn mừng' },
  { id: 'lose', name: 'Xỉu' },
  { id: 'dance-quay', name: 'Quẩy' },
  { id: 'dance-lac', name: 'Lắc' },
  { id: 'dance-floss', name: 'Floss' },
  { id: 'dance-moonwalk', name: 'Moonwalk' },
  { id: 'dance-siuuu', name: 'Siuuu' },
]

/** Games the muffin can play while someone waits for a match. */
export const SOLO_GAMES: GameKind[] = ['caro', 'ttt', 'c4', 'tau']

/** Built in so the chips work before the server answers; the server's presets.json replaces them. */
export const DEFAULT_PRESETS: Presets = {
  goi_chuyen: ['Món ăn khuya ruột của bồ là gì?', 'Giờ này bồ đang làm gì đó?', 'Bồ là cú đêm hay chim sáng?', 'Trà sữa hay cà phê muối?'],
  tra_loi_nhanh: ['Hi bồ 👋', 'Haha', 'Thật hả?', 'Kể nghe coi', 'Chơi game hông?'],
}

export type State = {
  connected: boolean
  status: Status
  online: number
  lines: ChatLine[]
  peerTyping: boolean
  peerCountry: string
  peerRegion: string
  peerName: string
  peerGender: 'nam' | 'nu' | ''
  peerAvatar: string
  profile: Profile
  guess: string
  prefs: Prefs
  end: EndInfo | null
  keep: 'none' | 'sent' | 'asked' | 'done'
  /** Set when the current chat is with a friend who agreed to chat again. */
  peerPair: string
  /** My private room ("phòng riêng") waiting for a friend to open the link. */
  room: { code: string; expires: number } | null
  /** The current chat came from a private room link. */
  privateChat: boolean
  /** An open "rủ tám lại" invite: one I sent, or one a friend sent me. */
  call: { pair: string; from: 'me' | 'peer' } | null
  gameInvite: { game: GameKind; from: 'me' | 'peer' } | null
  /** solo = a game against the muffin while searching. */
  game: { kind: GameKind; state: any; solo?: boolean } | null // eslint-disable-line @typescript-eslint/no-explicit-any
  presets: Presets
  friends: Record<string, Friend>
  friendOnline: Record<string, boolean>
  friendTyping: Record<string, boolean>
  toast: string | null
}

type Listener = () => void

const initial = (): State => ({
  connected: false,
  status: 'connecting',
  online: 0,
  lines: [],
  peerTyping: false,
  peerCountry: '',
  peerRegion: '',
  peerName: '',
  peerGender: '',
  peerAvatar: '',
  profile: loadProfile(),
  guess: '',
  prefs: loadPrefs(),
  end: null,
  keep: 'none',
  peerPair: '',
  room: null,
  privateChat: false,
  call: null,
  gameInvite: null,
  game: null,
  presets: loadPresets() ?? DEFAULT_PRESETS,
  friends: loadFriends(),
  friendOnline: {},
  friendTyping: {},
  toast: null,
})

let wsURL = (): string => {
  const loc = (globalThis as { location?: { protocol: string; host: string } }).location
  if (!loc) throw new Error('call configure({ wsUrl }) before connecting')
  return `${loc.protocol === 'https:' ? 'wss:' : 'ws:'}//${loc.host}/ws`
}

export type Sound = 'match' | 'msg' | 'tap' | 'turn' | 'win' | 'lose' | 'reveal' | 'invite' | 'go' | 'splash' | 'boom' | 'sunk'
let onSound: (s: Sound) => void = () => {}

/** Point the client at a server, e.g. configure({ wsUrl: () => 'wss://lo1234.vn/ws' }), and/or hook up sounds. */
/** Which sound a new game state deserves, comparing it with the previous one. */
// eslint-disable-next-line @typescript-eslint/no-explicit-any
export function gameSound(kind: GameKind, prev: any, next: any): Sound | null {
  const you = next.you
  const over = (w: unknown) => typeof w === 'number' && w >= 0
  if ('winner' in next && over(next.winner) && !(prev && prev.winner === next.winner)) {
    return next.winner === 2 ? 'reveal' : next.winner === you ? 'win' : 'lose'
  }
  if (kind === 'tau' && next.last && JSON.stringify(next.last) !== JSON.stringify(prev?.last)) {
    return next.last.result === 'miss' ? 'splash' : next.last.result === 'sunk' ? 'sunk' : 'boom'
  }
  if ((kind === 'rps' || kind === 'wyr' || kind === 'nhanh') && next.last && JSON.stringify(next.last) !== JSON.stringify(prev?.last)) {
    if (kind === 'wyr') return 'reveal'
    return next.last.winner === 2 ? 'reveal' : next.last.winner === you ? 'win' : 'lose'
  }
  if (kind === 'tau' && !next.playing) return null
  if ('turn' in next && next.turn === you && !over(next.winner) && (!prev || prev.turn !== you || over(prev.winner))) return 'turn'
  return null
}

/** Messages for the game errors a player can cause. */
const GAME_ERRORS: Record<string, string> = {
  word_format: 'Phải là từ có đúng 2 tiếng nha',
  word_chain: 'Phải bắt đầu bằng tiếng cuối của từ trước',
  word_used: 'Từ này nói rồi, nghĩ từ khác đi',
}

export function configure(opts: { wsUrl?: () => string; onSound?: (s: Sound) => void }) {
  if (opts.wsUrl) wsURL = opts.wsUrl
  if (opts.onSound) onSound = opts.onSound
}

/** http(s) base of the API, derived from the WebSocket URL ("wss://x/ws" -> "https://x"). */
export const apiBase = () => wsURL().replace(/^ws/, 'http').replace(/\/ws\/?$/, '')

export class AloClient {
  state: State = initial()
  private names: NameLists = loadNameLists<NameLists>() ?? DEFAULT_NAMES
  private ws: WebSocket | null = null
  private listeners = new Set<Listener>()
  private retry = 0
  private wantSearch = false
  /** A room_create / room_join asked for before the socket was open (e.g. straight from a link). */
  private pendingRoom: Record<string, unknown> | null = null
  private toastTimer: ReturnType<typeof setTimeout> | undefined

  subscribe = (l: Listener) => {
    this.listeners.add(l)
    return () => this.listeners.delete(l)
  }
  getState = () => this.state

  private set(patch: Partial<State>) {
    this.state = { ...this.state, ...patch }
    this.listeners.forEach((l) => l())
  }

  private send(msg: Record<string, unknown>) {
    if (this.ws?.readyState === WebSocket.OPEN) {
      this.ws.send(JSON.stringify(msg))
      return true
    }
    return false
  }

  toast(text: string) {
    clearTimeout(this.toastTimer)
    this.set({ toast: text })
    this.toastTimer = setTimeout(() => this.set({ toast: null }), 2600)
  }

  // ---------- connection ----------

  connect() {
    if (this.ws) return
    this.ensureProfile()
    void this.loadNames()
    void this.loadPresets()
    const ws = new WebSocket(`${wsURL()}?cid=${deviceId()}`)
    this.ws = ws
    ws.onopen = () => {
      this.retry = 0
      this.set({ connected: true, status: this.state.status === 'connecting' ? 'idle' : this.state.status })
      this.send({ t: 'hello', pairs: Object.keys(this.state.friends) })
      if (this.wantSearch) this.find()
      if (this.pendingRoom) {
        this.send(this.pendingRoom)
        this.pendingRoom = null
      }
    }
    ws.onmessage = (e) => {
      try {
        this.onMessage(JSON.parse(e.data))
      } catch {
        /* ignore bad frames */
      }
    }
    ws.onclose = () => {
      this.ws = null
      const wasChatting = this.state.status === 'chatting'
      this.set({ connected: false, friendOnline: {}, peerTyping: false, game: null, gameInvite: null, call: null, room: null })
      if (wasChatting) this.finishChat({ reason: 'disconnect', by: 'you' })
      if (this.state.status === 'searching') this.wantSearch = true
      const delay = Math.min(1000 * 2 ** this.retry++, 15000)
      setTimeout(() => this.connect(), delay)
    }
  }

  // ---------- stranger chat ----------

  find() {
    this.wantSearch = true
    if (this.state.status === 'chatting') saveLastChat(this.state.lines)
    this.set({
      status: 'searching', lines: [], end: null, peerTyping: false, keep: 'none', peerPair: '', room: null, privateChat: false,
      game: null, gameInvite: null, peerCountry: '', peerRegion: '', peerName: '', peerGender: '', peerAvatar: '',
    })
    this.sendFind()
  }

  private sendFind() {
    const p = this.state.prefs
    const me = this.state.profile
    this.send({ t: 'find', region: p.region, same: p.same && !!p.region, hide: p.hide, name: me.name, gender: me.gender, avatar: me.avatar })
  }

  // ---------- profile (kept on this device only) ----------

  private ensureProfile() {
    const p = this.state.profile
    if (!p.name || !isAvatar(p.avatar)) {
      this.setProfile({ name: p.name || pickName(this.names, p.gender), avatar: isAvatar(p.avatar) ? p.avatar : pickAvatar() })
    }
  }

  /** Fetch the current name lists from the server; keep the cached/built-in ones if that fails. */
  private async loadNames() {
    try {
      const r = await fetch(`${apiBase()}/api/names`)
      if (!r.ok) return
      const l = (await r.json()) as NameLists
      if (!Array.isArray(l?.nam) || !Array.isArray(l?.nu) || !l.nam.length || !l.nu.length) return
      this.names = l
      saveNameLists(l)
    } catch {
      /* offline or old server: keep what we have */
    }
  }

  /** Fetch the canned messages; keep the cached/built-in ones if that fails. */
  private async loadPresets() {
    try {
      const r = await fetch(`${apiBase()}/api/presets`)
      if (!r.ok) return
      const p = (await r.json()) as Presets
      const ok = (l: unknown) => Array.isArray(l) && l.every((x) => typeof x === 'string')
      if (!ok(p?.goi_chuyen) || !ok(p?.tra_loi_nhanh)) return
      savePresets(p)
      this.set({ presets: p })
    } catch {
      /* offline or old server */
    }
  }

  setProfile(patch: Partial<Profile>) {
    const profile = { ...this.state.profile, ...patch }
    // Changing gender gives a name from that list.
    if (patch.gender !== undefined && patch.gender !== this.state.profile.gender && patch.name === undefined) {
      profile.name = pickName(this.names, profile.gender)
    }
    saveProfile(profile)
    this.set({ profile })
    if (this.state.status === 'searching') this.sendFind()
  }

  /** Roll a new random name and avatar. */
  rerollName() {
    const p = this.state.profile
    this.setProfile({ name: pickName(this.names, p.gender, p.name), avatar: pickAvatar(p.avatar) })
  }

  /** Change province preferences; a running search restarts with them. */
  setPrefs(patch: Partial<Prefs>) {
    const prefs = { ...this.state.prefs, ...patch }
    savePrefs(prefs)
    this.set({ prefs })
    if (this.state.status === 'searching') this.sendFind()
  }

  cancel() {
    this.wantSearch = false
    this.send({ t: 'cancel' })
    this.set({ status: 'idle' })
  }

  leave() {
    this.wantSearch = false
    this.send({ t: 'leave' })
  }

  say(text: string) {
    text = text.trim()
    if (!text || this.state.status !== 'chatting') return
    const id = randomId()
    this.send({ t: 'msg', text, id })
    this.push({ id, from: 'me', text, ts: Date.now() })
  }

  /** Send a muffin sticker. */
  sticker(id: string) {
    if (this.state.status !== 'chatting' || !STICKERS.some((s) => s.id === id)) return
    const line = randomId()
    this.send({ t: 'sticker', id, text: line })
    this.push({ id: line, from: 'me', text: '', sticker: id, ts: Date.now() })
  }

  /** React to a message; the same emoji again takes it off. */
  react(lineId: string, emoji: string) {
    if (this.state.status !== 'chatting' || !REACTIONS.includes(emoji)) return
    const line = this.state.lines.find((l) => l.id === lineId)
    if (!line || line.from === 'sys') return
    const next = line.reacts?.me === emoji ? '' : emoji
    this.send({ t: 'react', id: lineId, text: next })
    this.setReact(lineId, 'me', next)
  }

  private setReact(lineId: string, who: 'me' | 'them', emoji: string) {
    this.set({ lines: this.state.lines.map((l) => (l.id === lineId ? { ...l, reacts: { ...l.reacts, [who]: emoji || undefined } } : l)) })
  }

  typing(on: boolean) {
    if (this.state.status === 'chatting') this.send({ t: 'typing', on })
  }

  report(reason: string) {
    this.wantSearch = false
    this.send({ t: 'report', reason })
  }

  /** "Chặn": end the chat and never meet this person again, without a report. */
  block() {
    this.wantSearch = false
    this.send({ t: 'block' })
  }

  /** "Muốn tám tiếp": works during the chat and for 2 minutes after it ends. */
  keep() {
    const s = this.state
    if ((s.status === 'chatting' || s.status === 'ended') && !s.peerPair && (s.keep === 'none' || s.keep === 'asked')) this.send({ t: 'keep' })
  }

  // ---------- private rooms ----------

  /** Make a private room; the server answers with a code for the link. */
  createRoom() {
    if (this.state.status === 'chatting') return
    this.wantSearch = false
    this.set({ status: this.state.status === 'connecting' ? 'connecting' : 'idle' })
    this.sendRoom({ t: 'room_create' })
  }
  /** Open a friend's private room link. */
  joinRoom(code: string) {
    this.wantSearch = false
    this.sendRoom({ t: 'room_join', id: code })
  }
  private sendRoom(msg: Record<string, unknown>) {
    this.pendingRoom = this.send(msg) ? null : msg
  }
  cancelRoom() {
    this.pendingRoom = null
    this.send({ t: 'room_cancel' })
    this.set({ room: null })
  }

  // ---------- chat again with a friend ----------

  callFriend(pair: string) {
    if (this.state.status === 'chatting') return
    this.send({ t: 'call', pair })
  }
  acceptCall() {
    const c = this.state.call
    if (c?.from === 'peer') this.send({ t: 'call_accept', pair: c.pair })
  }
  declineCall() {
    const c = this.state.call
    if (!c) return
    this.send(c.from === 'peer' ? { t: 'call_decline', pair: c.pair } : { t: 'call_cancel' })
    this.set({ call: null })
  }

  // ---------- games ----------

  /** In a chat this invites the stranger; while searching it starts a game against the muffin. */
  inviteGame(game: GameKind) {
    if (this.state.status === 'searching') {
      if (SOLO_GAMES.includes(game)) this.send({ t: 'solo_start', game })
      return
    }
    this.send({ t: 'game_invite', game })
  }
  acceptGame() {
    this.send({ t: 'game_accept' })
  }
  declineGame() {
    this.send({ t: 'game_decline' })
  }
  move(data: Record<string, unknown>) {
    this.send({ t: this.state.game?.solo ? 'solo_move' : 'game_move', data })
    onSound('tap')
  }
  quitGame() {
    if (this.state.game?.solo) {
      this.send({ t: 'solo_quit' })
      this.set({ game: null })
      return
    }
    this.send({ t: 'game_quit' })
  }

  // ---------- friends ----------

  dm(pair: string, text: string) {
    text = text.trim()
    const f = this.state.friends[pair]
    if (!text || !f) return
    const line: ChatLine = { id: randomId(), from: 'me', text, ts: Date.now(), status: 'sending' }
    this.updateFriend(pair, { lines: [...f.lines, line] })
    if (!this.send({ t: 'dm', pair, text, id: line.id })) this.markDM(pair, line.id, 'failed')
  }

  dmTyping(pair: string, on: boolean) {
    this.send({ t: 'dm_typing', pair, on })
  }

  readFriend(pair: string) {
    if (this.state.friends[pair]?.unread) this.updateFriend(pair, { unread: 0 })
  }

  renameFriend(pair: string, name: string) {
    name = name.trim().slice(0, 24)
    if (name) this.updateFriend(pair, { name })
  }

  removeFriend(pair: string) {
    this.send({ t: 'unpair', pair })
    const friends = { ...this.state.friends }
    delete friends[pair]
    saveFriends(friends)
    this.set({ friends })
  }

  private updateFriend(pair: string, patch: Partial<Friend>) {
    const f = this.state.friends[pair]
    if (!f) return
    const friends = { ...this.state.friends, [pair]: { ...f, ...patch } }
    saveFriends(friends)
    this.set({ friends })
  }

  private markDM(pair: string, id: string, status: ChatLine['status'], ts?: number) {
    const f = this.state.friends[pair]
    if (!f) return
    this.updateFriend(pair, {
      lines: f.lines.map((l) => (l.id === id ? { ...l, status, ts: ts ?? l.ts } : l)),
    })
  }

  /** What I call a friend on this device. */
  friendName(pair: string) {
    const f = this.state.friends[pair]
    return f ? `${f.emoji} ${f.name}` : 'Bồ quen'
  }

  // ---------- incoming ----------

  private push(line: ChatLine) {
    this.set({ lines: [...this.state.lines, line] })
  }

  private sys(text: string) {
    this.push({ id: randomId(), from: 'sys', text, ts: Date.now() })
  }

  private finishChat(end: EndInfo) {
    saveLastChat(this.state.lines)
    this.set({ status: 'ended', end, peerTyping: false, game: null, gameInvite: null })
  }

  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  private onMessage(m: any) {
    switch (m.t) {
      case 'welcome':
        this.set({ online: m.online, guess: m.guess || '' })
        break
      case 'online':
        this.set({ online: m.n })
        break
      case 'searching':
        this.set({ status: 'searching' })
        break
      case 'matched':
        this.wantSearch = false
        if (this.state.status === 'chatting') saveLastChat(this.state.lines)
        this.set({
          status: 'chatting', peerCountry: m.country || '', peerRegion: m.region || '', lines: [], end: null, peerTyping: false,
          peerPair: typeof m.pair === 'string' ? m.pair : '', keep: m.pair ? 'done' : 'none', call: null, game: null, gameInvite: null,
          room: null, privateChat: !!m.private,
          peerName: typeof m.name === 'string' ? m.name : '', peerGender: m.gender === 'nam' || m.gender === 'nu' ? m.gender : '',
          peerAvatar: isAvatar(m.avatar) ? m.avatar : '',
        })
        onSound('match')
        break
      case 'msg':
        this.set({ peerTyping: false })
        this.push({ id: typeof m.id === 'string' ? m.id : randomId(), from: 'them', text: m.text, ts: m.ts })
        onSound('msg')
        break
      case 'sticker':
        if (!STICKERS.some((s) => s.id === m.id)) break
        this.set({ peerTyping: false })
        this.push({ id: typeof m.line === 'string' ? m.line : randomId(), from: 'them', text: '', sticker: m.id, ts: m.ts })
        onSound('msg')
        break
      case 'react':
        if (typeof m.id === 'string' && (m.emoji === '' || REACTIONS.includes(m.emoji))) {
          this.setReact(m.id, 'them', m.emoji)
          if (m.emoji) onSound('tap')
        }
        break
      case 'typing':
        this.set({ peerTyping: !!m.on })
        break
      case 'ended':
        // We pressed "Next": the old chat ended, we're already searching again.
        if (m.by === 'you' && m.reason === 'skip') break
        this.finishChat({ reason: m.reason, by: m.by })
        break
      case 'banned':
        this.wantSearch = false
        this.set({ status: 'banned' })
        break
      case 'room_code':
        this.set({ room: { code: m.code, expires: m.expires } })
        break
      case 'room_fail':
        this.toast(m.reason === 'self' ? 'Đây là phòng của bồ mà, gửi link cho bạn đi' : m.reason === 'busy' ? 'Chủ phòng đang tám với người khác rồi' : 'Phòng này đóng rồi hoặc link sai, nhờ bạn tạo phòng mới nha')
        break
      case 'masked':
        this.toast('Mấy từ bậy đã được che với người kia 🙊')
        break
      case 'slow_down':
        this.toast('Từ từ thôi bồ, gõ nhanh quá à 😵')
        break
      case 'keep_sent':
        this.set({ keep: 'sent' })
        this.toast('Đã rủ tám tiếp. Người lạ cũng bấm là thành bồ quen 🤝')
        break
      case 'keep_req':
        if (this.state.status === 'chatting' || this.state.status === 'ended') this.set({ keep: 'asked' })
        break
      case 'keep_fail':
        this.set({ keep: 'none' })
        this.toast('Người lạ off mất rồi 🥲')
        break
      case 'kept': {
        // late: this chat isn't on screen any more (we moved on), so don't touch the current one.
        const here = !m.late && (this.state.status === 'chatting' || this.state.status === 'ended')
        const friend = newFriend(m.pair, m.expires, here ? this.state.lines.filter((l) => l.from !== 'sys') : [])
        const friends = { ...this.state.friends, [m.pair]: friend }
        saveFriends(friends)
        this.set({ friends, friendOnline: { ...this.state.friendOnline, [m.pair]: true } })
        if (here) {
          this.set({ keep: 'done' })
          this.sys(`Hai bồ đã thành bồ quen 🤝 Lần sau rủ tám lại được. Lưu trong máy 30 ngày, tên: ${friend.emoji} ${friend.name}`)
        } else {
          this.toast(`Người lạ hồi nãy đồng ý tám tiếp rồi 🤝 Tên: ${friend.emoji} ${friend.name}`)
        }
        break
      }
      case 'call':
        if (!this.state.friends[m.pair] || this.state.status === 'chatting') break
        this.set({ call: { pair: m.pair, from: 'peer' } })
        onSound('invite')
        break
      case 'call_sent':
        this.set({ call: { pair: m.pair, from: 'me' } })
        break
      case 'call_declined':
        if (this.state.call?.pair === m.pair) this.toast(`${this.friendName(m.pair)} chưa rảnh, để lúc khác nha`)
        this.set({ call: null })
        break
      case 'call_cancel':
        if (this.state.call?.pair === m.pair && this.state.call?.from === 'peer') this.set({ call: null })
        break
      case 'call_fail':
        this.set({ call: null })
        this.toast(m.reason === 'busy' ? `${this.friendName(m.pair)} đang tám với người khác rồi` : m.reason === 'gone' ? 'Lời rủ hết hạn mất rồi' : `${this.friendName(m.pair)} đang off 😴`)
        break
      case 'solo_end':
        if (this.state.game?.solo) this.set({ game: null })
        if (m.reason === 'matched') this.toast('Có người tới rồi nè! 🎉')
        break
      case 'game_invited':
        this.set({ gameInvite: { game: m.game, from: 'me' }, game: null })
        break
      case 'game_invite':
        this.set({ gameInvite: { game: m.game, from: 'peer' }, game: null })
        onSound('invite')
        break
      case 'game_declined':
        if (this.state.gameInvite?.from === 'me') this.toast('Người lạ chưa muốn chơi 🥲')
        this.set({ gameInvite: null })
        break
      case 'game_state': {
        const g = this.state.game
        const solo = !!m.solo
        if (solo && this.state.status !== 'searching') break // a late frame after we got matched
        const prev = g && g.kind === m.game && !!g.solo === solo ? g.state : null
        const snd = gameSound(m.game, prev, m.state)
        this.set({ gameInvite: null, game: { kind: m.game, state: m.state, solo } })
        if (snd) onSound(snd)
        break
      }
      case 'game_error':
        if (GAME_ERRORS[m.error]) this.toast(GAME_ERRORS[m.error])
        break
      case 'game_end':
        if (m.by === 'peer') this.toast('Người lạ thoát game rồi')
        this.set({ game: null })
        break
      case 'presence_all':
        this.set({ friendOnline: m.online || {} })
        break
      case 'presence':
        this.set({ friendOnline: { ...this.state.friendOnline, [m.pair]: m.online } })
        break
      case 'dm': {
        const f = this.state.friends[m.pair]
        if (!f) break
        this.updateFriend(m.pair, {
          lines: [...f.lines, { id: m.id || randomId(), from: 'them', text: m.text, ts: m.ts }],
          unread: f.unread + 1,
        })
        this.set({ friendTyping: { ...this.state.friendTyping, [m.pair]: false } })
        break
      }
      case 'dm_ok':
        this.markDM(m.pair, m.id, 'sent', m.ts)
        break
      case 'dm_fail':
        this.markDM(m.pair, m.id, 'failed')
        this.toast('Bạn kia đang off, chưa gửi được 😴')
        break
      case 'dm_typing':
        this.set({ friendTyping: { ...this.state.friendTyping, [m.pair]: !!m.on } })
        break
      case 'unpaired': {
        if (!this.state.friends[m.pair]) break
        const friends = { ...this.state.friends }
        delete friends[m.pair]
        saveFriends(friends)
        this.set({ friends })
        break
      }
      case 'replaced':
        this.toast('lo1234 đang mở ở tab khác')
        break
    }
  }
}

