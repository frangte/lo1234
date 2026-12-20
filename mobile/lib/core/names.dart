import 'dart:math';

/// Display names. The server's /api/names (backend/internal/names/names.json) is the real list;
/// this copy is only used until it loads, or when offline.
const Map<String, List<String>> defaultNames = {
  'nam': [
    'anh Minh Dưa Lưới',
    'anh Tuấn Trà Sữa',
    'anh Khoa Bánh Bao',
    'anh Long Cá Viên',
    'anh Huy Xôi Gà',
    'anh Nam Bột Chiên',
    'anh Phúc Khô Gà',
    'anh Đạt Bánh Tráng',
    'anh Bảo Ốc Len',
    'anh Hiếu Chè Khúc Bạch',
  ],
  'nu': [
    'chị Linh Dâu Tây',
    'chị Vy Trà Đào',
    'chị Ngân Bánh Flan',
    'chị Thảo Sữa Chua',
    'chị My Kem Bơ',
    'chị Hân Bánh Bông Lan',
    'chị Trang Xoài Lắc',
    'chị Quỳnh Rau Má',
    'chị Ngọc Chè Bưởi',
    'chị Mai Bánh Mì',
  ],
};

final Random _rng = Random();

/// A random name for [gender] ('nam' | 'nu'); '' (not saying) picks from both lists.
String pickName(Map<String, List<String>> lists, String gender, {String not = ''}) {
  final pool = (gender == 'nam' || gender == 'nu'
          ? (lists[gender] ?? const <String>[])
          : [...?lists['nam'], ...?lists['nu']])
      .where((n) => n != not)
      .toList();
  if (pool.isEmpty) return not;
  return pool[_rng.nextInt(pool.length)];
}

String genderName(String g) => g == 'nam' ? 'Nam' : (g == 'nu' ? 'Nữ' : '');

/// Avatars are the mascot moods (assets/mascot/<mood>.svg).
const avatars = ['vui', 'cuoi', 'buon', 'ngacnhien', 'yeu', 'ngu', 'gian', 'nhay'];
bool isAvatar(Object? a) => a is String && avatars.contains(a);
String pickAvatar({String not = ''}) {
  final pool = avatars.where((a) => a != not).toList();
  return pool[_rng.nextInt(pool.length)];
}
