// Everything alo1234 keeps lives on the device (localStorage). The server never stores chat messages.

const K = {
  cid: 'alo.cid',
  age: 'alo.age18',
  friends: 'alo.friends',
  last: 'alo.lastchat',
}

const DAY = 24 * 60 * 60 * 1000

function read<T>(key: string, fallback: T): T {
  try {
    const v = localStorage.getItem(key)
    return v ? (JSON.parse(v) as T) : fallback
  } catch {
    return fallback
  }
}

function write(key: string, v: unknown) {
  try {
    localStorage.setItem(key, JSON.stringify(v))
  } catch {
    /* storage full or blocked: ignore */
  }
}

export function randomId(): string {
  const b = new Uint8Array(16)
  crypto.getRandomValues(b)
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

export const clearLastChat = () => localStorage.removeItem(K.last)
