// Everything lo1234 keeps lives on the device. The server never stores chat messages.
// Storage is pluggable: localStorage on the web, a synchronous key-value store on mobile.

export type KV = {
  getItem(key: string): string | null
  setItem(key: string, value: string): void
  removeItem(key: string): void
}

const memory = new Map<string, string>()
let kv: KV =
  typeof localStorage !== 'undefined'
    ? localStorage
    : { getItem: (k) => memory.get(k) ?? null, setItem: (k, v) => void memory.set(k, v), removeItem: (k) => void memory.delete(k) }

/** Call once at startup on platforms without localStorage, before using AloClient. */
export function setKV(store: KV) {
  kv = store
}

const K = {
  cid: 'alo.cid',
  age: 'alo.age18',
  friends: 'alo.friends',
  last: 'alo.lastchat',
  prefs: 'alo.region',
  profile: 'alo.profile',
  names: 'alo.names',
  presets: 'alo.presets',
}

const DAY = 24 * 60 * 60 * 1000

function read<T>(key: string, fallback: T): T {
  try {
    const v = kv.getItem(key)
    return v ? (JSON.parse(v) as T) : fallback
  } catch {
    return fallback
  }
}

function write(key: string, v: unknown) {
  try {
    kv.setItem(key, JSON.stringify(v))
  } catch {
    /* storage full or blocked: ignore */
  }
}

export function randomId(): string {
  const b = new Uint8Array(16)
  if (typeof crypto !== 'undefined' && crypto.getRandomValues) crypto.getRandomValues(b)
  else for (let i = 0; i < b.length; i++) b[i] = Math.floor(Math.random() * 256)
  return Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('')
}

/** Anonymous device id. Used only so "report" and "keep in touch" work. */
export function deviceId(): string {
  let id = read<string>(K.cid, '')
  if (!id) {
    id = randomId()
    write(K.cid, id)
  }
  return id
}

export const ageOk = () => read<boolean>(K.age, false)
export const setAgeOk = () => write(K.age, true)

export type ChatLine = {
  id: string
  from: 'me' | 'them' | 'sys'
  text: string
  ts: number
  status?: 'sending' | 'sent' | 'failed'
  /** A muffin sticker (Lottie file name in /lottie); text is empty then. */
  sticker?: string
  /** Reactions on this message: mine and the other person's. */
  reacts?: { me?: string; them?: string }
}

export type Friend = {
  pair: string
  name: string
  emoji: string
  created: number
  expires: number
  lines: ChatLine[]
  unread: number
}

const NAMES = ['Mèo Đêm', 'Cú Mất Ngủ', 'Bánh Tráng', 'Trà Đá', 'Gấu Lười', 'Sứa Chill', 'Cá Mập Hiền', 'Khoai Lang', 'Vịt Bầu', 'Mây Lang Thang', 'Ếch Xanh', 'Bò Bía']
const EMOJIS = ['🐱', '🦉', '🌯', '🧋', '🐻', '🪼', '🦈', '🍠', '🦆', '☁️', '🐸', '🌮']

export function loadFriends(): Record<string, Friend> {
  const all = read<Record<string, Friend>>(K.friends, {})
  const now = Date.now()
  let changed = false
  for (const id of Object.keys(all)) {
    if (all[id].expires < now) {
      delete all[id]
      changed = true
    }
  }
  if (changed) write(K.friends, all)
  return all
}

export const saveFriends = (f: Record<string, Friend>) => write(K.friends, f)

export function newFriend(pair: string, expires: number, lines: ChatLine[]): Friend {
  const i = Math.floor(Math.random() * NAMES.length)
  return { pair, name: NAMES[i], emoji: EMOJIS[i], created: Date.now(), expires, lines, unread: 0 }
}

/** The last stranger chat is kept for 1 day so it can be re-read. */
export function saveLastChat(lines: ChatLine[]) {
  if (lines.filter((l) => l.from !== 'sys').length < 2) return
  write(K.last, { savedAt: Date.now(), lines })
}

export function loadLastChat(): ChatLine[] | null {
  const v = read<{ savedAt: number; lines: ChatLine[] } | null>(K.last, null)
  if (!v || Date.now() - v.savedAt > DAY) return null
  return v.lines
}

export const clearLastChat = () => kv.removeItem(K.last)

/** Province preferences. region "" = not chosen yet. */
export type Prefs = { region: string; same: boolean; hide: boolean }
export const loadPrefs = (): Prefs => ({ region: '', same: false, hide: false, ...read<Partial<Prefs>>(K.prefs, {}) })
export const savePrefs = (p: Prefs) => write(K.prefs, p)

/** Who I am to strangers. Lives only on this device; sent with each "find" and never stored by the server. */
export type Profile = { name: string; gender: 'nam' | 'nu' | ''; avatar: string }
export const loadProfile = (): Profile => ({ name: '', gender: '', avatar: '', ...read<Partial<Profile>>(K.profile, {}) })
export const saveProfile = (p: Profile) => write(K.profile, p)

/** Last name lists fetched from the server. */
export const loadNameLists = <T>(): T | null => read<T | null>(K.names, null)
export const saveNameLists = (l: unknown) => write(K.names, l)

/** Canned messages from the server (backend/internal/presets/presets.json). */
export type Presets = { goi_chuyen: string[]; tra_loi_nhanh: string[] }
export const loadPresets = (): Presets | null => read<Presets | null>(K.presets, null)
export const savePresets = (p: Presets) => write(K.presets, p)
