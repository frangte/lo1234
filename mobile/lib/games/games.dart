// CONTRACT for game widgets. Agent "games" implements; agent "ui" only uses these names.
// Port 1:1 of web/src/components/games/Games.tsx.
import 'package:flutter/material.dart';
import '../core/alo_client.dart';
import '../core/models.dart';

// ---------------------------------------------------------------------------
// Game catalogue
// ---------------------------------------------------------------------------

class _GameInfo {
  final String kind;
  final String name;
  final String desc;
  final IconData icon;
  const _GameInfo(this.kind, this.name, this.desc, this.icon);
}

const List<_GameInfo> _games = [
  _GameInfo('ttt', 'Cờ ca-rô', 'Ba ô thẳng hàng là thắng', Icons.grid_3x3),
  _GameInfo('c4', 'Thả 4', 'Thả quân, nối 4 viên', Icons.circle_outlined),
  _GameInfo('rps', 'Oẳn tù tì', 'Búa, bao, kéo. Ra cùng lúc', Icons.back_hand_outlined),
  _GameInfo('wyr', 'Bạn chọn cái nào?', 'Xem hai bồ hợp nhau cỡ nào', Icons.balance),
];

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
  if (kind == 'ttt' || kind == 'c4') {
    final winner = _int(s['winner']);
    if (winner == 2) return 'Hoà rồi';
    if (winner == you) return 'Bồ thắng rồi 🏆';
    if (winner >= 0) return 'Bồ thua mất tiêu';
    return _int(s['turn']) == you ? 'Tới lượt bồ' : 'Người lạ đang nghĩ…';
  }
  final myChoice = _str(s['myChoice']);
  if (kind == 'rps') {
    final score = s['score'];
    return '${_intAt(score, you)} : ${_intAt(score, 1 - you)} · '
        '${myChoice.isNotEmpty ? 'chờ người lạ' : 'tới bồ ra tay'}';
  }
  return myChoice.isNotEmpty ? 'Chờ người lạ chọn…' : 'Câu ${_int(s['num'], 1)} · tới bồ chọn';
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
  const GamePicker({super.key, required this.client, required this.disabled, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < _games.length; i++) {
      final g = _games[i];
      rows.add(_PickerRow(
        info: g,
        last: i == _games.length - 1,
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
    final s = game.state;
    switch (game.kind) {
      case 'ttt':
        return _TicTacToe(client: client, s: s);
      case 'c4':
        return _ConnectFour(client: client, s: s);
      case 'rps':
        return _RockPaper(client: client, s: s);
      case 'wyr':
        return _WouldRather(client: client, s: s);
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
            scoreCol(_intAt(score, 1 - you), 'Người lạ'),
          ],
        ),
      ),
      _Banner(
        text: chosen ? 'Chờ người lạ ra tay…' : 'Ván ${_int(s['round'], 1)}: ra cái gì nè?',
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
      children.add(const _Hint('Người lạ chọn rồi đó', padding: EdgeInsets.only(top: 12)));
    }
    if (last != null) {
      final ch = last['choices'];
      final w = _int(last['winner']);
      children.add(_Reveal(children: [
        Text('Ván trước', style: TextStyle(color: _mut(context))),
        const SizedBox(height: 2),
        Text.rich(TextSpan(children: [
          TextSpan(text: 'Bồ ${_rpsEmoji(_strAt(ch, you))} · Người lạ ${_rpsEmoji(_strAt(ch, 1 - you))} · '),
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
            ? 'Chờ người lạ chọn…'
            : peerChose
                ? 'Người lạ chọn rồi, tới bồ'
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
        Text('Người lạ: ${pick(theirs)}', style: mut),
      ]));
    }
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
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
