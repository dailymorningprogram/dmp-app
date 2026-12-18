import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const appVersion = '1.0.0';
const buildNumber = String.fromEnvironment('BUILD_NUMBER', defaultValue: 'dev');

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
