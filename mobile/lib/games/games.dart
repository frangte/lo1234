// CONTRACT for game widgets. Agent "games" implements; agent "ui" only uses these names.
// Port 1:1 of web/src/components/games/Games.tsx.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import '../core/alo_client.dart';
import '../core/models.dart';
import '../core/sounds.dart';
import '../widgets/tokens.dart';

// ---------------------------------------------------------------------------
// Game catalogue
// ---------------------------------------------------------------------------

class _GameInfo {
  final String kind;
  final String name;
  final String desc;
  final IconData icon;

  /// No longer offered in the picker, but still playable if a game of it starts (older apps can invite).
  final bool hidden;
  const _GameInfo(this.kind, this.name, this.desc, this.icon, {this.hidden = false});
}

const List<_GameInfo> _games = [
  _GameInfo('caro', 'Ca-rô 15×15', 'Năm con thẳng hàng là thắng', Icons.tag),
  _GameInfo('ttt', 'Ca-rô 3×3', 'Ba ô thẳng hàng là thắng', Icons.grid_3x3),
  _GameInfo('c4', 'Thả 4', 'Thả quân, nối 4 viên', Icons.circle_outlined),
  _GameInfo('rps', 'Oẳn tù tì', 'Búa, bao, kéo. Ra cùng lúc', Icons.back_hand_outlined, hidden: true),
  _GameInfo('ttl', 'Hai thật một xạo', 'Kể 3 điều về mình, 1 điều bịa. Đoán xem câu nào xạo', Icons.theater_comedy_outlined),
  _GameInfo('wyr', 'Bạn chọn cái nào?', 'Xem hai bồ hợp nhau cỡ nào', Icons.balance),
  _GameInfo('noitu', 'Nối từ', 'Tiếng cuối của từ trước là tiếng đầu từ sau', Icons.link),
  _GameInfo('doanso', 'Đoán số', 'Số bí mật từ 1 tới 100, ai trúng trước thắng', Icons.tag, hidden: true),
  _GameInfo('nhanh', 'Ai nhanh hơn', 'Màn hình xanh là bấm liền, 3 điểm thắng', Icons.bolt),
  _GameInfo('tau', 'Bắn tàu', 'Bắn chìm hết tàu đối thủ trước', Icons.anchor),
];

/// Who the other player is: the stranger, or the muffin while waiting for one.
String get _peerCap => soloGameNow ? 'Muffin' : 'Người lạ';
String get _peer => soloGameNow ? 'muffin' : 'người lạ';

/// Vietnamese display name: ttt→"Cờ ca-rô", c4→"Thả 4", rps→"Oẳn tù tì", wyr→"Bạn chọn cái nào?"
String gameName(String kind) {
  for (final g in _games) {
    if (g.kind == kind) return g.name;
  }
  return kind;
}

// ---------------------------------------------------------------------------
// Loose JSON helpers (server state arrives as dynamic maps/lists)
// ---------------------------------------------------------------------------

int _int(dynamic v, [int fallback = -1]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return fallback;
}

String _str(dynamic v) => v is String ? v : '';

List<dynamic> _list(dynamic v) => v is List ? v : const [];

Map<String, dynamic> _map(dynamic v) {
  if (v is Map<String, dynamic>) return v;
  if (v is Map) return v.map((k, val) => MapEntry(k.toString(), val));
  return const {};
}

/// Picks index [i] of a 2-element list, '' / 0 when missing.
String _strAt(dynamic list, int i) {
  final l = _list(list);
  return i >= 0 && i < l.length ? _str(l[i]) : '';
}

int _intAt(dynamic list, int i) {
  final l = _list(list);
  return i >= 0 && i < l.length ? _int(l[i], 0) : 0;
}

/// One-line status for the bar above the chat, e.g. "Tới lượt bồ", "2 : 1 · tới bồ ra tay".
String gameStatus(String kind, Map<String, dynamic> s) {
  final you = _int(s['you'], 0);
  if (kind == 'ttt' || kind == 'c4' || kind == 'caro') {
    final winner = _int(s['winner']);
    if (winner == 2) return 'Hoà rồi';
    if (winner == you) return 'Bồ thắng rồi 🏆';
    if (winner >= 0) return 'Bồ thua mất tiêu';
    return _int(s['turn']) == you ? 'Tới lượt bồ' : '$_peerCap đang nghĩ…';
  }
  if (kind == 'noitu' || kind == 'doanso') {
    final winner = _int(s['winner']);
    if (winner >= 0) return winner == you ? 'Bồ thắng ván này 🏆' : '$_peerCap thắng ván này';
    return _int(s['turn']) == you ? 'Tới lượt bồ' : '$_peerCap đang nghĩ…';
  }
  if (kind == 'nhanh') {
    final winner = _int(s['winner']);
    if (winner >= 0) return winner == you ? 'Bồ nhanh hơn 🏆' : 'Người lạ nhanh hơn';
    return '${_intAt(s['score'], you)} : ${_intAt(s['score'], 1 - you)} · ván ${_int(s['round'], 1)}';
  }
  if (kind == 'tau') {
    final winner = _int(s['winner']);
    if (winner >= 0) return winner == you ? 'Bồ bắn chìm hết rồi 🏆' : 'Tàu bồ chìm hết rồi';
    if (s['playing'] != true) return s['ready'] == true ? 'Chờ $_peer xếp tàu…' : 'Xếp tàu rồi bấm Sẵn sàng';
    return _int(s['turn']) == you ? 'Tới lượt bồ bắn' : '$_peerCap đang ngắm…';
  }
  final myChoice = _str(s['myChoice']);
  if (kind == 'ttl') {
    final phase = _str(s['phase']);
    final winner = _int(s['winner']);
    if (phase == 'done') return winner == 2 ? 'Hoà rồi' : (winner == you ? 'Bồ đoán trúng 🏆' : '$_peerCap đoán trúng');
    if (phase == 'write') return s['mine'] != null ? 'Chờ $_peer viết…' : 'Viết 3 câu về bồ, 1 câu xạo';
    return _int(s['myGuess']) >= 0 ? 'Chờ $_peer đoán…' : 'Đoán câu nào xạo';
  }
  if (kind == 'rps') {
    final score = s['score'];
    return '${_intAt(score, you)} : ${_intAt(score, 1 - you)} · '
        '${myChoice.isNotEmpty ? 'chờ $_peer' : 'tới bồ ra tay'}';
  }
  return myChoice.isNotEmpty ? 'Chờ $_peer chọn…' : 'Câu ${_int(s['num'], 1)} · tới bồ chọn';
}

