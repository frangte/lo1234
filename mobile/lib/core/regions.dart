// Vietnam's 34 provinces after the 2025 merger, north to south.
// Codes match shared/regions.ts and backend/internal/region.

class Region {
  final String code;
  final String name;
  const Region(this.code, this.name);
}

const List<Region> regions = [
  Region('tuyenquang', 'Tuyên Quang'),
  Region('caobang', 'Cao Bằng'),
  Region('laichau', 'Lai Châu'),
  Region('laocai', 'Lào Cai'),
  Region('thainguyen', 'Thái Nguyên'),
  Region('dienbien', 'Điện Biên'),
  Region('langson', 'Lạng Sơn'),
  Region('sonla', 'Sơn La'),
  Region('phutho', 'Phú Thọ'),
  Region('bacninh', 'Bắc Ninh'),
  Region('quangninh', 'Quảng Ninh'),
  Region('hanoi', 'Hà Nội'),
  Region('haiphong', 'Hải Phòng'),
  Region('hungyen', 'Hưng Yên'),
  Region('ninhbinh', 'Ninh Bình'),
  Region('thanhhoa', 'Thanh Hóa'),
  Region('nghean', 'Nghệ An'),
  Region('hatinh', 'Hà Tĩnh'),
  Region('quangtri', 'Quảng Trị'),
  Region('hue', 'Huế'),
  Region('danang', 'Đà Nẵng'),
  Region('quangngai', 'Quảng Ngãi'),
  Region('gialai', 'Gia Lai'),
  Region('daklak', 'Đắk Lắk'),
  Region('khanhhoa', 'Khánh Hòa'),
  Region('lamdong', 'Lâm Đồng'),
  Region('dongnai', 'Đồng Nai'),
  Region('tayninh', 'Tây Ninh'),
  Region('hcm', 'TP.HCM'),
  Region('dongthap', 'Đồng Tháp'),
  Region('vinhlong', 'Vĩnh Long'),
  Region('angiang', 'An Giang'),
  Region('cantho', 'Cần Thơ'),
  Region('camau', 'Cà Mau'),
];

/// Province name for a code, '' if unknown.
String regionName(String code) {
  for (final r in regions) {
    if (r.code == code) return r.name;
  }
  return '';
}

const Map<String, String> _groups = {
  'a': 'àáạảãâầấậẩẫăằắặẳẵ',
  'e': 'èéẹẻẽêềếệểễ',
  'i': 'ìíịỉĩ',
  'o': 'òóọỏõôồốộổỗơờớợởỡ',
  'u': 'ùúụủũưừứựửữ',
  'y': 'ỳýỵỷỹ',
  'd': 'đ',
};

final Map<int, String> _fold = () {
  final m = <int, String>{};
  _groups.forEach((base, chars) {
    for (final c in chars.runes) {
      m[c] = base;
    }
  });
  return m;
}();

/// Lowercase, no diacritics, only a-z0-9: "đà nẵng" / "da nang" → "danang".
String fold(String s) {
  final b = StringBuffer();
  for (final c in s.toLowerCase().runes) {
    final mapped = _fold[c];
    if (mapped != null) {
      b.write(mapped);
    } else if ((c >= 0x61 && c <= 0x7a) || (c >= 0x30 && c <= 0x39)) {
      b.writeCharCode(c);
    }
    // everything else (spaces, punctuation, combining marks U+0300–036F) is dropped
  }
  return b.toString();
}

/// Provinces people can pick for now. The server still accepts all 34.
const activeRegions = ['hcm', 'hanoi'];
bool isActiveRegion(String code) => activeRegions.contains(code);
