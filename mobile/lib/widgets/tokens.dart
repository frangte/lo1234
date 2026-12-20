import 'package:flutter/material.dart';

/// Monochrome design tokens, same values as web/src/index.css.
@immutable
class Tokens extends ThemeExtension<Tokens> {
  final Color bg;
  final Color fg;
  final Color mut;
  final Color line;
  final Color soft;
  final Color soft2;
  final Color sheet;
  final Color scrim;
  final Color online;
  final Color danger;

  const Tokens({
    required this.bg,
    required this.fg,
    required this.mut,
    required this.line,
    required this.soft,
    required this.soft2,
    required this.sheet,
    required this.scrim,
    required this.online,
    required this.danger,
  });

  static const Color onlineGreen = Color(0xFF1FB954);
  static const Color dangerRed = Color(0xFFE0245E);

  static const Tokens light = Tokens(
    bg: Color(0xFFFFFFFF),
    fg: Color(0xFF000000),
    mut: Color(0xFF737373),
    line: Color(0x1F000000), // 12% black
    soft: Color(0xFFF5F5F5),
    soft2: Color(0xFFEBEBEB),
    sheet: Color(0xFFFFFFFF),
    scrim: Color(0x73000000), // 45%
    online: onlineGreen,
    danger: dangerRed,
  );

  static const Tokens dark = Tokens(
    bg: Color(0xFF101010),
    fg: Color(0xFFF3F5F7),
    mut: Color(0xFF8A8A8A),
    line: Color(0x26F3F5F7), // 15% white
    soft: Color(0xFF1E1E1E),
    soft2: Color(0xFF2A2A2A),
    sheet: Color(0xFF181818),
    scrim: Color(0xA6000000), // 65%
    online: onlineGreen,
    danger: dangerRed,
  );

  static Tokens of(BuildContext context) => Theme.of(context).extension<Tokens>() ?? light;

  @override
  Tokens copyWith({
    Color? bg,
    Color? fg,
    Color? mut,
    Color? line,
    Color? soft,
    Color? soft2,
    Color? sheet,
    Color? scrim,
    Color? online,
    Color? danger,
  }) =>
      Tokens(
        bg: bg ?? this.bg,
        fg: fg ?? this.fg,
        mut: mut ?? this.mut,
        line: line ?? this.line,
        soft: soft ?? this.soft,
        soft2: soft2 ?? this.soft2,
        sheet: sheet ?? this.sheet,
        scrim: scrim ?? this.scrim,
        online: online ?? this.online,
        danger: danger ?? this.danger,
      );

  @override
  Tokens lerp(ThemeExtension<Tokens>? other, double t) {
    if (other is! Tokens) return this;
    return Tokens(
      bg: Color.lerp(bg, other.bg, t)!,
      fg: Color.lerp(fg, other.fg, t)!,
      mut: Color.lerp(mut, other.mut, t)!,
      line: Color.lerp(line, other.line, t)!,
      soft: Color.lerp(soft, other.soft, t)!,
      soft2: Color.lerp(soft2, other.soft2, t)!,
      sheet: Color.lerp(sheet, other.sheet, t)!,
      scrim: Color.lerp(scrim, other.scrim, t)!,
      online: Color.lerp(online, other.online, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
    );
  }
}

/// Builds the Material theme from tokens. Flat, monochrome, no shadows.
ThemeData buildTheme(Brightness brightness, [Tokens? tokens]) {
  final t = tokens ?? (brightness == Brightness.dark ? Tokens.dark : Tokens.light);
  final scheme = ColorScheme(
    brightness: brightness,
    primary: t.fg,
    onPrimary: t.bg,
    secondary: t.fg,
    onSecondary: t.bg,
    error: t.danger,
    onError: Colors.white,
    surface: t.bg,
    onSurface: t.fg,
    surfaceContainerHighest: t.soft2,
    outline: t.line,
    outlineVariant: t.line,
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
  );
  final text = base.textTheme.apply(bodyColor: t.fg, displayColor: t.fg);
  return base.copyWith(
    scaffoldBackgroundColor: t.bg,
    canvasColor: t.bg,
    dividerColor: t.line,
    splashFactory: InkRipple.splashFactory,
    textTheme: text.copyWith(
      bodyMedium: text.bodyMedium?.copyWith(fontSize: 15, height: 1.4),
      bodyLarge: text.bodyLarge?.copyWith(fontSize: 16, height: 1.4),
    ),
    extensions: <ThemeExtension<dynamic>>[t],
    appBarTheme: AppBarTheme(
      backgroundColor: t.bg,
      foregroundColor: t.fg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(color: t.fg, fontSize: 16, fontWeight: FontWeight.w700),
    ),
    iconTheme: IconThemeData(color: t.fg),
    dividerTheme: DividerThemeData(color: t.line, thickness: 1, space: 1),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: t.sheet,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: t.sheet,
      modalBarrierColor: t.scrim,
      elevation: 0,
      modalElevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: t.line),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: t.fg,
      contentTextStyle: TextStyle(color: t.bg, fontWeight: FontWeight.w600, fontSize: 14),
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: t.fg, linearTrackColor: t.soft2, circularTrackColor: t.soft2),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? t.bg : t.mut),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? t.fg : t.soft2),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? t.fg : Colors.transparent),
      checkColor: WidgetStateProperty.all(t.bg),
      side: BorderSide(color: t.mut, width: 1.5),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? t.fg : t.mut),
    ),
    textSelectionTheme: TextSelectionThemeData(cursorColor: t.fg, selectionHandleColor: t.fg, selectionColor: t.soft2),
  );
}
