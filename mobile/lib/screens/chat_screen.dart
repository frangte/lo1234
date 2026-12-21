import 'dart:async';

import 'package:flutter/material.dart';
import '../core/alo_client.dart';
import '../core/models.dart';
import '../core/regions.dart';
import '../games/games.dart';
import '../widgets/again.dart';
import '../widgets/buttons.dart';
import '../widgets/dialogs.dart';
import '../widgets/mascot.dart';
import '../core/names.dart';
import '../widgets/profile.dart';
import '../widgets/wait_walk.dart';
import '../widgets/sheet.dart';
import '../widgets/theme_button.dart';
import '../widgets/thread.dart';
import '../widgets/tokens.dart';
import 'start.dart';

const _searchLines = [
  'Đang tìm người lạ cho bồ…',
  'Đợi xíu, sắp có người rồi…',
  'Đang lùng khắp nơi…',
  'Kiên nhẫn chút xíu nha…',
];

const _reasons = [
  'Spam, quảng cáo',
  'Nói tục, xúc phạm',
  'Nội dung 18+ không mong muốn',
  'Có vẻ dưới 18 tuổi',
  'Lừa đảo',
  'Lý do khác',
];

String endText(EndInfo? e) {
  if (e == null) return '';
  if (e.by == 'you') {
    if (e.reason == 'report') return 'Đã báo cáo. Bồ sẽ không gặp lại người này nữa.';
    if (e.reason == 'block') return 'Đã chặn. Bồ sẽ không gặp lại người này nữa.';
    if (e.reason == 'disconnect') return 'Mất kết nối rồi.';
    return 'Bồ đã rời cuộc tám.';
  }
  if (e.reason == 'disconnect') return 'Người lạ rớt mạng mất tiêu.';
  return 'Người lạ đã té 🏃';
}

/// Country code → flag emoji (🌏 when unknown).
String flagEmoji(String cc) {
  if (!RegExp(r'^[A-Z]{2}$').hasMatch(cc)) return '🌏';
  return String.fromCharCodes(cc.codeUnits.map((c) => 0x1F1E6 + c - 65));
}

class ChatScreen extends StatefulWidget {
  final AloClient client;
  const ChatScreen({super.key, required this.client});

  /// How many chat screens are open (the call banner opens one when there's none).
  static int openCount = 0;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  AloClient get c => widget.client;

  bool _confirmNext = false;
  Timer? _nextTimer;

  bool _gameOpen = false;
  Route<dynamic>? _gameRoute;
  bool _reportOpen = false;
  Route<dynamic>? _reportRoute;

  bool _hadGame = false;
  String? _gameKind;

  @override
  void initState() {
    super.initState();
    _hadGame = c.game != null;
    _gameKind = c.game?.kind;
    ChatScreen.openCount++;
    c.addListener(_onClient);
  }

  @override
  void dispose() {
    ChatScreen.openCount--;
    c.removeListener(_onClient);
    _nextTimer?.cancel();
    super.dispose();
  }

  /// Side effects of state changes: open the game sheet when a game starts, close sheets when the chat ends.
  void _onClient() {
    if (!mounted) return;
    final inChat = c.status == Status.chatting;
    final g = c.game;
    final solo = c.status == Status.searching && g != null && g.solo;
    if (!inChat && !solo) {
      if (_confirmNext) {
        _nextTimer?.cancel();
        setState(() => _confirmNext = false);
      }
      _closeRoute(_gameRoute);
      _closeRoute(_reportRoute);
    } else if (g != null && (!_hadGame || g.kind != _gameKind)) {
      if (!_gameOpen) WidgetsBinding.instance.addPostFrameCallback((_) => _openGames());
    } else if (g == null && _hadGame) {
      _closeRoute(_gameRoute); // game quit: close the board
    }
    _hadGame = g != null;
    _gameKind = g?.kind;
  }

  void _closeRoute(Route<dynamic>? r) {
    if (r == null || !r.isActive) return;
    final nav = r.navigator;
    if (nav == null) return;
    if (r.isCurrent) {
      nav.pop();
    } else {
      nav.removeRoute(r);
    }
  }

