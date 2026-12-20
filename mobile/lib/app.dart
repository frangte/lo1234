import 'package:flutter/material.dart';
import 'core/alo_client.dart';
import 'core/models.dart';
import 'screens/welcome_screen.dart';
import 'widgets/palettes.dart';
import 'widgets/tokens.dart';

class AloApp extends StatefulWidget {
  final AloClient client;
  const AloApp({super.key, required this.client});

  @override
  State<AloApp> createState() => _AloAppState();
}

class _AloAppState extends State<AloApp> {
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  String? _lastToast;
  final _themes = <String, (ThemeData, ThemeData)>{};

  (ThemeData, ThemeData) _themesFor(String id) => _themes.putIfAbsent(id, () {
        final p = paletteById(id);
        return (buildTheme(Brightness.light, p.light), buildTheme(Brightness.dark, p.dark));
      });

  @override
  void initState() {
    super.initState();
    widget.client.addListener(_onClient);
  }

  @override
  void dispose() {
    widget.client.removeListener(_onClient);
    super.dispose();
  }

  /// Shows client.toast as a floating ink SnackBar, once per new toast.
  void _onClient() {
    final toast = widget.client.toast;
    if (toast == _lastToast) return;
    _lastToast = toast;
    if (toast == null) return;
    final m = _messenger.currentState;
    if (m == null) return;
    m.hideCurrentSnackBar();
    m.showSnackBar(SnackBar(
      content: Text(toast, textAlign: TextAlign.center),
      behavior: SnackBarBehavior.floating,
      duration: const Duration(milliseconds: 2600),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.client,
      builder: (context, child) => MaterialApp(
        title: 'lo1234',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: _messenger,
        theme: _themesFor(widget.client.palette).$1,
        darkTheme: _themesFor(widget.client.palette).$2,
        themeMode: switch (widget.client.theme) {
          AppTheme.light => ThemeMode.light,
          AppTheme.dark => ThemeMode.dark,
          AppTheme.auto => ThemeMode.system,
        },
        home: child,
      ),
      child: WelcomeScreen(client: widget.client),
    );
  }
}
