import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

const appVersion = '1.0.0';
const buildNumber = String.fromEnvironment('BUILD_NUMBER', defaultValue: 'dev');

// ---------- Colour themes and light / dark / warm modes ----------
class Pal {
  final Color navy; // PRIMARY: fills that carry white text (buttons, banners), headings, links
  final Color accent; // SECONDARY: highlight (selected tab square, highlighted buttons, badges)
  final Color ground; // PAGE: page background
  final Color surface; // CARD: cards, text boxes, dialogs
  final Color ink; // main text
  final Color muted; // quiet text
  final Color border;
  final Color hair; // thin divider lines
  final Color cream; // soft highlight
  final Color title; // headings and links
  final bool dark;
  const Pal(this.navy, this.accent, this.ground, this.surface, this.ink, this.muted, this.border, this.hair, this.cream, this.title, this.dark);
}

// A theme has four colours: Primary and Secondary (buttons, headings, highlights) and two soft ones:
// Page (app background) and Cards (boxes).
class ThemeChoice {
  final String name;
  final Color primary;
  final Color accent;
  final Color soft; // page background in Light mode (very light tint of a contrasting hue)
  final Color softer; // cards and text boxes in Light mode (slightly deeper shade of the same hue)
  const ThemeChoice(this.name, this.primary, this.accent, this.soft, this.softer);
}

// Set to false to go back to the earlier plain backgrounds (the two strong colours of every theme are unchanged).
const tintedBackgrounds = true;

const themeChoices = <ThemeChoice>[
  ThemeChoice('Electric Blue', Color(0xFF0A55E8), Color(0xFFFFD60A), Color(0xFFFFFBEC), Color(0xFFFFF0C2)),
  ThemeChoice('Fresh Green', Color(0xFF00743F), Color(0xFFFFD43B), Color(0xFFFFF3F6), Color(0xFFFFDDE6)),
  ThemeChoice('Ruby Red', Color(0xFFD0021B), Color(0xFFFFC93C), Color(0xFFF0F8FF), Color(0xFFD8ECFF)),
  ThemeChoice('Sunset Orange', Color(0xFFBC3F00), Color(0xFFFFD93D), Color(0xFFF7F2FF), Color(0xFFE6DAFF)),
  ThemeChoice('Vivid Purple', Color(0xFF7B2CF5), Color(0xFFFFE14D), Color(0xFFF0FFF7), Color(0xFFD3F7E4)),
  ThemeChoice('Saffron', Color(0xFFA94E00), Color(0xFF8FE0FF), Color(0xFFEEF6FF), Color(0xFFD6E8FF)),
  ThemeChoice('Teal Wave', Color(0xFF00707D), Color(0xFFFFB199), Color(0xFFFFF5EE), Color(0xFFFFE0CC)),
  ThemeChoice('Hot Pink', Color(0xFFD1006B), Color(0xFFFFD23F), Color(0xFFF2FFF1), Color(0xFFD9F6D4)),
];
const modeNames = ['Light', 'Dark', 'Warm'];

final ValueNotifier<int> themeIndex = ValueNotifier<int>(0);
final ValueNotifier<int> modeIndex = ValueNotifier<int>(0);

Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t) ?? a;

Pal buildPal(int theme, int mode) {
  final c = themeChoices[theme.clamp(0, themeChoices.length - 1).toInt()];
  if (mode == 1) {
    // Dark mode: very dark shades of the theme's Primary, so each theme keeps its own character.
    final dk = Color(0xFF0B0C12);
    return Pal(_mix(c.primary, Colors.white, 0.16), c.accent, _mix(c.primary, dk, 0.93), _mix(c.primary, dk, 0.87), const Color(0xFFECECF4),
        const Color(0xFFA9ADC0), _mix(c.primary, dk, 0.70), _mix(c.primary, dk, 0.78), _mix(c.accent, dk, 0.82), _mix(c.primary, Colors.white, 0.78), true);
  }
  if (mode == 2) {
    return Pal(c.primary, c.accent, const Color(0xFFF6E9CF), const Color(0xFFFFF7E6), const Color(0xFF2B2118), const Color(0xFF6B5A45),
        const Color(0xFFCDB98F), const Color(0xFFE8D8B5), const Color(0xFFF3D9A0), c.primary, false);
  }
  if (tintedBackgrounds) {
    return Pal(c.primary, c.accent, c.soft, c.softer, const Color(0xFF1B1D29), const Color(0xFF565A6E),
        _mix(c.primary, Colors.white, 0.72), _mix(c.softer, Colors.black, 0.25), _mix(c.accent, Colors.white, 0.40), c.primary, false);
  }
  return Pal(c.primary, c.accent, const Color(0xFFF7F5EF), Colors.white, const Color(0xFF1B1D29), const Color(0xFF565A6E),
      const Color(0xFFC9C5B8), const Color(0xFFECE9E0), const Color(0xFFFCEFD2), c.primary, false);
}

