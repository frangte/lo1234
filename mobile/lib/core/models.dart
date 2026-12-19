// CONTRACT shared by all lo1234 mobile code. Mirrors shared/alo.ts (web).
// Do not change names/signatures without updating every user.

enum Status { connecting, idle, searching, chatting, ended, banned }

enum From { me, them, sys }

class ChatLine {
  final String id;
  final From from;
  final String text;
  final int ts; // epoch millis
  const ChatLine({required this.id, required this.from, required this.text, required this.ts});

  Map<String, dynamic> toJson() => {'id': id, 'from': from.name, 'text': text, 'ts': ts};
  factory ChatLine.fromJson(Map<String, dynamic> j) =>
      ChatLine(id: j['id'] as String, from: From.values.byName(j['from'] as String), text: j['text'] as String, ts: j['ts'] as int);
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
class GameState {
  final String kind;
  final Map<String, dynamic> state;
  const GameState(this.kind, this.state);
}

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
