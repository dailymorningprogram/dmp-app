import 'package:flutter/material.dart';

import 'package:dmp/core/api.dart';
import 'package:dmp/screens/feedback.dart';
import 'package:dmp/main.dart';
import 'package:dmp/core/privacy_text.dart';
import 'package:dmp/core/settings.dart';
import 'package:dmp/ui/ui.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final Future<Map<String, dynamic>> _health = Api.health();

  Widget _link(String label, IconData icon, VoidCallback onTap) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 50),
        child: Row(children: [
          Icon(icon, color: titleInk, size: 22),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 15))),
          Text('›', style: TextStyle(color: muted, fontSize: 20)),
        ]),
      ),
    );
  }

  // A small rounded choice button.
  Widget _chip(String label, bool selected, VoidCallback onTap, {IconData? icon}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? navy : surface,
          border: Border.all(color: selected ? navy : border),
          borderRadius: BorderRadius.circular(19),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 16, color: selected ? Colors.white : ink), const SizedBox(width: 5)],
          Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: selected ? Colors.white : ink)),
        ]),
      ),
    );
  }

  Widget _title(String s) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(s, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)));

  // A small picture of the theme: page colour, a lighter card, the button colour and the highlight dot.
  Widget _themeTile(int i, bool selected, int md) {
    final c = themeChoices[i];
    return GestureDetector(
      onTap: () => applyLook(i, md),
      child: Column(children: [
        Container(
          width: 64,
          height: 72,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: c.soft,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? ink : c.primary.withOpacity(0.25), width: selected ? 2.5 : 1),
          ),
          child: Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(color: c.softer, borderRadius: BorderRadius.circular(11)),
            child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Row(children: [
                Container(width: 22, height: 5, decoration: BoxDecoration(color: c.primary, borderRadius: BorderRadius.circular(3))),
                const Spacer(),
                Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: c.accent)),
              ]),
              Container(height: 4, decoration: BoxDecoration(color: c.primary.withOpacity(0.25), borderRadius: BorderRadius.circular(2))),
              Container(
                height: 16,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: c.primary, borderRadius: BorderRadius.circular(8)),
                child: selected ? const Icon(Icons.check, size: 12, color: Colors.white) : null,
              ),
            ]),
          ),
        ),
        const SizedBox(height: 3),
        Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: selected ? ink : muted, fontWeight: selected ? FontWeight.w700 : FontWeight.w400)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canReceive = isStaff || managedPrograms.isNotEmpty;
    return DmpPage(
      back: 'Profile',
      title: 'Settings',
      children: [
        card(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _title('Text size'),
            ValueListenableBuilder<int>(
              valueListenable: fontStep,
              builder: (c, step, _) {
                void set(int v) {
                  final n = v.clamp(0, fontNames.length - 1).toInt();
                  fontStep.value = n;
                  saveSetting('font', n);
                }

                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    IconButton(
                      tooltip: 'Smaller text',
                      style: IconButton.styleFrom(backgroundColor: surface, side: BorderSide(color: border)),
                      onPressed: step > 0 ? () => set(step - 1) : null,
                      icon: const Icon(Icons.remove, size: 20),
                    ),
                    Expanded(
                      child: Slider(
                        min: 0,
                        max: (fontNames.length - 1).toDouble(),
                        divisions: fontNames.length - 1,
                        value: step.toDouble(),
                        label: fontNames[step],
                        activeColor: titleInk,
                        onChanged: (v) => set(v.round()),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Larger text',
                      style: IconButton.styleFrom(backgroundColor: surface, side: BorderSide(color: border)),
                      onPressed: step < fontNames.length - 1 ? () => set(step + 1) : null,
                      icon: const Icon(Icons.add, size: 20),
                    ),
                  ]),
                  Text('${fontNames[step]} · Hare Krishna! This is how the text will look.', style: const TextStyle(fontSize: 15)),
                ]);
              },
            ),
          ]),
        ),
        const SizedBox(height: 12),
        card(
          child: ValueListenableBuilder<int>(
            valueListenable: themeIndex,
            builder: (c, th, _) => ValueListenableBuilder<int>(
              valueListenable: modeIndex,
              builder: (c2, md, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _title('Colour theme'),
                for (var rowStart = 0; rowStart < themeChoices.length; rowStart += 4)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(children: [
                      for (var i = rowStart; i < rowStart + 4 && i < themeChoices.length; i++)
                        Expanded(child: _themeTile(i, i == th, md)),
                    ]),
                  ),
                const SizedBox(height: 4),
                Text(themeChoices[th].name, style: TextStyle(color: muted, fontSize: 13)),
                const SizedBox(height: 10),
                _title('Appearance'),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  _chip('Light', md == 0, () => applyLook(th, 0), icon: Icons.light_mode_outlined),
                  _chip('Dark', md == 1, () => applyLook(th, 1), icon: Icons.dark_mode_outlined),
                  _chip('Warm', md == 2, () => applyLook(th, 2), icon: Icons.wb_twilight),
                ]),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 12),
        card(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _title('Time zone'),
            Text('Used for "Good morning / afternoon / evening" and today\'s date. Class times are always shown in India time (IST).', style: TextStyle(color: muted, fontSize: 13)),
            const SizedBox(height: 8),
            ValueListenableBuilder<int>(
              valueListenable: tzMinutes,
              builder: (c, v, _) => DropdownButtonFormField<int>(
                isExpanded: true,
                value: timezones.any((z) => z[1] == v) ? v : 330,
                items: [for (final z in timezones) DropdownMenuItem(value: z[1] as int, child: Text(z[0] as String, overflow: TextOverflow.ellipsis))],
                onChanged: (x) {
                  tzMinutes.value = x ?? 330;
                  saveSetting('tz', x ?? 330);
                },
              ),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        card(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(children: [
            _link('Send a message (issue, feedback, idea)', Icons.mail_outline, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FeedbackForm()))),
            Divider(height: 1, color: hairline),
            _link('My messages', Icons.done_all, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FeedbackList(inbox: false)))),
            if (canReceive) Divider(height: 1, color: hairline),
            if (canReceive) _link('Messages received', Icons.inbox_outlined, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FeedbackList(inbox: true)))),
            Divider(height: 1, color: hairline),
            _link('Privacy policy', Icons.privacy_tip_outlined, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PrivacyScreen()))),
          ]),
        ),
        const SizedBox(height: 16),
        Center(child: Text('Daily Morning Program\nVersion $appVersion (build $buildNumber)', textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 13))),
        FutureBuilder<Map<String, dynamic>>(
          future: _health,
          builder: (c, s) {
            final v = s.data == null ? null : s.data!['version'];
            final text = s.connectionState != ConnectionState.done ? 'Checking server…' : v != null ? 'Server version: $v' : 'Server version: old or not reachable';
            return Padding(padding: const EdgeInsets.only(top: 4), child: Center(child: Text(text, style: TextStyle(color: muted, fontSize: 12.5))));
          },
        ),
      ],
    );
  }
}

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return DmpPage(
      back: 'Settings',
      title: 'Privacy policy',
      children: [
        for (final s in privacyPolicy) ...[
          Text(s[0], style: heading(18)),
          const SizedBox(height: 4),
          LinkText(s[1], style: TextStyle(fontSize: 14, height: 1.5, color: ink)),
          const SizedBox(height: 14),
        ],
      ],
    );
  }
}