  void _openGames() {
    final solo = c.status == Status.searching && c.game?.solo == true;
    if (!mounted || _gameOpen || (c.status != Status.chatting && !solo)) return;
    _gameOpen = true;
    showAloSheet<void>(
      context: context,
      builder: (ctx) {
        _gameRoute = ModalRoute.of(ctx);
        return _GameSheet(client: c, onClose: () => Navigator.of(ctx).pop());
      },
    ).whenComplete(() {
      _gameOpen = false;
      _gameRoute = null;
      // Closing the muffin's board while still waiting means "thôi chơi".
      if (c.status == Status.searching && c.game?.solo == true) c.quitGame();
    });
  }

  void _openReport() {
    if (_reportOpen) return;
    _reportOpen = true;
    showDialog<void>(
      context: context,
      builder: (ctx) {
        _reportRoute = ModalRoute.of(ctx);
        return _ReportDialog(client: c);
      },
    ).whenComplete(() {
      _reportOpen = false;
      _reportRoute = null;
    });
  }

  void _tapNext() {
    _nextTimer?.cancel();
    if (_confirmNext) {
      setState(() => _confirmNext = false);
      c.find();
    } else {
      setState(() => _confirmNext = true);
      _nextTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => _confirmNext = false);
      });
    }
  }

  void _onPop(bool didPop) {
    if (!didPop) return;
    if (c.status == Status.chatting) {
      c.leave();
    } else if (c.status == Status.searching) {
      c.cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      // ignore: deprecated_member_use
      onPopInvoked: _onPop,
      child: ListenableBuilder(
        listenable: c,
        builder: (context, _) => _build(context),
      ),
    );
  }

  Widget _build(BuildContext context) {
    final t = Tokens.of(context);
    final status = c.status;
    final inChat = status == Status.chatting;
    final showThread = inChat || status == Status.ended;

    final Widget title;
    if (showThread) {
      title = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              c.peerName.isNotEmpty ? c.peerName : (c.peerPair.isNotEmpty ? c.friendName(c.peerPair) : 'Người lạ'),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
          if (c.peerPair.isNotEmpty) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(color: t.soft, borderRadius: BorderRadius.circular(8)),
              child: Text('bồ quen', style: TextStyle(color: t.mut, fontSize: 11, fontWeight: FontWeight.w700)),
            ),
          ],
          if (c.peerRegion.isEmpty && c.peerCountry.isNotEmpty) Text(' ${flagEmoji(c.peerCountry)}'),
          if (inChat) ...[
            const SizedBox(width: 6),
            Semantics(
              label: 'đang on',
              child: Container(width: 8, height: 8, decoration: BoxDecoration(color: t.online, shape: BoxShape.circle)),
            ),
          ],
        ],
      );
    } else {
      title = const Text('Tám');
    }

    final List<Widget> actions = inChat
        ? [
            if (c.peerPair.isEmpty)
              AloIconButton(
                icon: c.keep == Keep.done || c.keep == Keep.sent ? Icons.handshake : Icons.handshake_outlined,
                tooltip: c.keep == Keep.done ? 'Đã là bồ quen' : (c.keep == Keep.sent ? 'Đã rủ tám tiếp' : 'Muốn tám tiếp'),
                onPressed: c.keep == Keep.none || c.keep == Keep.asked ? c.sendKeep : null,
              ),
            AloIconButton(icon: Icons.sports_esports_outlined, tooltip: 'Chơi game', onPressed: _openGames),
            AloIconButton(icon: Icons.outlined_flag, size: 21, tooltip: 'Báo cáo', onPressed: _openReport),
            const SizedBox(width: 4),
            AloButton(label: _confirmNext ? 'Chắc chưa?' : 'Next', solid: _confirmNext, onPressed: _tapNext),
            const SizedBox(width: 12),
          ]
        : [_OnlineCount(client: c), SettingsButton(client: c), const SizedBox(width: 8)];

    final Widget content;
    switch (status) {
      case Status.connecting:
        content = const _CenterBox(children: [
          Mascot(mood: Mood.ngu, size: 104, bob: true),
          _P('Đang kết nối…'),
        ]);
      case Status.idle when c.room != null:
        content = _CenterBox(children: [
          const Mascot(mood: Mood.nhay, size: 96, bob: true),
          RoomPanel(client: c),
        ]);
      case Status.idle:
        content = _CenterBox(children: [
          const Mascot(mood: Mood.vui, size: 112, bob: true),
          const _H2('Sẵn sàng tám chưa bồ?'),
          const _P('Bấm cái là ghép với một người lạ đang online.'),
          ProfileCard(client: c),
          const SizedBox(height: 4),
          AloButton(
            label: 'Bắt đầu',
            solid: true,
            large: true,
            onPressed: () async {
              if (await ensureAge(context, c)) c.find();
            },
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              AloButton(
                label: 'Tạo phòng riêng rủ bạn',
                onPressed: () async {
                  if (await ensureAge(context, c)) c.createRoom();
                },
              ),
              AloButton(
                label: 'Nhập mã phòng',
                onPressed: () async {
                  if (await ensureAge(context, c) && context.mounted) await askRoomCode(context, c);
                },
              ),
            ],
          ),
          FriendList(client: c),
        ]);
      case Status.searching:
        content = _Searching(client: c);
      case Status.banned:
        content = _CenterBox(children: [
          const Mascot(mood: Mood.gian, size: 112),
          const _H2('Bồ đang bị tạm khoá'),
          const _P('Bồ bị báo cáo vì làm phiền người khác. Hết hạn khoá thì quay lại tám tử tế nha.'),
          AloButton(label: 'Về trang chủ', onPressed: () => Navigator.of(context).maybePop()),
        ]);
      case Status.chatting:
      case Status.ended:
        final end = c.end;
        content = Thread(
          lines: c.lines,
          onReact: inChat ? c.react : null,
          avatar: c.peerAvatar,
          typing: c.peerTyping && inChat,
          top: SysLine(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: c.peerPair.isNotEmpty ? 'Tám lại với bồ quen ' : (c.privateChat ? 'Phòng riêng · đang tám với ' : 'Đã ghép với ')),
                TextSpan(
                  text: c.peerPair.isNotEmpty
                      ? c.friendName(c.peerPair)
                      : (c.peerName.isNotEmpty ? c.peerName : (c.privateChat ? 'bạn của bồ' : 'một người lạ')),
                  style: TextStyle(color: t.fg, fontWeight: FontWeight.w600),
                ),
                if (c.peerPair.isNotEmpty && c.peerName.isNotEmpty) TextSpan(text: ' (${c.peerName})'),
                if (c.peerGender.isNotEmpty || c.peerRegion.isNotEmpty)
                  TextSpan(
                    text: ' · ${[genderName(c.peerGender), c.peerRegion.isEmpty ? '' : regionName(c.peerRegion)].where((x) => x.isNotEmpty).join(' · ')}',
                  ),
                if (c.peerRegion.isEmpty && c.peerCountry.isNotEmpty) TextSpan(text: ' ${flagEmoji(c.peerCountry)}'),
                const TextSpan(text: '\nChào hỏi đi bồ. Đừng chia sẻ số điện thoại hay địa chỉ nha.'),
              ]),
              textAlign: TextAlign.center,
            ),
          ),
          bottom: status == Status.ended
              ? SysLine(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Mascot(
                        mood: end?.by == 'peer'
                            ? Mood.buon
                            : (end?.reason == 'report' || end?.reason == 'block')
                                ? Mood.gian
                                : Mood.nhay,
                        size: 72,
                      ),
                      const SizedBox(height: 6),
                      Text(endText(end), style: TextStyle(color: t.fg, fontWeight: FontWeight.w600)),
                      KeepAfterEnd(client: c),
                    ],
                  ),
                )
              : null,
        );
    }

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Về trang chủ',
          icon: const Icon(Icons.chevron_left, size: 30),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        titleSpacing: 0,
        title: title,
        actions: [for (final a in actions) Center(child: a)],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: t.line),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (inChat) _StatusBar(key: const ValueKey('status'), client: c, onOpen: _openGames),
            Expanded(key: const ValueKey('content'), child: content),
            if (inChat) PresetChips(key: const ValueKey('presets'), client: c),
            if (inChat)
              Composer(
                key: const ValueKey('composer'),
                placeholder: c.peerPair.isNotEmpty ? 'Nhắn cho bồ quen…' : (c.privateChat ? 'Nhắn cho bạn…' : 'Nhắn cho người lạ…'),
                onSend: c.say,
                onTyping: c.typing,
              ),
            if (status == Status.ended)
              Padding(
                key: const ValueKey('endButtons'),
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: AloButton(
                        label: 'Về nhà',
                        large: true,
                        expand: true,
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AloButton(label: 'Tìm người mới', solid: true, large: true, expand: true, onPressed: c.find),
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

class _H2 extends StatelessWidget {
  final String text;
  const _H2(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(color: Tokens.of(context).fg, fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4),
        ),
      );
}

class _P extends StatelessWidget {
  final String text;
  const _P(this.text);
  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 300),
        child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: Tokens.of(context).mut, fontSize: 15)),
      );
}