// ---------------------------------------------------------------------------
// Palette helpers (monochrome; works in light + dark)
// ---------------------------------------------------------------------------

Color _ink(BuildContext c) => Theme.of(c).colorScheme.onSurface;
Color _bg(BuildContext c) => Theme.of(c).colorScheme.surface;
Color _soft(BuildContext c) => _ink(c).withOpacity(0.07);
Color _line(BuildContext c) => _ink(c).withOpacity(0.12);
Color _mut(BuildContext c) => _ink(c).withOpacity(0.55);

// ---------------------------------------------------------------------------
// GamePicker
// ---------------------------------------------------------------------------

/// List of the 4 games; tapping one calls client.inviteGame(kind) then onPick().
class GamePicker extends StatelessWidget {
  final AloClient client;
  final bool disabled;
  final VoidCallback onPick;

  /// Only these kinds (e.g. the muffin's games); null = all.
  final List<String>? only;
  const GamePicker({super.key, required this.client, required this.disabled, required this.onPick, this.only});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    final list = _games.where((g) => !g.hidden && (only == null || only!.contains(g.kind))).toList();
    for (var i = 0; i < list.length; i++) {
      final g = list[i];
      rows.add(_PickerRow(
        info: g,
        last: i == list.length - 1,
        onTap: disabled
            ? null
            : () {
                client.inviteGame(g.kind);
                onPick();
              },
      ));
    }
    return Opacity(
      opacity: disabled ? 0.45 : 1,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
    );
  }
}

class _PickerRow extends StatelessWidget {
  final _GameInfo info;
  final bool last;
  final VoidCallback? onTap;
  const _PickerRow({required this.info, required this.last, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final ink = _ink(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
        decoration: BoxDecoration(
          border: last ? null : Border(bottom: BorderSide(color: _line(context))),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: _soft(context), borderRadius: BorderRadius.circular(12)),
              alignment: Alignment.center,
              child: Icon(info.icon, size: 22, color: ink),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(info.name, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: ink)),
                  const SizedBox(height: 2),
                  Text(
                    info.desc,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: _mut(context)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// GameBoard
// ---------------------------------------------------------------------------

/// The board for a running game (ttt / c4 / rps / wyr), including the "Phục thù" rematch button.
class GameBoard extends StatelessWidget {
  final AloClient client;
  final GameState game;
  const GameBoard({super.key, required this.client, required this.game});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        _board(),
        Positioned.fill(child: _ResultOverlay(state: game.state)),
      ],
    );
  }

  Widget _board() {
    final s = game.state;
    switch (game.kind) {
      case 'ttt':
        return _TicTacToe(client: client, s: s);
      case 'c4':
        return _ConnectFour(client: client, s: s);
      case 'caro':
        return _Caro(client: client, s: s);
      case 'rps':
        return _RockPaper(client: client, s: s);
      case 'wyr':
        return _WouldRather(client: client, s: s);
      case 'ttl':
        return _HaiThat(client: client, s: s);
      case 'noitu':
        return _NoiTu(client: client, s: s);
      case 'doanso':
        return _DoanSo(client: client, s: s);
      case 'nhanh':
        return _Nhanh(client: client, s: s);
      case 'tau':
        return _BanTau(client: client, s: s);
      default:
        return const SizedBox.shrink();
    }
  }
}

// ---- shared pieces ---------------------------------------------------------

class _Banner extends StatelessWidget {
  final String text;
  final bool mine;
  const _Banner({required this.text, required this.mine});

  @override
  Widget build(BuildContext context) {
    final ink = _ink(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: mine ? ink : _soft(context),
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: mine ? _bg(context) : ink),
      ),
    );
  }
}

/// Turn bar for ttt / c4: inverted when it's my turn or I won.
class _TurnBar extends StatelessWidget {
  final Map<String, dynamic> s;
  const _TurnBar({required this.s});

  @override
  Widget build(BuildContext context) {
    final you = _int(s['you'], 0);
    final winner = _int(s['winner']);
    final mine = (winner == -1 && _int(s['turn']) == you) || winner == you;
    return _Banner(text: gameStatus('ttt', s), mine: mine);
  }
}

class _Hint extends StatelessWidget {
  final String text;
  final EdgeInsets padding;
  const _Hint(this.text, {this.padding = const EdgeInsets.only(bottom: 12)});

  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: _mut(context))),
      );
}

class _Rematch extends StatelessWidget {
  final AloClient client;
  final String kind;
  final Map<String, dynamic> s;
  const _Rematch({required this.client, required this.kind, required this.s});

  @override
  Widget build(BuildContext context) {
    if (_int(s['winner']) < 0) return const SizedBox.shrink();
    final ink = _ink(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Center(
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: ink,
            foregroundColor: _bg(context),
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          ),
          onPressed: () => client.inviteGame(kind),
          child: const Text('Phục thù'),
        ),
      ),
    );
  }
}

class _Reveal extends StatelessWidget {
  final List<Widget> children;
  const _Reveal({required this.children});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 14),
        padding: const EdgeInsets.only(top: 14),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: _line(context)))),
        child: DefaultTextStyle.merge(
          style: TextStyle(fontSize: 14, color: _ink(context), height: 1.35),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: children),
        ),
      );
}

// ---- Tic-tac-toe -----------------------------------------------------------

class _TicTacToe extends StatelessWidget {
  final AloClient client;
  final Map<String, dynamic> s;
  const _TicTacToe({required this.client, required this.s});

