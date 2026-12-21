// "Kết nối lại" (bồ quen, rủ tám lại) and the tap-to-send preset messages.
// Port of web/src/components/Again.tsx and Presets.tsx.
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lottie/lottie.dart';
import '../core/alo_client.dart';
import '../core/models.dart';
import 'buttons.dart';
import 'tokens.dart';

/// A bồ quen invited me to chat again. Shown on top of every screen (see app.dart).
class CallBanner extends StatelessWidget {
  final AloClient client;

  /// Called after "Tám" so the app can show the chat screen.
  final VoidCallback onAccept;
  const CallBanner({super.key, required this.client, required this.onAccept});

  @override
  Widget build(BuildContext context) {
    final cl = client.friendCall;
    if (cl == null || cl.from != 'peer' || client.status == Status.chatting) return const SizedBox.shrink();
    final t = Tokens.of(context);
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: Material(
          color: t.sheet,
          elevation: 6,
          shadowColor: Colors.black26,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: t.line)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: client.friendName(cl.pair), style: const TextStyle(fontWeight: FontWeight.w700)),
                      const TextSpan(text: ' rủ tám lại'),
                    ]),
                    style: TextStyle(color: t.fg, fontSize: 15),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                AloButton(label: 'Thôi', onPressed: client.declineCall),
                const SizedBox(width: 6),
                AloButton(
                  label: 'Tám',
                  solid: true,
                  onPressed: () {
                    client.acceptCall();
                    onAccept();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The "Bồ quen" list on the idle screen: who's online, and "Rủ tám".
class FriendList extends StatelessWidget {
  final AloClient client;
  const FriendList({super.key, required this.client});

  @override
  Widget build(BuildContext context) {
    final list = client.friendList;
    if (list.isEmpty) return const SizedBox.shrink();
    final t = Tokens.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('BỒ QUEN', style: TextStyle(color: t.mut, fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
            ),
            for (final f in list) _FriendRow(client: client, friend: f),
          ],
        ),
      ),
    );
  }
}

class _FriendRow extends StatelessWidget {
  final AloClient client;
  final Friend friend;
  const _FriendRow({required this.client, required this.friend});

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final on = client.friendOnline[friend.pair] == true;
    final calling = client.friendCall?.from == 'me' && client.friendCall?.pair == friend.pair;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: t.line))),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: t.soft, borderRadius: BorderRadius.circular(12)),
            child: Text(friend.emoji, style: const TextStyle(fontSize: 20)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(friend.name,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: t.fg, fontSize: 15, fontWeight: FontWeight.w600)),
                Row(children: [
                  Container(width: 8, height: 8, decoration: BoxDecoration(color: on ? t.online : t.soft2, shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  Text(on ? 'đang on' : 'đang off', style: TextStyle(color: t.mut, fontSize: 13)),
                ]),
              ],
            ),
          ),
          if (calling)
            AloButton(
              label: 'Huỷ',
              icon: SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: t.fg)),
              onPressed: client.declineCall,
            )
          else
            AloButton(label: 'Rủ tám', solid: true, onPressed: on && client.friendCall == null ? () => client.callFriend(friend.pair) : null),
        ],
      ),
    );
  }
}

/// On the end screen: 2 minutes to both say "muốn tám tiếp".
class KeepAfterEnd extends StatefulWidget {
  final AloClient client;
  const KeepAfterEnd({super.key, required this.client});

  @override
  State<KeepAfterEnd> createState() => _KeepAfterEndState();
}

class _KeepAfterEndState extends State<KeepAfterEnd> {
  bool _open = true;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 115), () {
      if (mounted) setState(() => _open = false);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.client;
    if (!_open || c.peerPair.isNotEmpty || c.end?.reason == 'report' || c.end?.reason == 'block' || c.keep == Keep.done) return const SizedBox.shrink();
    final t = Tokens.of(context);
    Widget col(String text, Widget? button) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(text, textAlign: TextAlign.center, style: TextStyle(color: t.mut, fontSize: 14)),
              if (button != null) ...[const SizedBox(height: 8), button],
            ]),
          ),
        );
    switch (c.keep) {
      case Keep.asked:
        return col('Người lạ muốn tám tiếp với bồ 🤝', AloButton(label: 'Đồng ý', solid: true, onPressed: c.sendKeep));
      case Keep.sent:
        return col('Đã rủ tám tiếp, chờ người lạ đồng ý…', null);
      default:
        return col(
          'Hợp cạ hông? Hai bồ cùng bấm là lần sau tám lại được.',
          AloButton(label: 'Muốn tám tiếp', icon: const Icon(Icons.handshake_outlined), onPressed: c.sendKeep),
        );
    }
  }
}

/// Conversation starters until I've said something, then quick replies behind the ⚡ chip.
class PresetChips extends StatefulWidget {
  final AloClient client;
  const PresetChips({super.key, required this.client});

  @override
  State<PresetChips> createState() => _PresetChipsState();
}

class _PresetChipsState extends State<PresetChips> {
  static final _rng = Random();
  bool _quick = false;
  List<String> _openers = const [];
  List<String>? _from;

