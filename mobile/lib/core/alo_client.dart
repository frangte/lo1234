// CONTRACT: the API every screen uses. Agent "core" implements the bodies;
// UI agents only read the fields and call the methods below.
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'models.dart';
import 'names.dart';
import 'sounds.dart';

class AloClient extends ChangeNotifier {
  // ---- state (read-only for UI) ----
  bool connected = false;
  Status status = Status.connecting;
  int online = 0;
  List<ChatLine> lines = [];
  bool peerTyping = false;
  String peerCountry = '';
  String peerRegion = ''; // province code of the stranger ('' if hidden/unknown)
  String peerName = ''; // display name the stranger picked
  String peerGender = ''; // 'nam' | 'nu' | ''
  String myName = ''; // my random display name, kept on this device only
  String myGender = ''; // 'nam' | 'nu' | '' (not saying)
  String myAvatar = ''; // mascot mood shown to strangers
  String peerAvatar = ''; // the stranger's mascot mood ('' = unknown)
  String guess = ''; // province code guessed by the server from IP
  Prefs prefs = const Prefs();
  EndInfo? end;
  GameInvite? gameInvite;
  GameState? game;
  String? toast; // short message to show; cleared automatically after ~2.6s
  bool ageOk = false; // user confirmed 18+

  // ---- kết nối lại ----
  Map<String, Friend> friends = {}; // bồ quen, by pair id (kept on this device, 30 days)
  Map<String, bool> friendOnline = {};
  Keep keep = Keep.none; // "muốn tám tiếp" in the current/just-ended chat
  String peerPair = ''; // set when this chat is with a bồ quen who agreed to chat again
  FriendCall? friendCall; // an open "rủ tám lại" invite
  PrivateRoom? room; // my private room, waiting for a friend
  bool privateChat = false; // this chat came from a private room link
  Map<String, dynamic>? _pendingRoom; // room_create / room_join asked for before the socket was open

  /// Canned messages: conversation starters and quick replies.
  Presets presets = defaultPresets;
  AppTheme theme = AppTheme.auto;

  /// Server address, e.g. ws://192.168.1.10:8080/ws or wss://lo1234.vn/ws
  final String wsUrl;
  AloClient({required this.wsUrl});

  // ---- private ----
  static const _kCid = 'alo.cid';
  static const _kAge = 'alo.age18';
  static const _kPrefs = 'alo.region';
  static const _kTheme = 'alo.theme';
  static const _kProfile = 'alo.profile';
  static const _kPalette = 'alo.palette';
  static const _kSound = 'alo.sound';

  /// Notification sounds on/off (same key as the web).
  bool sound = true;

  /// Background palette id (lib/widgets/palettes.dart), same key as the web.
  String palette = 'bot-mi';
  static const _kNames = 'alo.names';
  static const _kFriends = 'alo.friends';
  static const _kPresets = 'alo.presets';

  static const _friendNames = ['Mèo Đêm', 'Cú Mất Ngủ', 'Bánh Tráng', 'Trà Đá', 'Gấu Lười', 'Sứa Chill', 'Cá Mập Hiền', 'Khoai Lang', 'Vịt Bầu', 'Mây Lang Thang', 'Ếch Xanh', 'Bò Bía'];
  static const _friendEmojis = ['🐱', '🦉', '🌯', '🧋', '🐻', '🪼', '🦈', '🍠', '🦆', '☁️', '🐸', '🌮'];

  Map<String, List<String>> _names = defaultNames;

  static final Random _rng = Random.secure();

  SharedPreferences? _sp;
  String _deviceId = '';
  WebSocketChannel? _ch;
  StreamSubscription<dynamic>? _sub;
  bool _open = false;
  int _gen = 0; // connection generation; stale callbacks are ignored
  int _retry = 0;
  bool _wantSearch = false;
  bool _disposed = false;
  Timer? _toastTimer;
  Timer? _reconnectTimer;