  @override
  Widget build(BuildContext context) {
    final you = _int(s['you'], 0);
    final myTurn = _int(s['winner']) == -1 && _int(s['turn']) == you;
    final board = _list(s['board']);
    final line = _list(s['line']).map((e) => _int(e)).toSet();

    Widget cell(int i) {
      final v = i < board.length ? _int(board[i]) : -1;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: AspectRatio(
            aspectRatio: 1,
            child: _TttCell(
              value: v,
              win: line.contains(i),
              index: i,
              onTap: myTurn && v == -1 ? () => client.move({'cell': i}) : null,
            ),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TurnBar(s: s),
        _Hint('Bồ đánh ${you == 0 ? 'X' : 'O'}'),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 306),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var r = 0; r < 3; r++) Row(children: [for (var c = 0; c < 3; c++) cell(r * 3 + c)]),
              ],
            ),
          ),
        ),
        _Rematch(client: client, kind: 'ttt', s: s),
      ],
    );
  }
}

class _TttCell extends StatelessWidget {
  final int value;
  final bool win;
  final int index;
  final VoidCallback? onTap;
  const _TttCell({required this.value, required this.win, required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final ink = _ink(context);
    final fg = win ? _bg(context) : ink;
    Widget? mark;
    if (value == 0) {
      mark = Icon(Icons.close, key: const ValueKey('x'), size: 52, color: fg);
    } else if (value == 1) {
      mark = Icon(Icons.circle_outlined, key: const ValueKey('o'), size: 42, color: fg);
    }
    return Semantics(
      button: true,
      label: 'Ô ${index + 1}',
      child: Material(
        color: win ? ink : _soft(context),
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 160),
              transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
              child: mark ?? const SizedBox.shrink(key: ValueKey('empty')),
            ),
          ),
        ),
      ),
    );
  }
}

// ---- Connect four ----------------------------------------------------------

class _ConnectFour extends StatelessWidget {
  final AloClient client;
  final Map<String, dynamic> s;
  const _ConnectFour({required this.client, required this.s});

