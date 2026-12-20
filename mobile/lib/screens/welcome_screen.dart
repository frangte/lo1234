import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../core/alo_client.dart';
import '../widgets/dance_hero.dart';
import '../widgets/mascot.dart';
import '../widgets/theme_button.dart';
import '../widgets/tokens.dart';
import '../widgets/typing_dots.dart';
import 'legal_screen.dart';
import 'start.dart';

class _Topic {
  final String q;
  final String mood;
  final List<String> a; // 'board' renders the small Connect-4 picture
  const _Topic(this.q, this.mood, this.a);
}

const _topics = <_Topic>[
  _Topic('Kể nghe coi', Mood.cuoi, [
    'dễ lắm: bấm Bắt đầu là tui ghép bồ với một người ngẫu nhiên đang online',
    'hợp thì tám tiếp, chán thì rủ chơi game, hông hợp thì bấm Next qua người khác',
  ]),
  _Topic('Có an toàn hông?', Mood.nhay, [
    'không tên, không ảnh, không số điện thoại. người lạ chỉ thấy chữ bồ gõ thôi',
    'server không lưu tin nhắn, lịch sử nằm trên máy bồ',
    'gặp ai kỳ cục thì bấm lá cờ báo cáo, hai người không bao giờ bị ghép lại',
    'à, chỉ dành cho 18+ nha',
  ]),
  _Topic('Có game gì?', Mood.yeu, [
    '4 trò chơi ngay trong khung chat: Cờ ca-rô, Thả 4, Oẳn tù tì, Bạn chọn cái nào',
    'board',
    'thua thì kể một bí mật, luật tự đặt 😏',
  ]),
  _Topic('Có tốn tiền hông?', Mood.ngacnhien, ['hông, hiện tại free hết nha']),
];

const _intro = ['sông sâu nước chảy đá mòn', 'khi xưa còn nhỏ, sau này lớn lên'];

class _Msg {
  final int id;
  final bool bot;
  final String body;
  const _Msg(this.id, this.bot, this.body);
}

