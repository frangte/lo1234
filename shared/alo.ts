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
} from './storage'

export type GameKind = 'ttt' | 'c4' | 'rps' | 'wyr'

export type Status = 'connecting' | 'idle' | 'searching' | 'chatting' | 'ended' | 'banned'

export type EndInfo = { reason: string; by: 'you' | 'peer' }

export type State = {
  connected: boolean
  status: Status
  online: number
  lines: ChatLine[]
  peerTyping: boolean
  peerCountry: string
  peerRegion: string
  guess: string
  prefs: Prefs
  end: EndInfo | null
  keep: 'none' | 'sent' | 'asked' | 'done'
  gameInvite: { game: GameKind; from: 'me' | 'peer' } | null
  game: { kind: GameKind; state: any } | null // eslint-disable-line @typescript-eslint/no-explicit-any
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
  guess: '',
  prefs: loadPrefs(),
  end: null,
  keep: 'none',
  gameInvite: null,
  game: null,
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

/** Point the client at a server, e.g. configure({ wsUrl: () => 'wss://lo1234.vn/ws' }). */
export function configure(opts: { wsUrl: () => string }) {
  wsURL = opts.wsUrl
}

export class AloClient {
  state: State = initial()
  private ws: WebSocket | null = null
  private listeners = new Set<Listener>()
  private retry = 0
  private wantSearch = false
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
    const ws = new WebSocket(`${wsURL()}?cid=${deviceId()}`)
    this.ws = ws
    ws.onopen = () => {
      this.retry = 0
      this.set({ connected: true, status: this.state.status === 'connecting' ? 'idle' : this.state.status })
      this.send({ t: 'hello', pairs: Object.keys(this.state.friends) })
      if (this.wantSearch) this.find()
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
      this.set({ connected: false, friendOnline: {}, peerTyping: false, game: null, gameInvite: null })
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
      status: 'searching', lines: [], end: null, peerTyping: false, keep: 'none',
      game: null, gameInvite: null, peerCountry: '', peerRegion: '',
    })
    this.sendFind()
  }

  private sendFind() {
    const p = this.state.prefs
    this.send({ t: 'find', region: p.region, same: p.same && !!p.region, hide: p.hide })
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
    this.send({ t: 'msg', text })
    this.push({ id: randomId(), from: 'me', text, ts: Date.now() })
  }

  typing(on: boolean) {
    if (this.state.status === 'chatting') this.send({ t: 'typing', on })
  }

  report(reason: string) {
    this.wantSearch = false
    this.send({ t: 'report', reason })
  }

  keep() {
    if (this.state.keep === 'none' || this.state.keep === 'asked') this.send({ t: 'keep' })
  }

  // ---------- games ----------

  inviteGame(game: GameKind) {
    this.send({ t: 'game_invite', game })
  }
  acceptGame() {
    this.send({ t: 'game_accept' })
  }
  declineGame() {
    this.send({ t: 'game_decline' })
  }
  move(data: Record<string, unknown>) {
    this.send({ t: 'game_move', data })
  }
  quitGame() {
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
        this.set({ status: 'chatting', peerCountry: m.country || '', peerRegion: m.region || '', lines: [] })
        break
      case 'msg':
        this.set({ peerTyping: false })
        this.push({ id: randomId(), from: 'them', text: m.text, ts: m.ts })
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
      case 'slow_down':
        this.toast('Từ từ thôi bồ, gõ nhanh quá à 😵')
        break
      case 'keep_sent':
        this.set({ keep: 'sent' })
        break
      case 'keep_req':
        this.set({ keep: 'asked' })
        break
      case 'kept': {
        const friend = newFriend(m.pair, m.expires, this.state.lines.filter((l) => l.from !== 'sys'))
        const friends = { ...this.state.friends, [m.pair]: friend }
        saveFriends(friends)
        this.set({ keep: 'done', friends, friendOnline: { ...this.state.friendOnline, [m.pair]: true } })
        this.sys(`Hai bạn đã thành bạn bè 🤝 Lưu trong máy 30 ngày, tên: ${friend.emoji} ${friend.name}`)
        break
      }
      case 'game_invited':
        this.set({ gameInvite: { game: m.game, from: 'me' }, game: null })
        break
      case 'game_invite':
        this.set({ gameInvite: { game: m.game, from: 'peer' }, game: null })
        break
      case 'game_declined':
        if (this.state.gameInvite?.from === 'me') this.toast('Người lạ chưa muốn chơi 🥲')
        this.set({ gameInvite: null })
        break
      case 'game_state':
        this.set({ gameInvite: null, game: { kind: m.game, state: m.state } })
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