  @override
  Widget build(BuildContext context) {
    final you = _int(s['you'], 0);
    final myTurn = _int(s['winner']) == -1 && _int(s['turn']) == you;
    final rows = _list(s['board']);
    final winCells = <int>{};
    for (final p in _list(s['line'])) {
      final pl = _list(p);
      if (pl.length >= 2) winCells.add(_int(pl[0]) * 100 + _int(pl[1]));
    }
    final lastL = _list(s['last']);
    final lastR = lastL.length >= 2 ? _int(lastL[0]) : -1;
    final lastC = lastL.length >= 2 ? _int(lastL[1]) : -1;
    final nCols = rows.isNotEmpty ? _list(rows.first).length : 7;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TurnBar(s: s),
        _Hint('Bồ là quân ${you == 0 ? 'đặc' : 'rỗng'}. Bấm một cột để thả'),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Container(
              padding: const EdgeInsets.all(5.5),
              decoration: BoxDecoration(color: _soft(context), borderRadius: BorderRadius.circular(16)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var c = 0; c < nCols; c++)
                    Expanded(
                      child: _C4Column(
                        col: c,
                        onTap: myTurn ? () => client.move({'col': c}) : null,
                        children: [
                          for (var r = 0; r < rows.length; r++)
                            _C4Cell(
                              value: _intAt2(rows, r, c),
                              win: winCells.contains(r * 100 + c),
                              last: r == lastR && c == lastC,
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        _Rematch(client: client, kind: 'c4', s: s),
      ],
    );
  }

  static int _intAt2(List<dynamic> rows, int r, int c) {
    final row = _list(rows[r]);
    return c < row.length ? _int(row[c]) : -1;
  }
}

/// Ca-rô 15×15. Cells are small on a phone, so the first tap only marks the cell and the second places.
class _Caro extends StatefulWidget {
  final AloClient client;
  final Map<String, dynamic> s;
  const _Caro({required this.client, required this.s});

  @override
  State<_Caro> createState() => _CaroState();
}

class _CaroState extends State<_Caro> {
  int _pick = -1; // r * 100 + c of the marked cell

  @override
  void didUpdateWidget(_Caro old) {
    super.didUpdateWidget(old);
    if (old.s['last'].toString() != widget.s['last'].toString() || old.s['turn'] != widget.s['turn']) _pick = -1;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final you = _int(s['you'], 0);
    final myTurn = _int(s['winner']) == -1 && _int(s['turn']) == you;
    final rows = _list(s['board']);
    final n = rows.length;
    final winCells = <int>{};
    for (final p in _list(s['line'])) {
      final pl = _list(p);
      if (pl.length >= 2) winCells.add(_int(pl[0]) * 100 + _int(pl[1]));
    }
    final lastL = _list(s['last']);
    final last = lastL.length >= 2 ? _int(lastL[0]) * 100 + _int(lastL[1]) : -1;
    final ink = _ink(context);
    final red = Tokens.of(context).danger;
    String mark(int v) => v == 0 ? 'X' : (v == 1 ? 'O' : '');

    void tap(int r, int c) {
      final key = r * 100 + c;
      if (_pick == key) {
        setState(() => _pick = -1);
        widget.client.move({'r': r, 'c': c});
      } else {
        setState(() => _pick = key);
      }
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TurnBar(s: s),
        _Hint('Bồ đánh ${mark(you)}. ${myTurn && _pick >= 0 ? 'Chạm lần nữa để đặt' : 'Năm con thẳng hàng là thắng'}'),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 450),
            child: AspectRatio(
              aspectRatio: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: _line(context),
                  border: Border.all(color: _line(context)),
                  borderRadius: BorderRadius.circular(10),
                ),
                clipBehavior: Clip.antiAlias,
                child: LayoutBuilder(builder: (context, box) {
                  final cell = (box.maxWidth - (n - 1)) / (n == 0 ? 1 : n);
                  return Column(
                    children: [
                      for (var r = 0; r < n; r++) ...[
                        if (r > 0) const SizedBox(height: 1),
                        SizedBox(
                          height: cell,
                          child: Row(
                            children: [
                              for (var c = 0; c < n; c++) ...[
                                if (c > 0) const SizedBox(width: 1),
                                () {
                                  final key = r * 100 + c;
                                  final v = _ConnectFour._intAt2(rows, r, c);
                                  final ghost = v == -1 && _pick == key && myTurn;
                                  final win = winCells.contains(key);
                                  final shown = ghost ? you : v;
                                  return SizedBox(
                                    width: cell,
                                    height: cell,
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: myTurn && v == -1 ? () => tap(r, c) : null,
                                      child: Container(
                                        alignment: Alignment.center,
                                        color: win ? ink : (key == last || ghost ? Color.alphaBlend(_soft(context), _bg(context)) : _bg(context)),
                                        child: Opacity(
                                          opacity: ghost ? 0.4 : 1,
                                          child: Text(
                                            mark(shown),
                                            style: TextStyle(
                                              fontSize: cell * 0.62,
                                              height: 1,
                                              fontWeight: FontWeight.w700,
                                              color: win ? _bg(context) : (shown == 1 ? red : ink),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }(),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  );
                }),
              ),
            ),
          ),
        ),
        _Rematch(client: widget.client, kind: 'caro', s: s),
      ],
    );
  }
}

/// A whole column is one tap target: tapping any cell drops into that column.
class _C4Column extends StatelessWidget {
  final int col;
  final VoidCallback? onTap;
  final List<Widget> children;
  const _C4Column({required this.col, required this.onTap, required this.children});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: 'Cột ${col + 1}',
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Column(mainAxisSize: MainAxisSize.min, children: children),
        ),
      ),
    );
  }
}

class _C4Cell extends StatelessWidget {
  final int value; // -1 empty, 0 filled, 1 ring
  final bool win;
  final bool last;
  const _C4Cell({required this.value, required this.win, required this.last});

  @override
  Widget build(BuildContext context) {
    final ink = _ink(context);
    final bg = _bg(context);
    Widget piece = LayoutBuilder(builder: (context, box) {
      final d = box.maxWidth;
      final double ringW = (d * 0.14).clamp(3.0, 6.0).toDouble();
      return Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: value == 0 ? ink : bg,
          border: value == 1 ? Border.all(color: ink, width: ringW) : null,
        ),
        alignment: Alignment.center,
        // Winning pieces get a contrasting centre dot.
        child: win && value >= 0
            ? Container(
                width: d * 0.3,
                height: d * 0.3,
                decoration: BoxDecoration(shape: BoxShape.circle, color: value == 0 ? bg : ink),
              )
            : null,
      );
    });
    if (last && value >= 0) {
      piece = TweenAnimationBuilder<double>(
        key: ValueKey('drop-$value'),
        tween: Tween(begin: -0.6, end: 0),
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutBack,
        builder: (context, t, child) => FractionalTranslation(
          translation: Offset(0, t),
          child: Opacity(opacity: (1 + t / 0.6).clamp(0.0, 1.0).toDouble(), child: child),
        ),
        child: piece,
      );
    }
    return Padding(
      padding: const EdgeInsets.all(2.5),
      child: AspectRatio(aspectRatio: 1, child: piece),
    );
  }
}

// ---- Rock paper scissors ---------------------------------------------------

class _RpsInfo {
  final String key;
  final String emoji;
  final String name;
  const _RpsInfo(this.key, this.emoji, this.name);
}

const List<_RpsInfo> _rps = [
  _RpsInfo('rock', '✊', 'Búa'),
  _RpsInfo('paper', '✋', 'Bao'),
  _RpsInfo('scissors', '✌️', 'Kéo'),
];

String _rpsEmoji(String k) {
  for (final r in _rps) {
    if (r.key == k) return r.emoji;
  }
  return '?';
}

class _RockPaper extends StatelessWidget {
  final AloClient client;
  final Map<String, dynamic> s;
  const _RockPaper({required this.client, required this.s});

  @override
  Widget build(BuildContext context) {
    final ink = _ink(context);
    final you = _int(s['you'], 0);
    final score = s['score'];
    final myChoice = _str(s['myChoice']);
    final chosen = myChoice.isNotEmpty;
    final peerChose = s['peerChose'] == true;
    final last = s['last'] == null ? null : _map(s['last']);

    Widget scoreCol(int v, String label) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$v', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -0.6, color: ink, height: 1.1)),
            Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: _mut(context))),
          ],
        );

    final children = <Widget>[
      Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            scoreCol(_intAt(score, you), 'Bồ'),
            const SizedBox(width: 28),
            Text(':', style: TextStyle(fontSize: 20, color: _mut(context))),
            const SizedBox(width: 28),
            scoreCol(_intAt(score, 1 - you), _peerCap),
          ],
        ),
      ),
      _Banner(
        text: chosen ? 'Chờ $_peer ra tay…' : 'Ván ${_int(s['round'], 1)}: ra cái gì nè?',
        mine: !chosen,
      ),
      Row(
        children: [
          for (var i = 0; i < _rps.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: _ChoiceTile(
                selected: myChoice == _rps[i].key,
                dimmed: chosen && myChoice != _rps[i].key,
                onTap: chosen ? null : () => client.move({'choice': _rps[i].key}),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_rps[i].emoji, style: const TextStyle(fontSize: 34)),
                    const SizedBox(height: 4),
                    Text(_rps[i].name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  ],
                ),
                padding: const EdgeInsets.only(top: 18, bottom: 12),
              ),
            ),
          ],
        ],
      ),
    ];
    if (!chosen && peerChose) {
      children.add(_Hint('$_peerCap chọn rồi đó', padding: const EdgeInsets.only(top: 12)));
    }
    if (last != null) {
      final ch = last['choices'];
      final w = _int(last['winner']);
      children.add(_Reveal(children: [
        Text('Ván trước', style: TextStyle(color: _mut(context))),
        const SizedBox(height: 2),
        Text.rich(TextSpan(children: [
          TextSpan(text: 'Bồ ${_rpsEmoji(_strAt(ch, you))} · $_peerCap ${_rpsEmoji(_strAt(ch, 1 - you))} · '),
          TextSpan(
            text: w == 2 ? 'Hoà' : (w == you ? 'Bồ thắng' : 'Bồ thua'),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ])),
      ]));
    }
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }
}

