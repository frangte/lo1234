import 'package:flutter/material.dart';

import '../core/alo_client.dart';
import '../core/models.dart';
import 'buttons.dart';
import 'palettes.dart';
import 'sheet.dart';
import 'tokens.dart';

/// Gear button → sheet with light/dark mode and the background palette. Port of web SettingsButton.
class SettingsButton extends StatelessWidget {
  final AloClient client;
  const SettingsButton({super.key, required this.client});

  @override
  Widget build(BuildContext context) {
    return AloIconButton(
      icon: Icons.settings_outlined,
      size: 20,
      tooltip: 'Cài đặt',
      onPressed: () => showAloSheet<void>(
        context: context,
        builder: (ctx) => _SettingsSheet(client: client, onClose: () => Navigator.of(ctx).pop()),
      ),
    );
  }
}

class _SettingsSheet extends StatelessWidget {
  final AloClient client;
  final VoidCallback onClose;
  const _SettingsSheet({required this.client, required this.onClose});

  static const _modes = [(AppTheme.auto, 'Theo máy'), (AppTheme.light, 'Sáng'), (AppTheme.dark, 'Tối')];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: client,
      builder: (context, _) {
        final t = Tokens.of(context);
        Widget label(String s) => Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 8),
              child: Text(s, style: TextStyle(color: t.mut, fontSize: 13, fontWeight: FontWeight.w600)),
            );
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(title: 'Cài đặt', onClose: onClose),
            label('Chế độ'),
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(border: Border.all(color: t.line), borderRadius: BorderRadius.circular(12)),
              child: Row(
                children: [
                  for (final (i, (mode, name)) in _modes.indexed) ...[
                    if (i > 0) const SizedBox(width: 3),
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: client.theme == mode,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(9),
                          onTap: () => client.setTheme(mode),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            height: 34,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: client.theme == mode ? t.fg : Colors.transparent,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Text(
                              name,
                              style: TextStyle(
                                color: client.theme == mode ? t.bg : t.mut,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            label('Màu nền'),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [for (final p in palettes) _Swatch(p: p, on: client.palette == p.id, onTap: () => client.setPalette(p.id))],
            ),
            const SizedBox(height: 16),
            label('Âm thanh'),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: client.sound,
              onChanged: client.setSound,
              title: Text('Âm báo khi ghép được và có tin nhắn mới', style: TextStyle(color: t.fg, fontSize: 15)),
            ),
          ],
        );
      },
    );
  }
}

class _Swatch extends StatelessWidget {
  final Palette p;
  final bool on;
  final VoidCallback onTap;
  const _Swatch({required this.p, required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    Widget half(Tokens x) => Expanded(
          child: Container(
            color: x.bg,
            alignment: Alignment.center,
            child: Text('Aa', style: TextStyle(color: x.fg, fontWeight: FontWeight.w700, fontSize: 15)),
          ),
        );
    return Semantics(
      button: true,
      selected: on,
      label: p.name,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: 92,
          child: Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                height: 56,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: on ? t.fg : t.line, width: on ? 2 : 1),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    children: [
                      Row(children: [half(p.light), half(p.dark)]),
                      if (on)
                        Positioned(
                          top: 5,
                          right: 5,
                          child: Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(color: t.fg, shape: BoxShape.circle),
                            child: Icon(Icons.check, size: 14, color: t.bg),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              ExcludeSemantics(
                child: Text(
                  p.name,
                  style: TextStyle(color: on ? t.fg : t.mut, fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
