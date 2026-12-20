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

  /// [name] is 'match' or 'msg'.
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