/// Soft tile used for RPS choices; inverted when selected.
class _ChoiceTile extends StatelessWidget {
  final bool selected;
  final bool dimmed;
  final VoidCallback? onTap;
  final Widget child;
  final EdgeInsets padding;
  const _ChoiceTile({
    required this.selected,
    required this.dimmed,
    required this.onTap,
    required this.child,
    required this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final ink = _ink(context);
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: dimmed ? 0.45 : 1,
      child: Material(
        color: selected ? ink : _soft(context),
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: padding,
            child: DefaultTextStyle.merge(
              style: TextStyle(color: selected ? _bg(context) : ink),
              child: Center(child: child),
            ),
          ),
        ),
      ),
    );
  }
}

// ---- Would you rather ------------------------------------------------------

class _WouldRather extends StatelessWidget {
  final AloClient client;
  final Map<String, dynamic> s;
  const _WouldRather({required this.client, required this.s});

  @override
  Widget build(BuildContext context) {
    final you = _int(s['you'], 0);
    final q = _map(s['q']);
    final myChoice = _str(s['myChoice']);
    final chosen = myChoice.isNotEmpty;
    final peerChose = s['peerChose'] == true;
    final last = s['last'] == null ? null : _map(s['last']);

    Widget option(String key) => _WyrOption(
          text: _str(q[key]),
          selected: myChoice == key,
          dimmed: chosen && myChoice != key,
          onTap: chosen ? null : () => client.move({'choice': key}),
        );

    final children = <Widget>[
      _Banner(text: 'Câu ${_int(s['num'], 1)} · hợp nhau ${_int(s['same'], 0)} câu', mine: false),
      option('a'),
      const _Hint('hay là', padding: EdgeInsets.symmetric(vertical: 8)),
      option('b'),
      _Hint(
        chosen
            ? 'Chờ $_peer chọn…'
            : peerChose
                ? '$_peerCap chọn rồi, tới bồ'
                : 'Chọn xong mới thấy của nhau',
        padding: const EdgeInsets.only(top: 12),
      ),
    ];
    if (last != null) {
      final lq = _map(last['q']);
      final ch = last['choices'];
      final mine = _strAt(ch, you);
      final theirs = _strAt(ch, 1 - you);
      String pick(String k) => _str(k == 'a' ? lq['a'] : lq['b']);
      final mut = TextStyle(color: _mut(context));
      children.add(_Reveal(children: [
        Text(
          _strAt(ch, 0) == _strAt(ch, 1) ? 'Hợp nhau ghê 💞' : 'Khác nhau rồi',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text('Bồ: ${pick(mine)}', style: mut),
        const SizedBox(height: 2),
        Text('$_peerCap: ${pick(theirs)}', style: mut),
      ]));
    }
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }
}

/// Hai thật một xạo: write 3 lines (mark the lie), then guess the other's lie.
class _HaiThat extends StatefulWidget {
  final AloClient client;
  final Map<String, dynamic> s;
  const _HaiThat({required this.client, required this.s});

  @override
  State<_HaiThat> createState() => _HaiThatState();
}

class _HaiThatState extends State<_HaiThat> {
  final _ctl = List.generate(3, (_) => TextEditingController());
  int _lie = -1;

  static const _examples = ['Ví dụ: Mình từng ăn 5 tô phở một bữa', 'Ví dụ: Mình biết chơi guitar', 'Ví dụ: Mình sợ con thằn lằn'];

  @override
  void didUpdateWidget(_HaiThat old) {
    super.didUpdateWidget(old);
    if (old.s['mine'] != null && widget.s['mine'] == null) {
      // A new round ("Phục thù"): start from blank lines.
      for (final c in _ctl) {
        c.clear();
      }
      _lie = -1;
    }
  }

  @override
  void dispose() {
    for (final c in _ctl) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _mine(BuildContext context) {
    final s = widget.s;
    final mine = _list(s['mine']);
    final myLie = _int(s['myLie']);
    final peerGuess = s.containsKey('peerGuess') ? _int(s['peerGuess']) : -1;
    return _Reveal(children: [
      Text('Của bồ:', style: TextStyle(color: _mut(context))),
      for (var i = 0; i < mine.length; i++)
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text.rich(TextSpan(children: [
            TextSpan(text: '${i == myLie ? '🤥' : '✅'} ${_str(mine[i])}'),
            if (peerGuess == i) TextSpan(text: ' · $_peer chọn câu này', style: TextStyle(color: _mut(context), fontSize: 13)),
          ])),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final client = widget.client;
    final phase = _str(s['phase']);
    final status = gameStatus('ttl', s);

    if (phase == 'write' && s['mine'] == null) {
      final ready = _ctl.every((c) => c.text.trim().isNotEmpty) && _lie >= 0;
      final red = Tokens.of(context).danger;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Banner(text: status, mine: true),
          for (var i = 0; i < 3; i++)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _lie == i ? red : _line(context)),
              ),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: _ctl[i],
                    maxLength: 120,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(fontSize: 16),
                    decoration: InputDecoration(
                      hintText: _examples[i],
                      border: InputBorder.none,
                      counterText: '',
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Material(
                  color: _lie == i ? red : _soft(context),
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => setState(() => _lie = i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      child: Text(_lie == i ? 'Câu xạo' : 'Xạo?',
                          style: TextStyle(fontSize: 13, color: _lie == i ? Colors.white : _mut(context))),
                    ),
                  ),
                ),
              ]),
            ),
          _Hint(_lie < 0 ? 'Bấm "Xạo?" ở câu bồ bịa' : '$_peerCap sẽ đoán câu nào xạo'),
          Center(
            child: FilledButton(
              onPressed: ready ? () => client.move({'say': _ctl.map((c) => c.text.trim()).toList(), 'lie': _lie}) : null,
              child: const Text('Xong'),
            ),
          ),
        ],
      );
    }

    if (phase == 'write') {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [_Banner(text: status, mine: false), _mine(context)],
      );
    }

    final done = phase == 'done';
    final theirs = _list(s['theirs']);
    final myGuess = _int(s['myGuess']);
    final theirLie = done ? _int(s['theirLie']) : -1;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Banner(text: status, mine: !done && myGuess < 0),
        _Hint('Của $_peer:', padding: const EdgeInsets.only(bottom: 6)),
        for (var i = 0; i < theirs.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _WyrOption(
              text: _str(theirs[i]) +
                  (done && i == theirLie ? ' · câu xạo${myGuess == i ? ', bồ đoán trúng' : ''}' : '') +
                  (done && i != theirLie && myGuess == i ? ' · bồ đoán câu này' : ''),
              selected: done ? i == theirLie : myGuess == i,
              dimmed: !done && myGuess >= 0 && myGuess != i,
              onTap: done || myGuess >= 0 ? null : () => client.move({'guess': i}),
            ),
          ),
        if (done) _mine(context),
        _Rematch(client: client, kind: 'ttl', s: s),
      ],
    );
  }
}

