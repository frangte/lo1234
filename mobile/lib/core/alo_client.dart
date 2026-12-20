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
    _send({'t': 'hello', 'pairs': <String>[]});
    if (_wantSearch) find();
  }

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
    _send({'t': 'msg', 'text': t});
    _push(ChatLine(id: _hex(16), from: From.me, text: t, ts: DateTime.now().millisecondsSinceEpoch));
  }

  void typing(bool on) {
    if (status == Status.chatting) _send({'t': 'typing', 'on': on});
  }

  void report(String reason) {
    _wantSearch = false;
    _send({'t': 'report', 'reason': reason});
  }

  // ---- games ----
  void inviteGame(String kind) => _send({'t': 'game_invite', 'game': kind}); // 'ttt'|'c4'|'rps'|'wyr'
  void acceptGame() => _send({'t': 'game_accept'});
  void declineGame() => _send({'t': 'game_decline'});
  void move(Map<String, dynamic> data) {
    _send({'t': 'game_move', 'data': data});
    if (sound) unawaited(Sounds.play('tap'));
  }
  void quitGame() => _send({'t': 'game_quit'});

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
        lines = [];
        _notify();
        if (sound) unawaited(Sounds.play('match'));
      case 'msg':
        peerTyping = false;
        _push(ChatLine(
          id: _hex(16),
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
        final prev = game?.kind == kind ? game?.state : null;
        gameInvite = null;
        game = GameState(kind, st is Map ? Map<String, dynamic>.from(st) : <String, dynamic>{});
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
