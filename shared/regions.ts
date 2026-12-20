// Vietnam's 34 provinces after the 2025 merger, north to south. Codes match backend/internal/region.
export const REGIONS: { code: string; name: string }[] = [
  { code: 'tuyenquang', name: 'Tuyên Quang' }, { code: 'caobang', name: 'Cao Bằng' }, { code: 'laichau', name: 'Lai Châu' },
  { code: 'laocai', name: 'Lào Cai' }, { code: 'thainguyen', name: 'Thái Nguyên' }, { code: 'dienbien', name: 'Điện Biên' },
  { code: 'langson', name: 'Lạng Sơn' }, { code: 'sonla', name: 'Sơn La' }, { code: 'phutho', name: 'Phú Thọ' },
  { code: 'bacninh', name: 'Bắc Ninh' }, { code: 'quangninh', name: 'Quảng Ninh' }, { code: 'hanoi', name: 'Hà Nội' },
  { code: 'haiphong', name: 'Hải Phòng' }, { code: 'hungyen', name: 'Hưng Yên' }, { code: 'ninhbinh', name: 'Ninh Bình' },
  { code: 'thanhhoa', name: 'Thanh Hóa' }, { code: 'nghean', name: 'Nghệ An' }, { code: 'hatinh', name: 'Hà Tĩnh' },
  { code: 'quangtri', name: 'Quảng Trị' }, { code: 'hue', name: 'Huế' }, { code: 'danang', name: 'Đà Nẵng' },
  { code: 'quangngai', name: 'Quảng Ngãi' }, { code: 'gialai', name: 'Gia Lai' }, { code: 'daklak', name: 'Đắk Lắk' },
  { code: 'khanhhoa', name: 'Khánh Hòa' }, { code: 'lamdong', name: 'Lâm Đồng' }, { code: 'dongnai', name: 'Đồng Nai' },
  { code: 'tayninh', name: 'Tây Ninh' }, { code: 'hcm', name: 'TP.HCM' }, { code: 'dongthap', name: 'Đồng Tháp' },
  { code: 'vinhlong', name: 'Vĩnh Long' }, { code: 'angiang', name: 'An Giang' }, { code: 'cantho', name: 'Cần Thơ' },
  { code: 'camau', name: 'Cà Mau' },
]

export const regionName = (code: string) => REGIONS.find((r) => r.code === code)?.name ?? ''

/** Lowercase, no diacritics: lets "da nang" or "đà nẵng" find "Đà Nẵng". */
export const fold = (s: string) =>
  s.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/đ/g, 'd').replace(/[^a-z0-9]/g, '')

/** Provinces people can pick for now. The server still accepts all 34. */
export const ACTIVE_REGIONS = ['hcm', 'hanoi']
export const isActiveRegion = (code: string) => ACTIVE_REGIONS.includes(code)