class _WyrOption extends StatelessWidget {
  final String text;
  final bool selected;
  final bool dimmed;
  final VoidCallback? onTap;
  const _WyrOption({required this.text, required this.selected, required this.dimmed, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final ink = _ink(context);
    final radius = BorderRadius.circular(14);
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: dimmed ? 0.5 : 1,
      child: Material(
        color: selected ? ink : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: selected ? ink : _line(context)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              text,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 15,
                height: 1.3,
                color: selected ? _bg(context) : ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---- shared bits for the newer games -----------------------------------------

class _Score extends StatelessWidget {
  final Map<String, dynamic> s;
  const _Score({required this.s});

  @override
  Widget build(BuildContext context) {
    final ink = _ink(context);
    final you = _int(s['you'], 0);
    Widget col(int v, String label) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$v', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -0.6, color: ink, height: 1.1)),
            Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: _mut(context))),
          ],
        );
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          col(_intAt(s['score'], you), 'Bồ'),
          const SizedBox(width: 28),
          Text(':', style: TextStyle(fontSize: 20, color: _mut(context))),
          const SizedBox(width: 28),
          col(_intAt(s['score'], 1 - you), _peerCap),
        ],
      ),
    );
  }
}

class _SolidButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  const _SolidButton(this.label, this.onPressed);

  @override
  Widget build(BuildContext context) => FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: _ink(context),
          foregroundColor: _bg(context),
          disabledBackgroundColor: _soft(context),
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
        onPressed: onPressed,
        child: Text(label),
      );
}

class _NextRound extends StatelessWidget {
  final AloClient client;
  final Map<String, dynamic> s;
  const _NextRound({required this.client, required this.s});

  @override
  Widget build(BuildContext context) {
    if (_int(s['winner']) < 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Center(child: _SolidButton('Ván mới', () => client.move({'next': true}))),
    );
  }
}

InputDecoration _inputDeco(BuildContext context, String hint) => InputDecoration(
      hintText: hint,
      isDense: true,
      filled: true,
      fillColor: _soft(context),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: _line(context))),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: _line(context))),
    );

// ---- Nối từ ------------------------------------------------------------------

class _NoiTu extends StatefulWidget {
  final AloClient client;
  final Map<String, dynamic> s;
  const _NoiTu({required this.client, required this.s});

  @override
  State<_NoiTu> createState() => _NoiTuState();
}

class _NoiTuState extends State<_NoiTu> {
  final _ctrl = TextEditingController();
  String _seed = '';

  bool get _myTurn => _int(widget.s['winner']) == -1 && _int(widget.s['turn']) == _int(widget.s['you'], 0);

  void _syncField() {
    final seed = _myTurn ? '${_str(widget.s['need'])} ' : '';
    final key = '$seed|${_list(widget.s['words']).length}|${_int(widget.s['round'])}';
    if (key != _seed) {
      _seed = key;
      _ctrl.text = seed;
      _ctrl.selection = TextSelection.collapsed(offset: seed.length);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _send() {
    if (_ctrl.text.trim().split(RegExp(r'\s+')).length == 2) widget.client.move({'word': _ctrl.text});
  }

  @override
  Widget build(BuildContext context) {
    _syncField();
    final s = widget.s;
    final you = _int(s['you'], 0);
    final words = _list(s['words']);
    final by = _list(s['by']);
    final winner = _int(s['winner']);
    final ink = _ink(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Score(s: s),
        _Banner(text: gameStatus('noitu', s), mine: _myTurn),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 220),
          child: ListView.separated(
            shrinkWrap: true,
            reverse: true,
            itemCount: words.length,
            separatorBuilder: (_, __) => const SizedBox(height: 6),
            itemBuilder: (context, j) {
              final i = words.length - 1 - j;
              final who = i < by.length ? _int(by[i]) : -1;
              final mine = who == you;
              return Align(
                alignment: who == -1 ? Alignment.center : (mine ? Alignment.centerRight : Alignment.centerLeft),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: who == -1 ? Colors.transparent : (mine ? ink : _soft(context)),
                    border: who == -1 ? Border.all(color: _line(context)) : null,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    _str(words[i]),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: who == -1 ? _mut(context) : (mine ? _bg(context) : ink),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        _Hint(
          winner >= 0 ? 'Nối được ${_int(s['count'], 0)} từ' : 'Từ tiếp theo bắt đầu bằng “${_str(s['need'])}”',
          padding: const EdgeInsets.only(top: 8, bottom: 10),
        ),
        if (winner == -1)
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  enabled: _myTurn,
                  maxLength: 20,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: _inputDeco(context, _myTurn ? '' : 'Chờ $_peer…').copyWith(counterText: ''),
                ),
              ),
              const SizedBox(width: 8),
              _SolidButton('Nối', _myTurn ? _send : null),
              const SizedBox(width: 6),
              OutlinedButton(
                onPressed: _myTurn ? () => widget.client.move({'giveup': true}) : null,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  foregroundColor: ink,
                  side: BorderSide(color: _line(context)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Chịu'),
              ),
            ],
          ),
        _NextRound(client: widget.client, s: s),
      ],
    );
  }
}

// ---- Đoán số -----------------------------------------------------------------

class _DoanSo extends StatefulWidget {
  final AloClient client;
  final Map<String, dynamic> s;
  const _DoanSo({required this.client, required this.s});

  @override
  State<_DoanSo> createState() => _DoanSoState();
}

