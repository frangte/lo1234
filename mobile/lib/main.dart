import 'dart:async';

import 'package:flutter/material.dart';
import 'app.dart';
import 'core/alo_client.dart';

/// Server address. The default (10.0.2.2) is the host machine as seen from the Android emulator.
/// On a real phone (same Wi-Fi as the server), run:
///   flutter run --dart-define=WS_URL=ws://<LAN-IP>:8080/ws
/// For production: --dart-define=WS_URL=wss://lo1234.vn/ws
const wsUrl = String.fromEnvironment('WS_URL', defaultValue: 'ws://10.0.2.2:8080/ws');

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final client = AloClient(wsUrl: wsUrl);
  unawaited(client.init()); // loads prefs/theme/age, then connects (auto-reconnect)
  runApp(AloApp(client: client));
}
