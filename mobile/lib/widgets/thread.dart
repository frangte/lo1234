import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:lottie/lottie.dart';
import '../core/models.dart';
import 'tokens.dart';
import 'typing_dots.dart';

String _hhmm(int ts) {
  final d = DateTime.fromMillisecondsSinceEpoch(ts);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.hour)}:${two(d.minute)}';
}

/// Centered grey system line (web `.sys`). Use [child] for rich text; bold spans use fg.
class SysLine extends StatelessWidget {
  final String? text;
  final Widget? child;
  const SysLine({super.key, this.text, this.child});

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      child: DefaultTextStyle.merge(
        textAlign: TextAlign.center,
        style: TextStyle(color: t.mut, fontSize: 13, height: 1.4),
        child: Center(child: child ?? Text(text ?? '', textAlign: TextAlign.center)),
      ),
    );
  }
}

/// Small round stranger avatar: their mascot mood, or a plain face if unknown.
class StrangerAvatar extends StatelessWidget {
  final bool visible;
  final String mood; // '' = unknown
  const StrangerAvatar({super.key, this.visible = true, this.mood = ''});

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final pic = mood.isNotEmpty;
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(color: !visible ? Colors.transparent : t.soft2, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: !visible
          ? null
          : pic
              ? SvgPicture.asset('assets/mascot/$mood.svg', width: 24, height: 24, excludeFromSemantics: true)
              : Icon(Icons.sentiment_satisfied_alt, size: 16, color: t.fg),
    );
  }
}

/// Messages as DM bubbles: mine right, theirs left with the avatar on the last bubble of a run.
class Thread extends StatefulWidget {
  final List<ChatLine> lines;
  final bool typing;
  final Widget? top;
  final Widget? bottom;
  final String avatar; // stranger's mascot mood

  /// Double-tap a message for ❤️, long-press for the others. Null = read-only.
  final void Function(String id, String emoji)? onReact;
  const Thread({super.key, required this.lines, this.typing = false, this.top, this.bottom, this.avatar = '', this.onReact});

  @override
  State<Thread> createState() => _ThreadState();
}

class _ThreadState extends State<Thread> {
  final _scroll = ScrollController();
  static const _gap = 5 * 60 * 1000;

  // Tracked here because the client may mutate the same list in place.
  int _count = 0;

  @override
  void initState() {
    super.initState();
    _count = widget.lines.length;
    _toBottom(animate: false);
  }

  @override
  void didUpdateWidget(Thread old) {
    super.didUpdateWidget(old);
    final added = widget.lines.length - _count;
    _count = widget.lines.length;
    if (added != 0 || old.typing != widget.typing || (old.bottom == null) != (widget.bottom == null)) {
      _toBottom(animate: added >= 0 && added <= 3);
    }
  }

  void _toBottom({required bool animate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final max = _scroll.position.maxScrollExtent;
      if (animate) {
        _scroll.animateTo(max, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
      } else {
        _scroll.jumpTo(max);
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final lines = widget.lines;
    final typing = widget.typing;
    final items = <Widget>[];
    if (widget.top != null) items.add(widget.top!);
    // Only the newest few stickers keep looping, so a long chat doesn't animate forever.
    final looping = lines.where((l) => l.sticker.isNotEmpty).map((l) => l.id).toList().reversed.take(3).toSet();
    for (var i = 0; i < lines.length; i++) {
      final l = lines[i];
      if (l.from == From.sys) {
        items.add(SysLine(key: ValueKey(l.id), text: l.text));
        continue;
      }
      final prev = i > 0 ? lines[i - 1] : null;
      final next = i + 1 < lines.length ? lines[i + 1] : null;
      final newTime = prev == null || prev.from == From.sys || l.ts - prev.ts > _gap;
      final sameAsPrev = prev != null && !newTime && prev.from == l.from;
      final sameAsNext =
          (next != null && next.from == l.from && next.ts - l.ts <= _gap) || (next == null && typing && l.from == From.them);
      items.add(Column(
        key: ValueKey(l.id),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (newTime)
            Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 8),
              child: Text(_hhmm(l.ts),
                  textAlign: TextAlign.center, style: TextStyle(color: t.mut, fontSize: 12, fontWeight: FontWeight.w500)),
            ),
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onDoubleTap: widget.onReact == null ? null : () => widget.onReact!(l.id, reactions.first),
            onLongPress: widget.onReact == null ? null : () => _pickReaction(context, l),
            child: Bubble(
              me: l.from == From.me,
              text: l.text,
              sticker: l.sticker,
              loopSticker: looping.contains(l.id),
              joinTop: sameAsPrev,
              joinBottom: sameAsNext,
              last: !sameAsNext,
              avatar: widget.avatar,
            ),
          ),
          if (l.reactMe.isNotEmpty || l.reactThem.isNotEmpty)
            Align(
              alignment: l.from == From.me ? Alignment.centerRight : Alignment.centerLeft,
              child: Padding(
                padding: EdgeInsets.only(left: l.from == From.me ? 0 : 44, right: l.from == From.me ? 8 : 0, bottom: 4),
                child: _ReactPill(line: l, onTap: widget.onReact == null || l.reactMe.isEmpty ? null : () => widget.onReact!(l.id, l.reactMe)),
              ),
            ),
        ],
      ));
    }
    if (typing) {
      items.add(Bubble(key: const ValueKey('typing'), me: false, typing: true, last: true, avatar: widget.avatar));
    }
    if (widget.bottom != null) items.add(widget.bottom!);

    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: items,
    );
  }
}