class _DoanSoState extends State<_DoanSo> {
  final _ctrl = TextEditingController();
  String _key = '';

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final you = _int(s['you'], 0);
    final lo = _int(s['lo'], 1);
    final hi = _int(s['hi'], 100);
    final winner = _int(s['winner']);
    final guesses = _list(s['guesses']);
    final myTurn = winner == -1 && _int(s['turn']) == you;
    final key = '${guesses.length}|${_int(s['round'])}';
    if (key != _key) {
      _key = key;
      _ctrl.clear();
    }
    final ink = _ink(context);
    final n = int.tryParse(_ctrl.text);
    final ok = n != null && n >= lo && n <= hi;
    String hint(String h) => h == 'up' ? 'lớn hơn ▲' : (h == 'down' ? 'nhỏ hơn ▼' : 'trúng 🎯');
    final big = TextStyle(fontSize: 40, fontWeight: FontWeight.w800, letterSpacing: -0.8, color: ink);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Score(s: s),
        _Banner(text: gameStatus('doanso', s), mine: myTurn),
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: winner >= 0
                ? [Text('${_int(s['secret'], 0)}', style: big)]
                : [
                    Text('$lo', style: big),
                    const SizedBox(width: 12),
                    Text('tới', style: TextStyle(color: _mut(context))),
                    const SizedBox(width: 12),
                    Text('$hi', style: big),
                  ],
          ),
        ),
        if (winner == -1)
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  enabled: myTurn,
                  keyboardType: TextInputType.number,
                  maxLength: 3,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) {
                    if (ok) widget.client.move({'n': n});
                  },
                  decoration: _inputDeco(context, myTurn ? '$lo – $hi' : 'Chờ $_peer…').copyWith(counterText: ''),
                ),
              ),
              const SizedBox(width: 8),
              _SolidButton('Đoán', myTurn && ok ? () => widget.client.move({'n': n}) : null),
            ],
          ),
        const SizedBox(height: 12),
        for (final g in guesses.reversed.take(8))
          Builder(builder: (context) {
            final m = _map(g);
            final mine = _int(m['by']) == you;
            return Container(
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: mine ? _soft(context) : null, borderRadius: BorderRadius.circular(10)),
              child: Row(
                children: [
                  SizedBox(width: 80, child: Text(mine ? 'Bồ' : _peerCap, style: const TextStyle(fontSize: 14))),
                  SizedBox(width: 48, child: Text('${_int(m['n'], 0)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700))),
                  Text(hint(_str(m['hint'])), style: TextStyle(fontSize: 14, color: _mut(context))),
                ],
              ),
            );
          }),
        _NextRound(client: widget.client, s: s),
      ],
    );
  }
}

// ---- Ai nhanh hơn --------------------------------------------------------------

class _Nhanh extends StatefulWidget {
  final AloClient client;
  final Map<String, dynamic> s;
  const _Nhanh({required this.client, required this.s});

  @override
  State<_Nhanh> createState() => _NhanhState();
}

class _NhanhState extends State<_Nhanh> {
  String _phase = 'wait'; // wait | go | sent
  int _round = -1;
  Timer? _timer;
  final _watch = Stopwatch();

  void _arm() {
    final s = widget.s;
    final round = _int(s['round'], 0);
    if (round == _round) return;
    _round = round;
    _timer?.cancel();
    if (_int(s['winner']) >= 0) return;
    if (s['tapped'] == true) {
      _phase = 'sent';
      return;
    }
    _phase = 'wait';
    _timer = Timer(Duration(milliseconds: _int(s['delay'], 2500)), () {
      if (!mounted) return;
      _watch
        ..reset()
        ..start();
      setState(() => _phase = 'go');
      if (widget.client.sound) unawaited(Sounds.play('go'));
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _tap() {
    if (_phase == 'sent' || _int(widget.s['winner']) >= 0) return;
    final round = _int(widget.s['round'], 0);
    if (_phase == 'wait') {
      _timer?.cancel();
      widget.client.move({'round': round, 'early': true});
    } else {
      widget.client.move({'round': round, 'ms': _watch.elapsedMilliseconds});
    }
    setState(() => _phase = 'sent');
  }

  @override
  Widget build(BuildContext context) {
    _arm();
    final s = widget.s;
    final you = _int(s['you'], 0);
    final winner = _int(s['winner']);
    final last = s['last'] == null ? null : _map(s['last']);
    final ink = _ink(context);
    String ms(int x) => x < 0 ? 'bấm sớm' : '$x ms';
    final go = _phase == 'go';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Score(s: s),
        if (winner >= 0)
          _Banner(text: gameStatus('nhanh', s), mine: true)
        else
          Listener(
            onPointerDown: (_) => _tap(),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 80),
              height: 180,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: go ? const Color(0xFF1FB954) : (_phase == 'sent' ? _soft(context) : _line(context)),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                go ? 'BẤM!' : (_phase == 'wait' ? 'Chờ màu xanh…' : (s['peerTapped'] == true ? '…' : 'Chờ người lạ…')),
                style: TextStyle(
                  fontSize: _phase == 'sent' ? 16 : 22,
                  fontWeight: _phase == 'sent' ? FontWeight.w600 : FontWeight.w800,
                  color: go ? Colors.white : (_phase == 'sent' ? _mut(context) : ink),
                ),
              ),
            ),
          ),
        if (last != null)
          _Reveal(children: [
            Text('Ván trước', style: TextStyle(color: _mut(context))),
            const SizedBox(height: 2),
            Text.rich(TextSpan(children: [
              TextSpan(text: 'Bồ ${ms(_intAt(last['ms'], you))} · Người lạ ${ms(_intAt(last['ms'], 1 - you))} · '),
              TextSpan(
                text: _int(last['winner']) == 2 ? 'Hoà' : (_int(last['winner']) == you ? 'Bồ thắng' : 'Bồ thua'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ])),
          ]),
        _Rematch(client: widget.client, kind: 'nhanh', s: s),
      ],
    );
  }
}

// ---- Bắn tàu -------------------------------------------------------------------

class _Sea extends StatelessWidget {
  final List<dynamic> cells; // '' water, s ship, x hit, o miss, k sunk
  final int size;
  final double maxWidth;
  final int last;
  final ValueChanged<int>? onFire;
  const _Sea({required this.cells, required this.size, required this.maxWidth, this.last = -1, this.onFire});