/// Landing: the page is a conversation with the muffin (port of web Landing.tsx).
class WelcomeScreen extends StatefulWidget {
  final AloClient client;
  const WelcomeScreen({super.key, required this.client});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _msgs = <_Msg>[];
  final _asked = <String>{};
  final _timers = <Timer>[];
  final _scroll = ScrollController();
  bool _typing = false;
  String _mood = Mood.vui;

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _scroll.dispose();
    super.dispose();
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(_scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    });
  }

  void _ask(_Topic t) {
    if (_typing) return;
    final base = DateTime.now().millisecondsSinceEpoch;
    setState(() {
      _asked.add(t.q);
      _msgs.add(_Msg(base, false, t.q));
      _typing = true;
      _mood = Mood.ngacnhien;
    });
    _scrollDown();
    for (var i = 0; i < t.a.length; i++) {
      final body = t.a[i];
      final last = i == t.a.length - 1;
      _timers.add(Timer(Duration(milliseconds: 650 + i * 750), () {
        if (!mounted) return;
        setState(() {
          _msgs.add(_Msg(base + i + 1, true, body));
          _mood = t.mood;
          if (last) _typing = false;
        });
        if (last) {
          // after the answer, go back to dancing
          _timers.add(Timer(const Duration(seconds: 4), () {
            if (mounted) setState(() => _mood = Mood.vui);
          }));
        }
        _scrollDown();
      }));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final narrow = w <= 480;
    final all = <_Msg>[
      for (var i = 0; i < _intro.length; i++) _Msg(-1 - i, true, _intro[i]),
      ..._msgs,
    ];
    final left = _topics.where((x) => !_asked.contains(x.q)).toList();

    final convo = <Widget>[];
    for (var i = 0; i < all.length; i++) {
      final m = all[i];
      final next = i + 1 < all.length ? all[i + 1] : null;
      final prev = i > 0 ? all[i - 1] : null;
      final lastOfRun = !(next != null && next.bot == m.bot) && !(_typing && m.bot && next == null);
      final firstOfRun = prev == null || prev.bot != m.bot;
      final delay = m.id < 0 ? Duration(milliseconds: 150 + (-(m.id + 1)) * 350) : Duration.zero;
      convo.add(_Appear(
        key: ValueKey(m.id),
        delay: delay,
        child: m.body == 'board'
            ? const _Board()
            : _LpBubble(
                bot: m.bot,
                text: m.body,
                avatar: m.bot && lastOfRun ? Mood.vui : null,
                joinTop: !firstOfRun,
                joinBottom: !lastOfRun,
                lastOfRun: lastOfRun,
              ),
      ));
    }
    if (_typing) {
      convo.add(const _Appear(
        key: ValueKey('typing'),
        child: _LpBubble(bot: true, avatar: Mood.ngacnhien, lastOfRun: true, typing: true),
      ));
    }

    final alo = (w * 0.2).clamp(72.0, 96.0);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              children: [
                // top bar
                SizedBox(
                  height: 72,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        SvgPicture.asset('assets/mascot/vui.svg', width: 34, height: 34, excludeFromSemantics: true),
                        const SizedBox(width: 10),
                        Text('lo1234',
                            style: TextStyle(color: t.fg, fontWeight: FontWeight.w700, fontSize: 18, letterSpacing: -0.36)),
                        const Spacer(),
                        SettingsButton(client: widget.client),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    controller: _scroll,
                    padding: EdgeInsets.fromLTRB(20, narrow ? 24 : 56, 20, 0),
                    children: [
                      // hero
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: _mood == Mood.vui
                                ? DanceHero(size: narrow ? 96 : 132)
                                : Mascot(mood: _mood, size: narrow ? 96 : 132, bob: true),
                          ),
                          SizedBox(width: narrow ? 12 : 18),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'lô?',
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(
                                    color: t.fg,
                                    fontSize: alo,
                                    fontWeight: FontWeight.w800,
                                    height: 0.9,
                                    letterSpacing: -0.04 * alo,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  'gì đấy',
                                  style: TextStyle(
                                    color: t.mut,
                                    fontSize: narrow ? 20 : 24,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      ...convo,
                      const SizedBox(height: 18),
                      // quick replies
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final x in left) _Chip(label: x.q, onTap: _typing ? null : () => _ask(x)),
                          if (!narrow) _Chip(label: 'Bắt đầu', go: true, onTap: () => startChat(context, widget.client)),
                        ],
                      ),
                      if (narrow) ...[
                        const SizedBox(height: 8),
                        _Chip(label: 'Bắt đầu', go: true, big: true, onTap: () => startChat(context, widget.client)),
                      ],
                      const SizedBox(height: 40),
                      // footer
                      Padding(
                        padding: const EdgeInsets.only(top: 28, bottom: 36),
                        child: Wrap(
                          spacing: 18,
                          runSpacing: 6,
                          children: [
                            _FootLink('Điều khoản', () => Navigator.of(context)
                                .push(MaterialPageRoute<void>(builder: (_) => const TermsScreen()))),
                            _FootLink('Quyền riêng tư', () => Navigator.of(context)
                                .push(MaterialPageRoute<void>(builder: (_) => const PrivacyScreen()))),
                            Text('Hỗ trợ: hotro@lo1234.vn', style: TextStyle(color: t.mut, fontSize: 13)),
                            Text('© ${DateTime.now().year} lo1234 · 18+', style: TextStyle(color: t.mut, fontSize: 13)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FootLink extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _FootLink(this.label, this.onTap);
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Text(label, style: TextStyle(color: Tokens.of(context).mut, fontSize: 13)),
      );
}

class _Chip extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool go;
  final bool big;
  const _Chip({required this.label, required this.onTap, this.go = false, this.big = false});

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final h = big ? 52.0 : 42.0;
    return Opacity(
      opacity: onTap == null ? 0.5 : 1,
      child: SizedBox(
        height: h,
        width: big ? double.infinity : null,
        child: Material(
          color: go ? t.fg : t.bg,
          shape: StadiumBorder(side: BorderSide(color: go ? t.fg : t.line)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: go ? 20 : 16),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  style: TextStyle(color: go ? t.bg : t.fg, fontWeight: FontWeight.w600, fontSize: big ? 16 : 15),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A landing bubble: bot on the left (muffin avatar on the last of a run), me on the right.
class _LpBubble extends StatelessWidget {
  final bool bot;
  final String text;
  final String? avatar; // mascot mood for the avatar, null = empty slot
  final bool joinTop;
  final bool joinBottom;
  final bool lastOfRun;
  final bool typing;
  const _LpBubble({
    required this.bot,
    this.text = '',
    this.avatar,
    this.joinTop = false,
    this.joinBottom = false,
    this.lastOfRun = false,
    this.typing = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    const big = Radius.circular(20);
    const small = Radius.circular(5);
    final radius = bot
        ? BorderRadius.only(
            topLeft: joinTop ? small : big, bottomLeft: joinBottom ? small : big, topRight: big, bottomRight: big)
        : BorderRadius.only(
            topRight: joinTop ? small : big, bottomRight: joinBottom ? small : big, topLeft: big, bottomLeft: big);
    final maxW = MediaQuery.sizeOf(context).width.clamp(0.0, 640.0) * 0.75;
    final bubble = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxW),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
        decoration: BoxDecoration(color: bot ? t.soft2 : t.fg, borderRadius: radius),
        child: typing
            ? const TypingDots()
            : Text(text, style: TextStyle(color: bot ? t.fg : t.bg, fontSize: 16, height: 1.35)),
      ),
    );
    return Padding(
      padding: EdgeInsets.only(top: 3, bottom: lastOfRun ? 8 : 0),
      child: Row(
        mainAxisAlignment: bot ? MainAxisAlignment.start : MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (bot) ...[
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(color: avatar != null ? Colors.white : Colors.transparent, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: avatar != null
                  ? SvgPicture.asset('assets/mascot/$avatar.svg', width: 26, height: 26, excludeFromSemantics: true)
                  : null,
            ),
            const SizedBox(width: 8),
          ],
          Flexible(child: bubble),
        ],
      ),
    );
  }
}

/// The little static Connect-4 board in the "Có game gì?" answer.
class _Board extends StatelessWidget {
  const _Board();
  static const _c4 = '.......' '.......' '...b...' '..ab...' '..aab..' '.abba..';

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 36, top: 6, bottom: 10),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 240),
          child: Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(color: t.soft, borderRadius: BorderRadius.circular(16)),
            child: Semantics(
              label: 'Bàn cờ Thả 4',
              child: GridView.count(
                crossAxisCount: 7,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                children: [
                  for (final c in _c4.split(''))
                    Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: c == 'a' ? t.fg : t.bg,
                        border: c == 'b' ? Border.all(color: t.fg, width: 4) : null,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fade + slide-up entrance after an optional delay (web `lpin`).
class _Appear extends StatefulWidget {
  final Widget child;
  final Duration delay;
  const _Appear({super.key, required this.child, this.delay = Duration.zero});

  @override
  State<_Appear> createState() => _AppearState();
}

class _AppearState extends State<_Appear> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 320));
  Timer? _t;
  static const _curve = Cubic(0.2, 0.8, 0.2, 1);

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      _c.forward();
    } else {
      _t = Timer(widget.delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final v = _curve.transform(_c.value);
        return Opacity(
          opacity: _c.value,
          child: Transform.translate(
            offset: Offset(0, 10 * (1 - v)),
            child: Transform.scale(scale: 0.98 + 0.02 * v, child: child),
          ),
        );
      },
    );
  }
}
