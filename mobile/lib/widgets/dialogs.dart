import 'package:flutter/material.dart';
import 'tokens.dart';

/// One full-width option row at the bottom of an [AloDialog] (web `.dialog .opts button`).
class DialogOpt {
  final String label;
  final VoidCallback onTap;
  final bool danger;
  final bool quiet;
  const DialogOpt(this.label, this.onTap, {this.danger = false, this.quiet = false});
}

/// Centered card dialog: title + text, optional middle content, stacked option rows.
class AloDialog extends StatelessWidget {
  final String title;
  final Widget? body;
  final Widget? middle;
  final List<DialogOpt> opts;
  const AloDialog({super.key, required this.title, this.body, this.middle, required this.opts});

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Dialog(
      backgroundColor: t.sheet,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: t.line)),
      insetPadding: const EdgeInsets.all(20),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 10),
                child: Column(
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: t.fg, fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                    if (body != null) ...[
                      const SizedBox(height: 6),
                      DefaultTextStyle.merge(
                        textAlign: TextAlign.center,
                        style: TextStyle(color: t.mut, fontSize: 14, height: 1.4),
                        child: body!,
                      ),
                    ],
                  ],
                ),
              ),
              if (middle != null) middle!,
              for (final o in opts)
                InkWell(
                  onTap: o.onTap,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 20),
                    decoration: BoxDecoration(border: Border(top: BorderSide(color: t.line))),
                    child: Text(
                      o.label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: o.danger ? t.danger : t.fg,
                        fontWeight: o.quiet ? FontWeight.w400 : FontWeight.w600,
                        fontSize: 15,
                      ),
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