  @override
  Widget build(BuildContext context) {
    final ink = _ink(context);
    final small = maxWidth < 260;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Container(
          padding: EdgeInsets.all(small ? 4 : 6),
          decoration: BoxDecoration(color: _soft(context), borderRadius: BorderRadius.circular(14)),
          child: GridView.count(
            crossAxisCount: size,
            mainAxisSpacing: small ? 2 : 3,
            crossAxisSpacing: small ? 2 : 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (var i = 0; i < cells.length; i++)
                Builder(builder: (context) {
                  final c = _str(cells[i]);
                  final shot = c == 'x' || c == 'o' || c == 'k';
                  final fill = switch (c) {
                    's' => _mut(context),
                    'x' => ink,
                    'k' => const Color(0xFFE0245E),
                    _ => _bg(context),
                  };
                  final mark = c == 'o' ? '•' : (c == 'x' || c == 'k' ? '✕' : '');
                  return GestureDetector(
                    onTap: onFire != null && !shot ? () => onFire!(i) : null,
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: fill,
                        borderRadius: BorderRadius.circular(small ? 3 : 5),
                        border: i == last ? Border.all(color: ink, width: 2) : null,
                      ),
                      child: Text(
                        mark,
                        style: TextStyle(
                          fontSize: small ? 9 : 14,
                          fontWeight: FontWeight.w800,
                          color: c == 'o' ? _mut(context) : (c == 'x' ? _bg(context) : Colors.white),
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}

class _BanTau extends StatelessWidget {
  final AloClient client;
  final Map<String, dynamic> s;
  const _BanTau({required this.client, required this.s});

  @override
  Widget build(BuildContext context) {
    final you = _int(s['you'], 0);
    final size = _int(s['size'], 8);
    final winner = _int(s['winner']);
    final playing = s['playing'] == true;
    final myTurn = playing && winner == -1 && _int(s['turn']) == you;
    final last = s['last'] == null ? null : _map(s['last']);
    final lastBy = last == null ? -1 : _int(last['by']);
    final lastCell = last == null ? -1 : _int(last['cell']);
    final result = last == null ? '' : _str(last['result']);
    Widget label(String t) => Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 6),
          child: Text(t, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _mut(context))),
        );

    if (!playing) {
      final ready = s['ready'] == true;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Banner(text: gameStatus('tau', s), mine: !ready),
          _Sea(cells: _list(s['mine']), size: size, maxWidth: 360),
          _Hint(
            '4 tàu: dài 4, 3, 2, 2 ô. ${s['peerReady'] == true ? '$_peerCap sẵn sàng rồi.' : '$_peerCap đang xếp tàu.'}',
            padding: const EdgeInsets.only(top: 10, bottom: 10),
          ),
          if (!ready)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton(
                  onPressed: () => client.move({'shuffle': true}),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    foregroundColor: _ink(context),
                    side: BorderSide(color: _line(context)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Xếp lại'),
                ),
                const SizedBox(width: 8),
                _SolidButton('Sẵn sàng', () => client.move({'ready': true})),
              ],
            ),
        ],
      );
    }

    String? msg;
    if (last != null && winner == -1) {
      if (lastBy == you) {
        msg = result == 'miss' ? 'Bồ bắn trượt' : (result == 'sunk' ? 'Bồ bắn chìm một tàu 💥' : 'Trúng rồi, bắn tiếp đi');
      } else {
        msg = result == 'miss' ? '$_peerCap bắn trượt' : (result == 'sunk' ? '$_peerCap bắn chìm tàu của bồ' : '$_peerCap bắn trúng tàu bồ');
      }
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Banner(text: gameStatus('tau', s), mine: myTurn || winner == you),
        if (msg != null) _Hint(msg, padding: const EdgeInsets.only(bottom: 6)),
        label('Biển $_peer · còn ${_int(s['left'], 0)}/${_int(s['ships'], 4)} tàu'),
        _Sea(
          cells: _list(s['theirs']),
          size: size,
          maxWidth: 360,
          last: lastBy == you ? lastCell : -1,
          onFire: myTurn ? (i) => client.move({'cell': i}) : null,
        ),
        label('Biển của bồ'),
        _Sea(cells: _list(s['mine']), size: size, maxWidth: 200, last: lastBy != you ? lastCell : -1),
        _Rematch(client: client, kind: 'tau', s: s),
      ],
    );
  }
}

// ---- win / lose muffin ---------------------------------------------------------

/// The muffin cheering or sulking for a few seconds when a game or round is won or lost.
class _ResultOverlay extends StatefulWidget {
  final Map<String, dynamic> state;
  const _ResultOverlay({required this.state});

  @override
  State<_ResultOverlay> createState() => _ResultOverlayState();
}

class _ResultOverlayState extends State<_ResultOverlay> {
  String? _show; // 'win' | 'lose'
  Timer? _timer;
  late int _prev = _int(widget.state['winner']);

  @override
  void didUpdateWidget(_ResultOverlay old) {
    super.didUpdateWidget(old);
    final w = _int(widget.state['winner']);
    if (w >= 0 && w != 2 && w != _prev) {
      _show = w == _int(widget.state['you'], 0) ? 'win' : 'lose';
      _timer?.cancel();
      _timer = Timer(const Duration(milliseconds: 3200), () {
        if (mounted) setState(() => _show = null);
      });
    }
    _prev = w;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final show = _show;
    if (show == null) return const SizedBox.shrink();
    final win = show == 'win';
    return GestureDetector(
      onTap: () => setState(() => _show = null),
      child: Container(
        decoration: BoxDecoration(color: _bg(context).withOpacity(0.94), borderRadius: BorderRadius.circular(16)),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(child: Lottie.asset('assets/lottie/$show.json', width: 190, height: 190)),
            Text(
              win ? 'Bồ thắng rồi!' : 'Thua mất tiêu…',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5, color: _ink(context)),
            ),
            const SizedBox(height: 2),
            Text(win ? 'đỉnh của chóp 🏆' : 'ván sau gỡ lại nha', style: TextStyle(fontSize: 15, color: _mut(context))),
          ],
        ),
      ),
    );
  }
}
