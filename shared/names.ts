// Display names. The server's /api/names (backend/internal/names/names.json) is the real list;
// this copy is only used until it loads, or when offline.
export type Gender = 'nam' | 'nu' | ''
export type NameLists = { nam: string[]; nu: string[] }

export const DEFAULT_NAMES: NameLists = {"nam": ["anh Minh Dưa Lưới", "anh Tuấn Trà Sữa", "anh Khoa Bánh Bao", "anh Long Cá Viên", "anh Huy Xôi Gà", "anh Nam Bột Chiên", "anh Phúc Khô Gà", "anh Đạt Bánh Tráng", "anh Bảo Ốc Len", "anh Hiếu Chè Khúc Bạch"], "nu": ["chị Linh Dâu Tây", "chị Vy Trà Đào", "chị Ngân Bánh Flan", "chị Thảo Sữa Chua", "chị My Kem Bơ", "chị Hân Bánh Bông Lan", "chị Trang Xoài Lắc", "chị Quỳnh Rau Má", "chị Ngọc Chè Bưởi", "chị Mai Bánh Mì"]}

/** A random name for this gender; "" (not saying) picks from both lists. */
export function pickName(lists: NameLists, gender: Gender, not = ''): string {
  const pool = (gender ? lists[gender] : [...lists.nam, ...lists.nu]).filter((n) => n !== not)
  if (!pool.length) return not
  return pool[Math.floor(Math.random() * pool.length)]
}

export const genderName = (g: Gender) => (g === 'nam' ? 'Nam' : g === 'nu' ? 'Nữ' : '')

/** Avatars are the mascot moods (files in /mascot). */
export const AVATARS = ['vui', 'cuoi', 'buon', 'ngacnhien', 'yeu', 'ngu', 'gian', 'nhay'] as const
export const isAvatar = (a: unknown): a is string => typeof a === 'string' && (AVATARS as readonly string[]).includes(a)
export function pickAvatar(not = ''): string {
  const pool = AVATARS.filter((a) => a !== not)
  return pool[Math.floor(Math.random() * pool.length)]
}