extension on _ThreadState {
  void _pickReaction(BuildContext context, ChatLine l) {
    HapticFeedback.selectionClick();
    final t = Tokens.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.sheet,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final r in reactions)
                Semantics(
                  button: true,
                  selected: l.reactMe == r,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      widget.onReact?.call(l.id, r);
                    },
                    child: Container(
                      width: 48,
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: l.reactMe == r ? t.soft : null, shape: BoxShape.circle),
                      child: Text(r, style: const TextStyle(fontSize: 26)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The little reactions pill under a message. Tapping it takes my reaction off.
class _ReactPill extends StatelessWidget {
  final ChatLine line;
  final VoidCallback? onTap;
  const _ReactPill({required this.line, this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final both = line.reactMe.isNotEmpty && line.reactMe == line.reactThem;
    final shown = [
      if (line.reactThem.isNotEmpty) line.reactThem,
      if (line.reactMe.isNotEmpty && !both) line.reactMe,
    ].join();
    return Semantics(
      label: 'Cảm xúc: ${[line.reactThem, line.reactMe].where((e) => e.isNotEmpty).join(' ')}',
      button: onTap != null,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          transform: Matrix4.translationValues(0, -6, 0),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          decoration: BoxDecoration(color: t.sheet, borderRadius: BorderRadius.circular(12), border: Border.all(color: t.line)),
          child: Text(both ? '$shown 2' : shown, style: TextStyle(fontSize: 13, color: t.mut)),
        ),
      ),
    );
  }
}

/// One DM bubble row.
class Bubble extends StatelessWidget {
  final bool me;
  final String text;
  final bool joinTop;
  final bool joinBottom;
  final bool last;
  final bool typing;
  final String avatar;
  final String sticker;
  final bool loopSticker;
  const Bubble({
    super.key,
    required this.me,
    this.avatar = '',
    this.text = '',
    this.sticker = '',
    this.loopSticker = true,
    this.joinTop = false,
    this.joinBottom = false,
    this.last = false,
    this.typing = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    const big = Radius.circular(20);
    const small = Radius.circular(5);
    final radius = me
        ? BorderRadius.only(
            topLeft: big, bottomLeft: big, topRight: joinTop ? small : big, bottomRight: joinBottom ? small : big)
        : BorderRadius.only(
            topRight: big, bottomRight: big, topLeft: joinTop ? small : big, bottomLeft: joinBottom ? small : big);
    final w = MediaQuery.sizeOf(context).width;
    final maxW = (w * 0.75).clamp(0.0, 460.0);
    return Padding(
      padding: EdgeInsets.only(top: 2, bottom: last ? 8 : 0),
      child: Row(
        mainAxisAlignment: me ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!me) ...[StrangerAvatar(visible: !joinBottom, mood: avatar), const SizedBox(width: 8)],
          if (sticker.isNotEmpty)
            Semantics(
              label: 'Sticker muffin: ${stickerName(sticker)}',
              image: true,
              child: ExcludeSemantics(
                child: Lottie.asset('assets/lottie/$sticker.json', width: 120, height: 120, repeat: loopSticker),
              ),
            )
          else
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxW),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                decoration: BoxDecoration(color: me ? t.fg : t.soft2, borderRadius: radius),
                child: typing
                    ? const TypingDots()
                    : Text(text, style: TextStyle(color: me ? t.bg : t.fg, fontSize: 15, height: 1.35)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Reply box: rounded pill with a "Gửi" button inside. Keyboard action sends.
class Composer extends StatefulWidget {
  final String placeholder;
  final ValueChanged<String> onSend;
  final ValueChanged<bool>? onTyping;
  final bool autofocus;
  const Composer({super.key, required this.placeholder, required this.onSend, this.onTyping, this.autofocus = false});

  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  Timer? _timer;
  bool _typingOn = false;

  @override
  void dispose() {
    _timer?.cancel();
    final onTyping = widget.onTyping;
    if (_typingOn && onTyping != null) scheduleMicrotask(() => onTyping(false));
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _stop() {
    _timer?.cancel();
    if (_typingOn) {
      _typingOn = false;
      widget.onTyping?.call(false);
    }
  }

  void _changed(String v) {
    setState(() {}); // refresh the send button state
    final onTyping = widget.onTyping;
    if (onTyping == null) return;
    if (!_typingOn && v.isNotEmpty) {
      _typingOn = true;
      onTyping(true);
    }
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 2), _stop);
  }

  void _send() {
    final v = _text.text;
    if (v.trim().isEmpty) return;
    widget.onSend(v);
    _text.clear();
    setState(() {});
    _stop();
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final empty = _text.text.trim().isEmpty;
    return Container(
      color: t.bg,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: AnimatedBuilder(
        animation: _focus,
        builder: (context, child) => Container(
          padding: const EdgeInsets.fromLTRB(16, 4, 6, 4),
          decoration: BoxDecoration(
            color: t.bg,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _focus.hasFocus ? t.mut : t.line),
          ),
          child: child,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _text,
                focusNode: _focus,
                autofocus: widget.autofocus,
                minLines: 1,
                maxLines: 5,
                keyboardType: TextInputType.multiline,
                textInputAction: TextInputAction.send,
                textCapitalization: TextCapitalization.sentences,
                inputFormatters: [LengthLimitingTextInputFormatter(1000)],
                onChanged: _changed,
                onSubmitted: (_) => _send(),
                style: TextStyle(color: t.fg, fontSize: 15, height: 1.35),
                decoration: InputDecoration(
                  hintText: widget.placeholder,
                  hintStyle: TextStyle(color: t.mut),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 36,
              child: TextButton(
                onPressed: empty ? null : _send,
                style: TextButton.styleFrom(
                  foregroundColor: t.fg,
                  disabledForegroundColor: t.mut,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  minimumSize: const Size(0, 36),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                child: const Text('Gửi'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