/// Web `.center`: vertically centered column, scrolls if it doesn't fit.
class _CenterBox extends StatelessWidget {
  final List<Widget> children;
  const _CenterBox({required this.children});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight, minWidth: box.maxWidth),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 40),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  children[i],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OnlineCount extends StatelessWidget {
  final AloClient client;
  const _OnlineCount({required this.client});

  String _fmt(int n) {
    final s = n.toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
      b.write(s[i]);
    }
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: client.connected ? t.online : t.soft2, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text('${_fmt(client.online)} đang on', style: TextStyle(color: t.mut, fontSize: 13)),
        ],
      ),
    );
  }
}

class _Searching extends StatefulWidget {
  final AloClient client;
  const _Searching({required this.client});

  @override
  State<_Searching> createState() => _SearchingState();
}

class _SearchingState extends State<_Searching> {
  int _i = 0;
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 2500), (_) {
      if (mounted) setState(() => _i = (_i + 1) % _searchLines.length);
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.client;
    final region = c.prefs.region;
    final local = c.prefs.same && region.isNotEmpty;
    return _CenterBox(children: [
      const WaitWalk(size: 160),
      _H2(local ? 'Đang tìm người ở ${regionName(region)}…' : _searchLines[_i]),
      _P(local ? 'Hông có ai thì sau 10 giây sẽ tìm khắp nơi.' : 'Có người là ghép liền, bồ hổng cần làm gì hết.'),
      Text.rich(
        TextSpan(children: [
          const TextSpan(text: 'Bồ đang là '),
          TextSpan(
            text: profileLine(c.myName, c.myGender, c.prefs.hide ? '' : c.prefs.region),
            style: TextStyle(color: Tokens.of(context).fg, fontWeight: FontWeight.w700),
          ),
        ]),
        textAlign: TextAlign.center,
        style: TextStyle(color: Tokens.of(context).mut, fontSize: 14),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: AloButton(label: 'e đít rồ phai', onPressed: c.cancel),
      ),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.only(top: 14),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: Tokens.of(context).line))),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Chờ chán thì chơi với muffin nè',
                  style: TextStyle(color: Tokens.of(context).fg, fontSize: 14, fontWeight: FontWeight.w700)),
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 4),
                child: Text('Có người tới là chuyển qua tám liền', style: TextStyle(color: Tokens.of(context).mut, fontSize: 14)),
              ),
              GamePicker(client: c, disabled: false, onPick: () {}, only: soloGames),
            ],
          ),
        ),
      ),
    ]);
  }
}

