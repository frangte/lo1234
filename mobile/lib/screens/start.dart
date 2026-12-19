import 'package:flutter/material.dart';
import '../core/alo_client.dart';
import '../widgets/dialogs.dart';
import '../widgets/tokens.dart';
import 'chat_screen.dart';
import 'legal_screen.dart';

enum _Gate { ok, terms, privacy }

/// Asks "Bồ đủ 18 tuổi chưa?" once. Returns true when the user may chat.
Future<bool> ensureAge(BuildContext context, AloClient client) async {
  if (client.ageOk) return true;
  final r = await showDialog<_Gate>(context: context, builder: (_) => const _AgeDialog());
  if (!context.mounted) return false;
  switch (r) {
    case _Gate.ok:
      client.confirmAge();
      return true;
    case _Gate.terms:
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const TermsScreen()));
      return false;
    case _Gate.privacy:
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PrivacyScreen()));
      return false;
    case null:
      return false;
  }
}

/// Any "Tìm người lạ" control: 18+ gate the first time, then open the chat screen and search.
Future<void> startChat(BuildContext context, AloClient client) async {
  if (!await ensureAge(context, client)) return;
  if (!context.mounted) return;
  client.find();
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ChatScreen(client: client)));
}

class _AgeDialog extends StatelessWidget {
  const _AgeDialog();

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    Widget link(String text, _Gate g) => GestureDetector(
          onTap: () => Navigator.of(context).pop(g),
          child: Text(
            text,
            style: TextStyle(
              color: t.mut,
              fontSize: 14,
              height: 1.4,
              decoration: TextDecoration.underline,
              decorationColor: t.mut,
            ),
          ),
        );
    return AloDialog(
      title: 'Bồ đủ 18 tuổi chưa?',
      body: Text.rich(
        TextSpan(children: [
          const TextSpan(text: 'lo1234 chỉ dành cho người từ 18 tuổi. Bấm tiếp là bồ đồng ý với '),
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: link('Điều khoản', _Gate.terms),
          ),
          const TextSpan(text: ' và '),
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: link('Quyền riêng tư', _Gate.privacy),
          ),
          const TextSpan(text: '.'),
        ]),
        textAlign: TextAlign.center,
      ),
      opts: [
        DialogOpt('Đủ 18 rồi, vô thôi', () => Navigator.of(context).pop(_Gate.ok)),
        DialogOpt('Chưa đủ', () => Navigator.of(context).pop(), quiet: true),
      ],
    );
  }
}
