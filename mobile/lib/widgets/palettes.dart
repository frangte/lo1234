import 'package:flutter/material.dart';

import 'tokens.dart';

/// Background palettes (Cài đặt → Màu nền). Same values as web/src/palettes.css.
class Palette {
  final String id;
  final String name;
  final Tokens light;
  final Tokens dark;
  const Palette(this.id, this.name, this.light, this.dark);
}

const defaultPalette = 'bot-mi';

const palettes = <Palette>[
  Palette('bot-mi', 'Bột mì', Tokens(bg: Color(0xFFF6F1E8), fg: Color(0xFF1E1A15), mut: Color(0xFF7C7368), line: Color(0x211E1A15), soft: Color(0xFFEDE6DA), soft2: Color(0xFFE3DACC), sheet: Color(0xFFFBF8F2), scrim: Color(0x73000000), online: Tokens.onlineGreen, danger: Tokens.dangerRed), Tokens(bg: Color(0xFF1A1714), fg: Color(0xFFF3EDE4), mut: Color(0xFF9A9084), line: Color(0x24F3EDE4), soft: Color(0xFF25211C), soft2: Color(0xFF312B25), sheet: Color(0xFF211D19), scrim: Color(0xA6000000), online: Tokens.onlineGreen, danger: Tokens.dangerRed)),
  Palette('suong-mai', 'Sương mai', Tokens(bg: Color(0xFFF1F4F7), fg: Color(0xFF141A21), mut: Color(0xFF6B7684), line: Color(0x1F141A21), soft: Color(0xFFE6EBF0), soft2: Color(0xFFDAE1E8), sheet: Color(0xFFF8FAFC), scrim: Color(0x73000000), online: Tokens.onlineGreen, danger: Tokens.dangerRed), Tokens(bg: Color(0xFF12161C), fg: Color(0xFFEEF2F6), mut: Color(0xFF8792A0), line: Color(0x24EEF2F6), soft: Color(0xFF1B2129), soft2: Color(0xFF252C36), sheet: Color(0xFF181D24), scrim: Color(0xA6000000), online: Tokens.onlineGreen, danger: Tokens.dangerRed)),
  Palette('matcha', 'Matcha sữa', Tokens(bg: Color(0xFFF0F3EC), fg: Color(0xFF1A2018), mut: Color(0xFF6F786A), line: Color(0x1F1A2018), soft: Color(0xFFE5EADF), soft2: Color(0xFFD9E0D2), sheet: Color(0xFFF8FAF5), scrim: Color(0x73000000), online: Tokens.onlineGreen, danger: Tokens.dangerRed), Tokens(bg: Color(0xFF141813), fg: Color(0xFFEEF2EA), mut: Color(0xFF8D9887), line: Color(0x24EEF2EA), soft: Color(0xFF1D221B), soft2: Color(0xFF283026), sheet: Color(0xFF1A1F19), scrim: Color(0xA6000000), online: Tokens.onlineGreen, danger: Tokens.dangerRed)),
  Palette('khoai-mon', 'Khoai môn', Tokens(bg: Color(0xFFF4F1F8), fg: Color(0xFF1D1924), mut: Color(0xFF777083), line: Color(0x1F1D1924), soft: Color(0xFFEAE5F1), soft2: Color(0xFFDFD8EA), sheet: Color(0xFFFAF8FC), scrim: Color(0x73000000), online: Tokens.onlineGreen, danger: Tokens.dangerRed), Tokens(bg: Color(0xFF17141C), fg: Color(0xFFF1EDF6), mut: Color(0xFF958DA2), line: Color(0x24F1EDF6), soft: Color(0xFF211D28), soft2: Color(0xFF2C2735), sheet: Color(0xFF1D1A23), scrim: Color(0xA6000000), online: Tokens.onlineGreen, danger: Tokens.dangerRed)),
  Palette('den-trang', 'Đen trắng', Tokens.light, Tokens.dark),
];

Palette paletteById(String id) => palettes.firstWhere((p) => p.id == id, orElse: () => palettes.first);
