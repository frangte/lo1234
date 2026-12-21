// CONTRACT shared by all lo1234 mobile code. Mirrors shared/alo.ts (web).
// Do not change names/signatures without updating every user.

enum Status { connecting, idle, searching, chatting, ended, banned }

enum From { me, them, sys }

class ChatLine {
  final String id;
  final From from;
  final String text;
  final int ts; // epoch millis

  /// A muffin sticker (file name in assets/lottie); text is empty then.
  final String sticker;

  /// Reactions: mine and the other person's ('' = none).
  final String reactMe;
  final String reactThem;
  const ChatLine(
      {required this.id, required this.from, required this.text, required this.ts, this.sticker = '', this.reactMe = '', this.reactThem = ''});

  ChatLine withReact({String? me, String? them}) =>
      ChatLine(id: id, from: from, text: text, ts: ts, sticker: sticker, reactMe: me ?? reactMe, reactThem: them ?? reactThem);

  Map<String, dynamic> toJson() => {
        'id': id,
        'from': from.name,
        'text': text,
        'ts': ts,
        if (sticker.isNotEmpty) 'sticker': sticker,
        if (reactMe.isNotEmpty || reactThem.isNotEmpty)
          'reacts': {if (reactMe.isNotEmpty) 'me': reactMe, if (reactThem.isNotEmpty) 'them': reactThem},
      };
  factory ChatLine.fromJson(Map<String, dynamic> j) => ChatLine(
        id: j['id'] as String,
        from: From.values.byName(j['from'] as String),
        text: j['text'] as String,
        ts: j['ts'] as int,
        sticker: isSticker(j['sticker']) ? j['sticker'] as String : '',
        reactMe: j['reacts'] is Map && reactions.contains((j['reacts'] as Map)['me']) ? (j['reacts'] as Map)['me'] as String : '',
        reactThem: j['reacts'] is Map && reactions.contains((j['reacts'] as Map)['them']) ? (j['reacts'] as Map)['them'] as String : '',
      );
}

/// Reactions on a message (same list on the server and the web). Double-tap = the first one.
const reactions = ['❤️', '😂', '😮', '😢', '👍', '😡'];

/// Muffin stickers: (id, name). Lottie files in assets/lottie; same list on the server and the web.
const stickers = <(String, String)>[
  ('vui', 'Vui'),
  ('cuoi', 'Cười'),
  ('yeu', 'Thương'),
  ('ngacnhien', 'Ngạc nhiên'),
  ('buon', 'Buồn'),
  ('gian', 'Giận'),
  ('ngu', 'Buồn ngủ'),
  ('nhay', 'Nhảy cẫng'),
  ('cho', 'Đi dạo'),
  ('win', 'Ăn mừng'),
  ('lose', 'Xỉu'),
  ('dance-quay', 'Quẩy'),
  ('dance-lac', 'Lắc'),
  ('dance-floss', 'Floss'),
  ('dance-moonwalk', 'Moonwalk'),
  ('dance-siuuu', 'Siuuu'),
];

bool isSticker(Object? id) => id is String && stickers.any((s) => s.$1 == id);

String stickerName(String id) {
  for (final s in stickers) {
    if (s.$1 == id) return s.$2;
  }
  return '';
}

/// Why a chat ended. reason: skip | leave | disconnect | report. by: you | peer.
class EndInfo {
  final String reason;
  final String by;
  const EndInfo(this.reason, this.by);
}

/// Game kinds: 'ttt' | 'c4' | 'rps' | 'wyr'. Invite from: 'me' | 'peer'.
class GameInvite {
  final String game;
  final String from;
  const GameInvite(this.game, this.from);
}

/// A running game. `state` is the raw JSON object from the server (see docs/protocol.md
/// and backend/internal/game): e.g. ttt {board:[9], turn, winner, line, you}.
/// `solo` = a game against the muffin (bot) while waiting for a match.
class GameState {
  final String kind;
  final Map<String, dynamic> state;
  final bool solo;
  const GameState(this.kind, this.state, {this.solo = false});
}