final ValueNotifier<Pal> palNotifier = ValueNotifier<Pal>(buildPal(0, 0));
Pal get pal => palNotifier.value;

void _rebuildAll(Element e) {
  e.markNeedsBuild();
  e.visitChildren(_rebuildAll);
}

// Changes the colours and repaints every screen that is already open.
void applyLook(int theme, int mode) {
  themeIndex.value = theme;
  modeIndex.value = mode;
  palNotifier.value = buildPal(theme, mode);
  saveSetting('theme', theme);
  saveSetting('mode', mode);
  final root = WidgetsBinding.instance.rootElement;
  if (root != null) {
    WidgetsBinding.instance.addPostFrameCallback((_) => root.visitChildren(_rebuildAll));
  }
}

// Text size: five steps, kept on the phone.
const fontNames = ['Small', 'Default', 'Large', 'Larger', 'Largest'];
const fontFactors = [0.9, 1.0, 1.2, 1.4, 1.6];
final ValueNotifier<int> fontStep = ValueNotifier<int>(1);

// Time zone used for the greeting (minutes from GMT). India by default.
final ValueNotifier<int> tzMinutes = ValueNotifier<int>(330);
const timezones = <List<Object>>[
  ['GMT-8:00 (US Pacific)', -480],
  ['GMT-7:00 (US Mountain)', -420],
  ['GMT-6:00 (US Central)', -360],
  ['GMT-5:00 (US Eastern)', -300],
  ['GMT+0:00 (London)', 0],
  ['GMT+1:00 (Central Europe)', 60],
  ['GMT+2:00 (Africa / Eastern Europe)', 120],
  ['GMT+3:00 (Arabia / Moscow)', 180],
  ['GMT+4:00 (Gulf)', 240],
  ['GMT+5:00 (Pakistan)', 300],
  ['GMT+5:30 (India)', 330],
  ['GMT+5:45 (Nepal)', 345],
  ['GMT+6:00 (Bangladesh)', 360],
  ['GMT+7:00 (Thailand / Indonesia)', 420],
  ['GMT+8:00 (Singapore / Australia West)', 480],
  ['GMT+9:00 (Japan)', 540],
  ['GMT+10:00 (Australia East)', 600],
  ['GMT+12:00 (New Zealand)', 720],
];

Future<void> loadSettings() async {
  try {
    final p = await SharedPreferences.getInstance();
    fontStep.value = (p.getInt('font') ?? 1).clamp(0, 4).toInt();
    tzMinutes.value = p.getInt('tz') ?? 330;
    themeIndex.value = (p.getInt('theme') ?? 0).clamp(0, themeChoices.length - 1).toInt();
    modeIndex.value = (p.getInt('mode') ?? 0).clamp(0, 2).toInt();
    palNotifier.value = buildPal(themeIndex.value, modeIndex.value);
  } catch (e) {
    // defaults are fine
  }
}

Future<void> saveSetting(String key, int value) async {
  try {
    final p = await SharedPreferences.getInstance();
    await p.setInt(key, value);
  } catch (e) {
    // the setting still works until the app is closed
  }
}

DateTime nowIn(int minutes) => DateTime.now().toUtc().add(Duration(minutes: minutes));

String greeting() {
  final h = nowIn(tzMinutes.value).hour;
  if (h < 12) return 'Good morning';
  if (h < 17) return 'Good afternoon';
  return 'Good evening';
}

const _dayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

// e.g. "Friday, 18 Dec 2026" in the person's chosen time zone.
String todayLabel() {
  final n = nowIn(tzMinutes.value);
  return '${_dayNames[n.weekday - 1]}, ${n.day} ${_monthNames[n.month - 1]} ${n.year}';
}

// e.g. "Tue, 23 Dec" from "2026-12-23".
String dayShort(String ymd) {
  final d = DateTime.tryParse(ymd);
  if (d == null) return ymd;
  const w = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return '${w[d.weekday - 1]}, ${d.day} ${_monthNames[d.month - 1]}';
}
