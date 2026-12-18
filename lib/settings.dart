import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

const appVersion = '1.0.0';
const buildNumber = String.fromEnvironment('BUILD_NUMBER', defaultValue: 'dev');

// ---------- Colour themes and light / dark / warm modes ----------
class Pal {
  final Color navy; // fills that carry white text (buttons, banners)
  final Color accent; // marigold-style highlight
  final Color ground; // page background
  final Color surface; // cards
  final Color ink; // main text
  final Color muted; // quiet text
  final Color border;
  final Color hair; // thin divider lines
  final Color cream; // soft highlight
  final Color title; // headings and links
  final bool dark;
  const Pal(this.navy, this.accent, this.ground, this.surface, this.ink, this.muted, this.border, this.hair, this.cream, this.title, this.dark);
}

class ThemeChoice {
  final String name;
  final Color primary;
  final Color accent;
  const ThemeChoice(this.name, this.primary, this.accent);
}

const themeChoices = <ThemeChoice>[
  ThemeChoice('Saffron', Color(0xFF1F2A5C), Color(0xFFF2B23A)),
  ThemeChoice('Forest', Color(0xFF1E5B3A), Color(0xFFE0A526)),
  ThemeChoice('Maroon', Color(0xFF7A1F2B), Color(0xFFF0B84A)),
  ThemeChoice('Ocean', Color(0xFF0E5870), Color(0xFFF28C4B)),
  ThemeChoice('Plum', Color(0xFF4F2A6E), Color(0xFFF0C14B)),
];
const modeNames = ['Light', 'Dark', 'Warm'];

final ValueNotifier<int> themeIndex = ValueNotifier<int>(0);
final ValueNotifier<int> modeIndex = ValueNotifier<int>(0);

Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t) ?? a;

Pal buildPal(int theme, int mode) {
  final c = themeChoices[theme.clamp(0, themeChoices.length - 1).toInt()];
  if (mode == 1) {
    return Pal(_mix(c.primary, Colors.white, 0.16), c.accent, const Color(0xFF12141C), const Color(0xFF1E2130), const Color(0xFFECECF4),
        const Color(0xFFA9ADC0), const Color(0xFF3B3F55), const Color(0xFF2A2D40), const Color(0xFF2B2E45), _mix(c.primary, Colors.white, 0.78), true);
  }
  if (mode == 2) {
    return Pal(c.primary, c.accent, const Color(0xFFF6E9CF), const Color(0xFFFFF7E6), const Color(0xFF2B2118), const Color(0xFF6B5A45),
        const Color(0xFFCDB98F), const Color(0xFFE8D8B5), const Color(0xFFF3D9A0), c.primary, false);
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
const _monthNames = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

// e.g. "Friday, 18 December 2026" in the person's chosen time zone.
String todayLabel() {
  final n = nowIn(tzMinutes.value);
  return '${_dayNames[n.weekday - 1]}, ${n.day} ${_monthNames[n.month - 1]} ${n.year}';
}