  static String _hex(int bytes) {
    final b = StringBuffer();
    for (var i = 0; i < bytes; i++) {
      b.write(_rng.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return b.toString();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Load device id, prefs, ageOk, theme from storage, then connect (auto-reconnect).
  Future<void> init() async {
    try {
      final sp = await SharedPreferences.getInstance();
      _sp = sp;

      var id = sp.getString(_kCid) ?? '';
      // web storage.ts stores JSON strings; tolerate a quoted value.
      if (id.length >= 2 && id.startsWith('"') && id.endsWith('"')) {
        id = id.substring(1, id.length - 1);
      }
      if (!RegExp(r'^[a-zA-Z0-9-]{16,64}$').hasMatch(id)) {
        id = _hex(16);
        await sp.setString(_kCid, id);
      }
      _deviceId = id;

      ageOk = sp.getBool(_kAge) ?? false;

      final raw = sp.getString(_kPrefs);
      if (raw != null && raw.isNotEmpty) {
        try {
          final j = jsonDecode(raw);
          if (j is Map) {
            final r = j['region'];
            final s = j['same'];
            final h = j['hide'];
            prefs = Prefs(
              region: r is String ? r : '',
              same: s is bool ? s : false,
              hide: h is bool ? h : false,
            );
          }
        } catch (_) {
          /* bad stored prefs: keep defaults */
        }
      }

      final rawProfile = sp.getString(_kProfile);
      if (rawProfile != null && rawProfile.isNotEmpty) {
        try {
          final j = jsonDecode(rawProfile);
          if (j is Map) {
            final n = j['name'];
            final g = j['gender'];
            myName = n is String ? n : '';
            myGender = g == 'nam' || g == 'nu' ? g as String : '';
            final a = j['avatar'];
            myAvatar = isAvatar(a) ? a as String : '';
          }
        } catch (_) {
          /* bad stored profile: pick a new one */
        }
      }
      final cached = _parseNames(sp.getString(_kNames));
      if (cached != null) _names = cached;
      friends = _readFriends(sp.getString(_kFriends));
      final cachedPresets = _parsePresets(sp.getString(_kPresets));
      if (cachedPresets != null) presets = cachedPresets;

      palette = sp.getString(_kPalette) ?? palette;
      sound = sp.getString(_kSound) != '0';
      switch (sp.getString(_kTheme)) {
        case 'light':
          theme = AppTheme.light;
        case 'dark':
          theme = AppTheme.dark;
        default:
          theme = AppTheme.auto;
      }
    } catch (_) {
      // Storage unavailable: run with an ephemeral id.
      if (_deviceId.isEmpty) _deviceId = _hex(16);
    }
    if (myName.isEmpty || !isAvatar(myAvatar)) {
      setProfile(
        name: myName.isEmpty ? pickName(_names, myGender) : myName,
        avatar: isAvatar(myAvatar) ? myAvatar : pickAvatar(),
      );
    }
    _notify();
    _connect();
    unawaited(_loadNames());
    unawaited(_loadPresets());
  }

  // ---------- bồ quen (stored like the web: alo.friends) ----------

  static Map<String, Friend> _readFriends(String? raw) {
    final out = <String, Friend>{};
    if (raw == null || raw.isEmpty) return out;
    try {
      final j = jsonDecode(raw);
      if (j is! Map) return out;
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final v in j.values) {
        final f = Friend.fromJson(v);
        if (f != null && f.expires > now) out[f.pair] = f;
      }
    } catch (_) {/* bad stored list */}
    return out;
  }

  void _saveFriends() {
    _sp?.setString(_kFriends, jsonEncode({for (final e in friends.entries) e.key: e.value.toJson()}));
  }

  /// What I call a friend on this device, e.g. "🐱 Mèo Đêm".
  String friendName(String pair) {
    final f = friends[pair];
    return f == null ? 'Bồ quen' : '${f.emoji} ${f.name}';
  }

  /// Friends, online first, newest first.
  List<Friend> get friendList {
    final l = friends.values.toList();
    l.sort((a, b) {
      final on = (friendOnline[b.pair] == true ? 1 : 0) - (friendOnline[a.pair] == true ? 1 : 0);
      return on != 0 ? on : b.created - a.created;
    });
    return l;
  }

  // ---------- tin nhắn mẫu ----------

  static Presets? _parsePresets(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return Presets.fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadPresets() async {
    try {
      final r = await http.get(Uri.parse('$_apiBase/api/presets')).timeout(const Duration(seconds: 8));
      if (r.statusCode != 200) return;
      final body = utf8.decode(r.bodyBytes);
      final p = _parsePresets(body);
      if (p == null) return;
      presets = p;
      await _sp?.setString(_kPresets, body);
      _notify();
    } catch (_) {
      /* offline or old server */
    }
  }

  // ---------- profile (kept on this device only) ----------

  /// http(s) base of the API, from the WebSocket URL ("wss://x/ws" -> "https://x").
  String get _apiBase => wsUrl.replaceFirst(RegExp(r'^ws'), 'http').replaceFirst(RegExp(r'/ws/?$'), '');

  static Map<String, List<String>>? _parseNames(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final j = jsonDecode(raw);
      if (j is! Map) return null;
      List<String> list(Object? v) => v is List ? v.whereType<String>().where((s) => s.trim().isNotEmpty).toList() : <String>[];
      final nam = list(j['nam']);
      final nu = list(j['nu']);
      if (nam.isEmpty || nu.isEmpty) return null;
      return {'nam': nam, 'nu': nu};
    } catch (_) {
      return null;
    }
  }

  /// Fetch the current name lists; keep the cached/built-in ones if that fails.
  Future<void> _loadNames() async {
    try {
      final r = await http.get(Uri.parse('$_apiBase/api/names')).timeout(const Duration(seconds: 8));
      if (r.statusCode != 200) return;
      final body = utf8.decode(r.bodyBytes);
      final l = _parseNames(body);
      if (l == null) return;
      _names = l;
      await _sp?.setString(_kNames, body);
    } catch (_) {
      /* offline or old server */
    }
  }

  /// Change my name/gender. Changing gender alone picks a name from that list.
  void setProfile({String? name, String? gender, String? avatar}) {
    if (gender != null && gender != myGender && name == null) {
      name = pickName(_names, gender);
    }
    myGender = gender ?? myGender;
    myName = name ?? myName;
    myAvatar = avatar ?? myAvatar;
    _sp?.setString(_kProfile, jsonEncode({'name': myName, 'gender': myGender, 'avatar': myAvatar}));
    _notify();
    if (status == Status.searching) _sendFind();
  }

  /// Roll a new random name and avatar.
  void rerollName() => setProfile(name: pickName(_names, myGender, not: myName), avatar: pickAvatar(not: myAvatar));

  // ---------- connection ----------

  void _connect() {
    if (_disposed || _ch != null) return;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    final gen = ++_gen;
    final WebSocketChannel ch;
    try {
      ch = WebSocketChannel.connect(Uri.parse('$wsUrl?cid=$_deviceId'));
    } catch (_) {
      _scheduleReconnect();
      return;
    }
    _ch = ch;
    _open = false;

    _sub = ch.stream.listen(
      (data) {
        if (gen != _gen) return;
        if (!_open) _onOpen(gen);
        _onFrame(data);
      },
      onError: (Object _) => _onClose(gen),
      onDone: () => _onClose(gen),
      cancelOnError: true,
    );

    unawaited(_awaitReady(ch, gen));
  }

  Future<void> _awaitReady(WebSocketChannel ch, int gen) async {
    try {
      await ch.ready;
    } catch (_) {
      _onClose(gen);
      return;
    }
    if (gen == _gen && !_open) _onOpen(gen);
  }

  void _onOpen(int gen) {
    if (gen != _gen || _disposed) return;
    _open = true;
    _retry = 0;
    connected = true;
    if (status == Status.connecting) status = Status.idle;
    _notify();
    _send({'t': 'hello', 'pairs': friends.keys.toList()});
    if (_wantSearch) find();
    final pending = _pendingRoom;
    if (pending != null) {
      _pendingRoom = null;
      _send(pending);
    }
  }

  // ---- phòng riêng ----

  /// Make a private room; the server answers with a code for the link.
  void createRoom() {
    if (status == Status.chatting) return;
    _wantSearch = false;
    if (status == Status.searching) status = Status.idle;
    _sendRoom({'t': 'room_create'});
    _notify();
  }

  /// Join a friend's private room by its 6-letter code.
  void joinRoom(String code) {
    _wantSearch = false;
    _sendRoom({'t': 'room_join', 'id': code.trim().toUpperCase()});
  }

  void cancelRoom() {
    _pendingRoom = null;
    _send({'t': 'room_cancel'});
    room = null;
    _notify();
  }

  void _sendRoom(Map<String, dynamic> msg) => _pendingRoom = _send(msg) ? null : msg;

  void _onClose(int gen) {
    if (gen != _gen || _ch == null) return; // already handled for this connection
    final ch = _ch;
    _ch = null;
    _open = false;
    _sub?.cancel();
    _sub = null;
    try {
      ch?.sink.close();
    } catch (_) {}
    if (_disposed) return;

    final wasChatting = status == Status.chatting;
    connected = false;
    peerTyping = false;
    game = null;
    gameInvite = null;
    friendCall = null;
    room = null;
    friendOnline = {};
    _setSolo(false);
    _notify();
    if (wasChatting) _finishChat(const EndInfo('disconnect', 'you'));
    if (status == Status.searching) _wantSearch = true;
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (_disposed) return;
    final ms = min(1000 * pow(2, min(_retry, 4)).toInt(), 15000);
    _retry++;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(milliseconds: ms), _connect);
  }

  bool _send(Map<String, dynamic> msg) {
    final ch = _ch;
    if (ch == null || !_open) return false;
    try {
      ch.sink.add(jsonEncode(msg));
      return true;
    } catch (_) {
      return false;
    }
  }

  void _showToast(String text) {
    _toastTimer?.cancel();
    toast = text;
    _notify();
    _toastTimer = Timer(const Duration(milliseconds: 2600), () {
      toast = null;
      _notify();
    });
  }

  // ---- stranger chat ----

  /// Start/next search (sends prefs).
  void find() {
    _wantSearch = true;
    status = Status.searching;
    lines = [];
    end = null;
    peerTyping = false;
    game = null;
    gameInvite = null;
    peerCountry = '';
    peerRegion = '';
    peerName = '';
    peerGender = '';
    peerAvatar = '';
    peerPair = '';
    keep = Keep.none;
    room = null;
    privateChat = false;
    _setSolo(false);
    _notify();
    _sendFind();
  }

  void _sendFind() {
    _send({
      't': 'find',
      'region': prefs.region,
      'same': prefs.same && prefs.region.isNotEmpty,
      'hide': prefs.hide,
      'name': myName,
      'gender': myGender,
      'avatar': myAvatar,
    });
  }

  /// Stop searching.
  void cancel() {
    _wantSearch = false;
    _send({'t': 'cancel'});
    status = Status.idle;
    _notify();
  }

  void leave() {
    _wantSearch = false;
    _send({'t': 'leave'});
  }

  void say(String text) {
    final t = text.trim();
    if (t.isEmpty || status != Status.chatting) return;
    final id = _hex(16);
    _send({'t': 'msg', 'text': t, 'id': id});
    _push(ChatLine(id: id, from: From.me, text: t, ts: DateTime.now().millisecondsSinceEpoch));
  }

  /// Send a muffin sticker.
  void sendSticker(String id) {
    if (status != Status.chatting || !isSticker(id)) return;
    final line = _hex(16);
    _send({'t': 'sticker', 'id': id, 'text': line});
    _push(ChatLine(id: line, from: From.me, text: '', sticker: id, ts: DateTime.now().millisecondsSinceEpoch));
  }

  /// React to a message; the same emoji again takes it off.
  void react(String lineId, String emoji) {
    if (status != Status.chatting || !reactions.contains(emoji)) return;
    final i = lines.indexWhere((l) => l.id == lineId);
    if (i < 0 || lines[i].from == From.sys) return;
    final next = lines[i].reactMe == emoji ? '' : emoji;
    _send({'t': 'react', 'id': lineId, 'text': next});
    _setReact(lineId, me: next);
  }

  void _setReact(String lineId, {String? me, String? them}) {
    lines = [for (final l in lines) l.id == lineId ? l.withReact(me: me, them: them) : l];
    _notify();
  }

  void typing(bool on) {
    if (status == Status.chatting) _send({'t': 'typing', 'on': on});
  }

  void report(String reason) {
    _wantSearch = false;
    _send({'t': 'report', 'reason': reason});
  }

  /// "Chặn": end the chat and never meet this person again, without a report.
  void block() {
    _wantSearch = false;
    _send({'t': 'block'});
  }

  // ---- kết nối lại ----

  /// "Muốn tám tiếp": during the chat and for 2 minutes after it ends.
  void sendKeep() {
    if ((status == Status.chatting || status == Status.ended) && peerPair.isEmpty && (keep == Keep.none || keep == Keep.asked)) {
      _send({'t': 'keep'});
    }
  }

  /// "Rủ tám": invite an online bồ quen to chat again.
  void callFriend(String pair) {
    if (status == Status.chatting) return;
    _send({'t': 'call', 'pair': pair});
  }

  void acceptCall() {
    final cl = friendCall;
    if (cl != null && cl.from == 'peer') _send({'t': 'call_accept', 'pair': cl.pair});
  }

  /// Say no to a friend's invite, or take back mine.
  void declineCall() {
    final cl = friendCall;
    if (cl == null) return;
    _send(cl.from == 'peer' ? {'t': 'call_decline', 'pair': cl.pair} : {'t': 'call_cancel'});
    friendCall = null;
    _notify();
  }

  // ---- games ----

  /// In a chat this invites the stranger; while searching it starts a game against the muffin.
  void inviteGame(String kind) {
    if (status == Status.searching) {
      if (soloGames.contains(kind)) _send({'t': 'solo_start', 'game': kind});
      return;
    }
    _send({'t': 'game_invite', 'game': kind});
  }

  void acceptGame() => _send({'t': 'game_accept'});
  void declineGame() => _send({'t': 'game_decline'});
  void move(Map<String, dynamic> data) {
    _send({'t': game?.solo == true ? 'solo_move' : 'game_move', 'data': data});
    if (sound) unawaited(Sounds.play('tap'));
  }

  void quitGame() {
    if (game?.solo == true) {
      _send({'t': 'solo_quit'});
      game = null;
      _setSolo(false);
      _notify();
      return;
    }
    _send({'t': 'game_quit'});
  }

  void _setSolo(bool on) => soloGameNow = on;

  // ---- settings ----
  void setPrefs({String? region, bool? same, bool? hide}) {
    prefs = prefs.copyWith(region: region, same: same, hide: hide);
    _sp?.setString(_kPrefs, jsonEncode({'region': prefs.region, 'same': prefs.same, 'hide': prefs.hide}));
    _notify();
    if (status == Status.searching) _sendFind();
  }

  void confirmAge() {
    ageOk = true;
    _sp?.setBool(_kAge, true);
    _notify();
  }

  void setSound(bool on) {
    sound = on;
    _sp?.setString(_kSound, on ? '1' : '0');
    _notify();
  }

  void setPalette(String id) {
    palette = id;
    _sp?.setString(_kPalette, id);
    _notify();
  }

  void setTheme(AppTheme t) {
    theme = t;
    final sp = _sp;
    if (sp != null) {
      if (t == AppTheme.auto) {
        sp.remove(_kTheme);
      } else {
        sp.setString(_kTheme, t.name);
      }
    }
    _notify();
  }

  // ---------- incoming ----------

  void _push(ChatLine line) {
    lines = [...lines, line];
    _notify();
  }

  void _finishChat(EndInfo e) {
    status = Status.ended;
    end = e;
    peerTyping = false;
    game = null;
    gameInvite = null;
    _notify();
  }

  static String _str(Object? v) => v is String ? v : '';
  static int? _int(Object? v) => v is num ? v.toInt() : null;

  void _onFrame(dynamic data) {
    try {
      final String text;
      if (data is String) {
        text = data;
      } else if (data is List<int>) {
        text = utf8.decode(data);
      } else {
        return;
      }
      final m = jsonDecode(text);
      if (m is Map<String, dynamic>) _onMessage(m);
    } catch (_) {
      /* ignore bad frames */
    }
  }

  void _onMessage(Map<String, dynamic> m) {
    switch (m['t']) {
      case 'welcome':
        online = _int(m['online']) ?? online;
        guess = _str(m['guess']);
        _notify();
      case 'online':
        online = _int(m['n']) ?? online;
        _notify();
      case 'searching':
        status = Status.searching;
        _notify();
      case 'matched':
        _wantSearch = false;
        status = Status.chatting;
        peerCountry = _str(m['country']);
        peerRegion = _str(m['region']);
        peerName = _str(m['name']);
        peerGender = const {'nam', 'nu'}.contains(m['gender']) ? m['gender'] as String : '';
        peerAvatar = isAvatar(m['avatar']) ? m['avatar'] as String : '';
        peerPair = _str(m['pair']);
        keep = peerPair.isNotEmpty ? Keep.done : Keep.none;
        room = null;
        privateChat = m['private'] == true;
        lines = [];
        end = null;
        peerTyping = false;
        friendCall = null;
        game = null;
        gameInvite = null;
        _setSolo(false);
        _notify();
        if (sound) unawaited(Sounds.play('match'));
      case 'react':
        final id = _str(m['id']);
        final emoji = _str(m['emoji']);
        if (id.isEmpty || (emoji.isNotEmpty && !reactions.contains(emoji))) break;
        _setReact(id, them: emoji);
        if (emoji.isNotEmpty && sound) unawaited(Sounds.play('tap'));
      case 'sticker':
        if (!isSticker(m['id'])) break;
        peerTyping = false;
        _push(ChatLine(
          id: _str(m['line']).isNotEmpty ? _str(m['line']) : _hex(16),
          from: From.them,
          text: '',
          sticker: _str(m['id']),
          ts: _int(m['ts']) ?? DateTime.now().millisecondsSinceEpoch,
        ));
        if (sound) unawaited(Sounds.play('msg'));
      case 'msg':
        peerTyping = false;
        _push(ChatLine(
          id: _str(m['id']).isNotEmpty ? _str(m['id']) : _hex(16),
          from: From.them,
          text: _str(m['text']),
          ts: _int(m['ts']) ?? DateTime.now().millisecondsSinceEpoch,
        ));
        if (sound) unawaited(Sounds.play('msg'));
      case 'typing':
        peerTyping = m['on'] == true;
        _notify();
      case 'ended':
        final reason = _str(m['reason']);
        final by = _str(m['by']);
        // We pressed "Next": the old chat ended, we're already searching again.
        if (by == 'you' && reason == 'skip') break;
        _finishChat(EndInfo(reason, by));
      case 'banned':
        _wantSearch = false;
        status = Status.banned;
        _notify();
      case 'room_code':
        room = PrivateRoom(_str(m['code']), _int(m['expires']) ?? 0);
        _notify();
      case 'room_fail':
        final reason = _str(m['reason']);
        _showToast(reason == 'self'
            ? 'Đây là phòng của bồ mà, gửi link cho bạn đi'
            : reason == 'busy'
                ? 'Chủ phòng đang tám với người khác rồi'
                : 'Phòng này đóng rồi hoặc mã sai, nhờ bạn tạo phòng mới nha');
      case 'masked':
        _showToast('Mấy từ bậy đã được che với người kia 🙊');
      case 'slow_down':
        _showToast('Từ từ thôi bồ, gõ nhanh quá à 😵');
      case 'game_invited':
        gameInvite = GameInvite(_str(m['game']), 'me');
        game = null;
        _notify();
      case 'game_invite':
        gameInvite = GameInvite(_str(m['game']), 'peer');
        game = null;
        _notify();
        if (sound) unawaited(Sounds.play('invite'));
      case 'game_declined':
        final mine = gameInvite?.from == 'me';
        gameInvite = null;
        if (mine) {
          _showToast('Người lạ chưa muốn chơi 🥲');
        } else {
          _notify();
        }
      case 'game_state':
        final st = m['state'];
        final kind = _str(m['game']);
        final solo = m['solo'] == true;
        if (solo && status != Status.searching) break; // a late frame after we got matched
        final prev = game?.kind == kind && (game?.solo ?? false) == solo ? game?.state : null;
        gameInvite = null;
        _setSolo(solo);
        game = GameState(kind, st is Map ? Map<String, dynamic>.from(st) : <String, dynamic>{}, solo: solo);
        _notify();
        final snd = gameSound(kind, prev, game!.state);
        if (sound && snd != null) unawaited(Sounds.play(snd));
      case 'game_error':
        const errors = {
          'word_format': 'Phải là từ có đúng 2 tiếng nha',
          'word_chain': 'Phải bắt đầu bằng tiếng cuối của từ trước',
          'word_used': 'Từ này nói rồi, nghĩ từ khác đi',
        };
        final msg = errors[_str(m['error'])];
        if (msg != null) _showToast(msg);
      case 'game_end':
        game = null;
        if (m['by'] == 'peer') {
          _showToast('Người lạ thoát game rồi');
        } else {
          _notify();
        }
      case 'solo_end':
        if (game?.solo == true) {
          game = null;
          _setSolo(false);
        }
        if (m['reason'] == 'matched') {
          _showToast('Có người tới rồi nè! 🎉');
        } else {
          _notify();
        }
      case 'keep_sent':
        keep = Keep.sent;
        _showToast('Đã rủ tám tiếp. Người lạ cũng bấm là thành bồ quen 🤝');
      case 'keep_req':
        if (status == Status.chatting || status == Status.ended) {
          keep = Keep.asked;
          _notify();
        }
      case 'keep_fail':
        keep = Keep.none;
        _showToast('Người lạ off mất rồi 🥲');
      case 'kept':
        final pair = _str(m['pair']);
        if (pair.isEmpty) break;
        // late: that chat isn't on screen any more, so don't touch the current one.
        final here = m['late'] != true && (status == Status.chatting || status == Status.ended);
        final i = _rng.nextInt(_friendNames.length);
        final f = Friend(
          pair: pair,
          name: _friendNames[i],
          emoji: _friendEmojis[i],
          created: DateTime.now().millisecondsSinceEpoch,
          expires: _int(m['expires']) ?? DateTime.now().add(const Duration(days: 30)).millisecondsSinceEpoch,
          lines: here ? lines.where((l) => l.from != From.sys).toList() : const [],
        );
        friends = {...friends, pair: f};
        friendOnline = {...friendOnline, pair: true};
        _saveFriends();
        if (here) {
          keep = Keep.done;
          _push(ChatLine(
            id: _hex(16),
            from: From.sys,
            text: 'Hai bồ đã thành bồ quen 🤝 Lần sau rủ tám lại được. Lưu trong máy 30 ngày, tên: ${f.emoji} ${f.name}',
            ts: DateTime.now().millisecondsSinceEpoch,
          ));
        } else {
          _showToast('Người lạ hồi nãy đồng ý tám tiếp rồi 🤝 Tên: ${f.emoji} ${f.name}');
        }
      case 'presence_all':
        final on = m['online'];
        friendOnline = on is Map ? {for (final e in on.entries) e.key.toString(): e.value == true} : {};
        _notify();
      case 'presence':
        friendOnline = {...friendOnline, _str(m['pair']): m['online'] == true};
        _notify();
      case 'unpaired':
        final pair = _str(m['pair']);
        if (!friends.containsKey(pair)) break;
        friends = {...friends}..remove(pair);
        _saveFriends();
        _notify();
      case 'call':
        final pair = _str(m['pair']);
        if (!friends.containsKey(pair) || status == Status.chatting) break;
        friendCall = FriendCall(pair, 'peer');
        _notify();
        if (sound) unawaited(Sounds.play('invite'));
      case 'call_sent':
        friendCall = FriendCall(_str(m['pair']), 'me');
        _notify();
      case 'call_declined':
        final pair = _str(m['pair']);
        final mine = friendCall?.pair == pair;
        friendCall = null;
        if (mine) {
          _showToast('${friendName(pair)} chưa rảnh, để lúc khác nha');
        } else {
          _notify();
        }
      case 'call_cancel':
        if (friendCall?.pair == _str(m['pair']) && friendCall?.from == 'peer') {
          friendCall = null;
          _notify();
        }
      case 'call_fail':
        final pair = _str(m['pair']);
        friendCall = null;
        final reason = _str(m['reason']);
        _showToast(reason == 'busy'
            ? '${friendName(pair)} đang tám với người khác rồi'
            : reason == 'gone'
                ? 'Lời rủ hết hạn mất rồi'
                : '${friendName(pair)} đang off 😴');
      case 'replaced':
        _showToast('lo1234 đang mở ở chỗ khác');
      default:
        break;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _gen++;
    _toastTimer?.cancel();
    _reconnectTimer?.cancel();
    _sub?.cancel();
    _sub = null;
    try {
      _ch?.sink.close();
    } catch (_) {}
    _ch = null;
    super.dispose();
  }
}