/// One line under the header for whatever needs an answer: game invite, pending invite, running game.
class _StatusBar extends StatelessWidget {
  final AloClient client;
  final VoidCallback onOpen;
  const _StatusBar({super.key, required this.client, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final inv = client.gameInvite;
    final game = client.game;
    Widget bar({required Widget lead, required Widget end, VoidCallback? onTap}) => Material(
          color: t.bg,
          child: InkWell(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 10, 16, 10),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: t.line))),
              child: Row(children: [Expanded(child: lead), const SizedBox(width: 10), end]),
            ),
          ),
        );
    Widget lead(Widget icon, Widget text) => Row(children: [icon, const SizedBox(width: 10), Expanded(child: text)]);
    final style = TextStyle(color: t.fg, fontSize: 15);

    if (client.keep == Keep.asked && inv == null) {
      return bar(
        lead: lead(
          Icon(Icons.handshake_outlined, size: 18, color: t.fg),
          Text('Người lạ muốn tám tiếp với bồ 🤝', style: style, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        end: AloButton(label: 'Đồng ý', solid: true, onPressed: client.sendKeep),
      );
    }
    if (inv != null && inv.from == 'peer') {
      return bar(
        lead: lead(
          Icon(Icons.sports_esports_outlined, size: 18, color: t.fg),
          Text.rich(
            TextSpan(children: [
              const TextSpan(text: 'Người lạ rủ chơi '),
              TextSpan(text: gameName(inv.game), style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
            style: style,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        end: Row(mainAxisSize: MainAxisSize.min, children: [
          AloButton(label: 'Thôi', onPressed: client.declineGame),
          const SizedBox(width: 6),
          AloButton(label: 'Chơi', solid: true, onPressed: client.acceptGame),
        ]),
      );
    }
    if (inv != null && inv.from == 'me') {
      return bar(
        lead: lead(
          SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: t.fg, backgroundColor: t.soft2)),
          Text('Chờ người lạ nhận lời chơi ${gameName(inv.game)}…',
              style: style.copyWith(color: t.mut), maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        end: AloButton(label: 'Huỷ', onPressed: client.declineGame),
      );
    }
    if (game != null) {
      return bar(
        onTap: onOpen,
        lead: lead(
          Icon(Icons.sports_esports_outlined, size: 18, color: t.fg),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: gameName(game.kind), style: const TextStyle(fontWeight: FontWeight.w700)),
              TextSpan(text: ' · ${gameStatus(game.kind, game.state)}'),
            ]),
            style: style,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        end: Text('Mở', style: TextStyle(color: t.mut, fontSize: 14)),
      );
    }
    return const SizedBox.shrink();
  }
}

class _GameSheet extends StatelessWidget {
  final AloClient client;
  final VoidCallback onClose;
  const _GameSheet({required this.client, required this.onClose});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: client,
      builder: (context, _) {
        final game = client.game;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(
              title: game == null ? 'Chơi game hông?' : (game.solo ? 'Muffin · ${gameName(game.kind)}' : gameName(game.kind)),
              onClose: onClose,
              end: game != null ? AloButton(label: 'Thôi', onPressed: client.quitGame) : null,
            ),
            if (game != null)
              GameBoard(client: client, game: game)
            else
              GamePicker(client: client, disabled: client.gameInvite != null, onPick: onClose),
          ],
        );
      },
    );
  }
}

