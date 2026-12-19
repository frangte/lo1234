import 'package:flutter/material.dart';
import '../core/alo_client.dart';
import '../core/models.dart';
import 'buttons.dart';

/// Cycles theo máy → sáng → tối.
class ThemeButton extends StatelessWidget {
  final AloClient client;
  const ThemeButton({super.key, required this.client});

  static const _next = {AppTheme.auto: AppTheme.light, AppTheme.light: AppTheme.dark, AppTheme.dark: AppTheme.auto};
  static const _label = {
    AppTheme.auto: 'Giao diện: theo máy',
    AppTheme.light: 'Giao diện: sáng',
    AppTheme.dark: 'Giao diện: tối',
  };
  static const _icon = {
    AppTheme.auto: Icons.brightness_auto,
    AppTheme.light: Icons.light_mode,
    AppTheme.dark: Icons.dark_mode,
  };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: client,
      builder: (context, _) {
        final t = client.theme;
        return AloIconButton(
          icon: _icon[t]!,
          size: 20,
          tooltip: _label[t]!,
          onPressed: () => client.setTheme(_next[t]!),
        );
      },
    );
  }
}