  void _shuffle() {
    final all = [...widget.client.presets.goiChuyen]..shuffle(_rng);
    _openers = all.take(3).toList();
    _from = widget.client.presets.goiChuyen;
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.client;
    if (!identical(_from, c.presets.goiChuyen)) _shuffle();
    final said = c.lines.any((l) => l.from == From.me);
    final t = Tokens.of(context);

    Widget chip({String? text, IconData? icon, required VoidCallback onTap, bool on = false, String? tooltip}) {
      final child = Material(
        color: on ? t.soft : t.bg,
        shape: StadiumBorder(side: BorderSide(color: t.line)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 32,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: text == null ? 8 : 12),
              child: Center(
                widthFactor: 1,
                child: text != null
                    ? Text(text, maxLines: 1, style: TextStyle(color: t.fg, fontSize: 14))
                    : Icon(icon, size: 16, color: on ? t.fg : t.mut),
              ),
            ),
          ),
        ),
      );
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: tooltip != null ? Tooltip(message: tooltip, child: child) : child,
      );
    }

    final chips = <Widget>[
      chip(icon: Icons.emoji_emotions_outlined, tooltip: 'Sticker muffin', onTap: () => showStickerSheet(context, c)),
      if (!said && _openers.isNotEmpty) ...[
        chip(icon: Icons.casino_outlined, tooltip: 'Đổi câu khác', onTap: () => setState(_shuffle)),
        for (final s in _openers) chip(text: s, onTap: () => c.say(s)),
      ],
      if (said && c.presets.traLoiNhanh.isNotEmpty) ...[
        chip(icon: Icons.bolt, tooltip: 'Trả lời nhanh', on: _quick, onTap: () => setState(() => _quick = !_quick)),
        if (_quick) for (final s in c.presets.traLoiNhanh) chip(text: s, onTap: () => c.say(s)),
      ],
    ];
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(14, 8, 6, 0),
        children: chips,
      ),
    );
  }
}

/// Grid of animated muffin stickers; tapping one sends it.
void showStickerSheet(BuildContext context, AloClient client) {
  final t = Tokens.of(context);
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: t.sheet,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: SizedBox(
        height: 300,
        child: GridView.count(
          crossAxisCount: 4,
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          children: [
            for (final (id, name) in stickers)
              Semantics(
                button: true,
                label: name,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    client.sendSticker(id);
                  },
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ExcludeSemantics(child: Lottie.asset('assets/lottie/$id.json', width: 56, height: 56)),
                      Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: t.mut, fontSize: 11)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// "Phòng riêng" waiting for a friend: the link, the code, copy and cancel.
class RoomPanel extends StatelessWidget {
  final AloClient client;
  const RoomPanel({super.key, required this.client});

  @override
  Widget build(BuildContext context) {
    final room = client.room;
    if (room == null) return const SizedBox.shrink();
    final t = Tokens.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Phòng riêng đã sẵn sàng', style: TextStyle(color: t.fg, fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text('Gửi link này cho bạn. Bạn mở link hoặc nhập mã trong app là hai bồ vô tám liền. Dùng một lần, mở trong 30 phút.',
              textAlign: TextAlign.center, style: TextStyle(color: t.mut, fontSize: 14)),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: t.soft, borderRadius: BorderRadius.circular(12)),
            child: SelectableText(room.link.replaceFirst(RegExp(r'^https?://'), ''),
                textAlign: TextAlign.center, style: TextStyle(color: t.fg, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(children: [
              const TextSpan(text: 'Mã phòng: '),
              TextSpan(text: room.code, style: TextStyle(color: t.fg, fontWeight: FontWeight.w700, letterSpacing: 2)),
            ]),
            style: TextStyle(color: t.mut, fontSize: 14),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              AloButton(
                label: 'Chép link',
                solid: true,
                icon: const Icon(Icons.copy, size: 16),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: '${room.link}\nVô tám với mình nè (mã ${room.code})'));
                  if (context.mounted) {
                    ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('Đã chép link, dán gửi bạn nha')));
                  }
                },
              ),
              AloButton(label: 'Huỷ phòng', onPressed: client.cancelRoom),
            ],
          ),
          const SizedBox(height: 10),
          Text('Đang chờ bạn vô…', style: TextStyle(color: t.mut, fontSize: 13)),
        ],
      ),
    );
  }
}

/// Ask for a friend's 6-letter room code and join.
Future<void> askRoomCode(BuildContext context, AloClient client) async {
  final ctl = TextEditingController();
  final code = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Nhập mã phòng'),
      content: TextField(
        controller: ctl,
        autofocus: true,
        maxLength: 6,
        textCapitalization: TextCapitalization.characters,
        style: const TextStyle(fontSize: 20, letterSpacing: 4, fontWeight: FontWeight.w700),
        textAlign: TextAlign.center,
        decoration: const InputDecoration(hintText: 'ABC234', counterText: ''),
        onSubmitted: (v) => Navigator.of(ctx).pop(v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Huỷ')),
        FilledButton(onPressed: () => Navigator.of(ctx).pop(ctl.text), child: const Text('Vô phòng')),
      ],
    ),
  );
  ctl.dispose();
  if (code != null && RegExp(r'^[A-Za-z0-9]{6}$').hasMatch(code.trim())) client.joinRoom(code);
}