/// True while the running game is against the muffin; game texts say "Muffin" instead of "Người lạ".
bool soloGameNow = false;

/// Games the muffin can play (backend/internal/game/bot.go).
const soloGames = ['caro', 'ttt', 'c4', 'tau'];

/// "Muốn tám tiếp": none → sent (I asked) / asked (they asked) → done (bồ quen).
enum Keep { none, sent, asked, done }

/// A stranger we both chose to keep ("bồ quen"). Same JSON as the web (shared/storage.ts).
class Friend {
  final String pair;
  final String name;
  final String emoji;
  final int created;
  final int expires;
  final List<ChatLine> lines;
  final int unread;
  const Friend({required this.pair, required this.name, required this.emoji, required this.created, required this.expires, this.lines = const [], this.unread = 0});

  Map<String, dynamic> toJson() =>
      {'pair': pair, 'name': name, 'emoji': emoji, 'created': created, 'expires': expires, 'lines': [for (final l in lines) l.toJson()], 'unread': unread};

  static Friend? fromJson(Object? j) {
    if (j is! Map) return null;
    final pair = j['pair'], name = j['name'], emoji = j['emoji'], created = j['created'], expires = j['expires'];
    if (pair is! String || name is! String || emoji is! String || created is! num || expires is! num) return null;
    final lines = <ChatLine>[];
    final raw = j['lines'];
    if (raw is List) {
      for (final l in raw) {
        try {
          if (l is Map) lines.add(ChatLine.fromJson(Map<String, dynamic>.from(l)));
        } catch (_) {/* skip a bad line */}
      }
    }
    final unread = j['unread'];
    return Friend(pair: pair, name: name, emoji: emoji, created: created.toInt(), expires: expires.toInt(), lines: lines, unread: unread is num ? unread.toInt() : 0);
  }
}

/// My private room ("phòng riêng") waiting for a friend to open the link.
class PrivateRoom {
  final String code;
  final int expires;
  const PrivateRoom(this.code, this.expires);

  /// The web link a friend opens (WEB_URL at build time, e.g. --dart-define=WEB_URL=https://lo1234.tinymap.live).
  String get link => '${const String.fromEnvironment('WEB_URL', defaultValue: 'https://lo1234.tinymap.live')}/r/$code';
}

/// An open "rủ tám lại" invite. from: 'me' | 'peer'.
class FriendCall {
  final String pair;
  final String from;
  const FriendCall(this.pair, this.from);
}

/// Canned messages from the server (backend/internal/presets/presets.json).
class Presets {
  final List<String> goiChuyen;
  final List<String> traLoiNhanh;
  const Presets(this.goiChuyen, this.traLoiNhanh);

  static Presets? fromJson(Object? j) {
    if (j is! Map) return null;
    List<String>? list(Object? v) => v is List && v.every((x) => x is String) ? v.cast<String>() : null;
    final a = list(j['goi_chuyen']), b = list(j['tra_loi_nhanh']);
    if (a == null || b == null) return null;
    return Presets(a, b);
  }
}

/// Built in so the chips work before the server answers.
const defaultPresets = Presets(
  ['Món ăn khuya ruột của bồ là gì?', 'Giờ này bồ đang làm gì đó?', 'Bồ là cú đêm hay chim sáng?', 'Trà sữa hay cà phê muối?'],
  ['Hi bồ 👋', 'Haha', 'Thật hả?', 'Kể nghe coi', 'Chơi game hông?'],
);

/// Province preferences. region '' = not chosen. Codes: see core/regions.dart.
class Prefs {
  final String region;
  final bool same;
  final bool hide;
  const Prefs({this.region = '', this.same = false, this.hide = false});
  Prefs copyWith({String? region, bool? same, bool? hide}) =>
      Prefs(region: region ?? this.region, same: same ?? this.same, hide: hide ?? this.hide);
}

enum AppTheme { auto, light, dark }