class _ReportDialog extends StatefulWidget {
  final AloClient client;
  const _ReportDialog({required this.client});

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  String _reason = _reasons.first;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return AloDialog(
      title: 'Báo cáo hay chặn',
      body: const Text(
        'Cả hai đều dừng cuộc tám và bồ sẽ không bị ghép lại với người này. Báo cáo thì đoạn chat được gửi cho đội kiểm duyệt.',
      ),
      middle: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final r in _reasons)
            InkWell(
              onTap: () => setState(() => _reason = r),
              child: Container(
                padding: const EdgeInsets.only(left: 20, right: 8),
                decoration: BoxDecoration(border: Border(top: BorderSide(color: t.line))),
                child: Row(
                  children: [
                    Expanded(child: Text(r, style: TextStyle(color: t.fg, fontSize: 15))),
                    // ignore: deprecated_member_use
                    Radio<String>(
                      value: r,
                      // ignore: deprecated_member_use
                      groupValue: _reason,
                      // ignore: deprecated_member_use
                      onChanged: (v) => setState(() => _reason = v ?? _reason),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      opts: [
        DialogOpt('Báo cáo', () {
          // Close first: reporting ends the chat, which also tries to close this dialog.
          final client = widget.client;
          final reason = _reason;
          Navigator.of(context).pop();
          client.report(reason);
        }, danger: true),
        DialogOpt('Chỉ chặn thôi', () {
          final client = widget.client;
          Navigator.of(context).pop();
          client.block();
        }),
        DialogOpt('Huỷ', () => Navigator.of(context).pop(), quiet: true),
      ],
    );
  }
}
