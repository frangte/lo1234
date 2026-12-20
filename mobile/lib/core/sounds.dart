import 'package:audioplayers/audioplayers.dart';

/// Notification sounds (assets/sounds). Respects the phone's silent switch.
class Sounds {
  static final _players = <String, AudioPlayer>{};
  static bool _ready = false;

  static Future<void> _init() async {
    if (_ready) return;
    _ready = true;
    await AudioPlayer.global.setAudioContext(AudioContextConfig(respectSilence: true).build());
  }

  /// [name]: match, msg, tap, turn, win, lose, reveal, invite, go, splash, boom, sunk.
  static Future<void> play(String name) async {
    try {
      await _init();
      final p = _players.putIfAbsent(name, () => AudioPlayer()..setPlayerMode(PlayerMode.lowLatency));
      await p.stop();
      await p.setVolume(name == 'msg' ? 0.6 : 0.8);
      await p.play(AssetSource('sounds/$name.mp3'));
    } catch (_) {
      /* no audio: stay quiet */
    }
  }
}

/// Which sound a new game state deserves, comparing it with the previous one. Port of web gameSound().
String? gameSound(String kind, Map<String, dynamic>? prev, Map<String, dynamic> next) {
  int asInt(Object? v) => v is num ? v.toInt() : -1;
  final you = asInt(next['you']);
  final w = asInt(next['winner']);
  final pw = prev == null ? -1 : asInt(prev['winner']);
  if (next.containsKey('winner') && w >= 0 && (prev == null || pw != w)) {
    return w == 2 ? 'reveal' : (w == you ? 'win' : 'lose');
  }
  if (kind == 'tau' && next['last'] is Map && next['last'].toString() != prev?['last'].toString()) {
    final r = (next['last'] as Map)['result'];
    return r == 'miss' ? 'splash' : (r == 'sunk' ? 'sunk' : 'boom');
  }
  if ((kind == 'rps' || kind == 'wyr' || kind == 'nhanh') && next['last'] != null && next['last'].toString() != prev?['last'].toString()) {
    if (kind == 'wyr') return 'reveal';
    final lw = next['last'] is Map ? asInt((next['last'] as Map)['winner']) : -1;
    return lw == 2 ? 'reveal' : (lw == you ? 'win' : 'lose');
  }
  if (kind == 'tau' && next['playing'] != true) return null;
  if (next.containsKey('turn') && asInt(next['turn']) == you && w < 0 &&
      (prev == null || asInt(prev['turn']) != you || pw >= 0)) {
    return 'turn';
  }
  return null;
}
