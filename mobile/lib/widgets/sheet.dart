import 'package:flutter/material.dart';
import 'buttons.dart';
import 'tokens.dart';

/// Bottom sheet like web `.sheet`: grab handle, 20px side padding, max 88% height.
/// With [fullHeight] the builder's child gets a bounded height (use Expanded inside a Column);
/// otherwise the child is wrapped in a scroll view and sized to content.
Future<T?> showAloSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool fullHeight = false,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    builder: (ctx) {
      final mq = MediaQuery.of(ctx);
      final t = Tokens.of(ctx);
      final maxH = mq.size.height * 0.88;
      final grab = Center(
        child: Container(
          width: 36,
          height: 4,
          margin: const EdgeInsets.only(top: 6, bottom: 14),
          decoration: BoxDecoration(color: t.soft2, borderRadius: BorderRadius.circular(2)),
        ),
      );
      final body = fullHeight
          ? SizedBox(
              height: maxH - mq.viewInsets.bottom > 200 ? maxH - mq.viewInsets.bottom : 200,
              child: Column(children: [grab, Expanded(child: builder(ctx))]),
            )
          : ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxH),
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [grab, builder(ctx)]),
              ),
            );
      return Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 8,
          bottom: 22 + mq.viewInsets.bottom,
        ),
        child: body,
      );
    },
  );
}

/// Title row of a sheet, with optional extra actions and a close button.
class SheetHeader extends StatelessWidget {
  final String title;
  final VoidCallback onClose;
  final Widget? end;
  const SheetHeader({super.key, required this.title, required this.onClose, this.end});

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: TextStyle(color: t.fg, fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          if (end != null) ...[end!, const SizedBox(width: 6)],
          AloIconButton(icon: Icons.close, size: 20, tooltip: 'Đóng', onPressed: onClose),
        ],
      ),
    );
  }
}
