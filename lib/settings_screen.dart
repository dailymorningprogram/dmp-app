import 'package:flutter/material.dart';

import 'feedback.dart';
import 'main.dart';
import 'privacy_text.dart';
import 'settings.dart';
import 'ui.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Widget _link(String label, IconData icon, VoidCallback onTap) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 50),
        child: Row(children: [
          Icon(icon, color: navy, size: 22),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 15))),
          const Text('›', style: TextStyle(color: muted, fontSize: 20)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canReceive = isSuperAdmin || managedPrograms.isNotEmpty;
    return DmpPage(
      back: 'Profile',
      title: 'Settings',
      children: [
        card(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Text size', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            ValueListenableBuilder<int>(
              valueListenable: fontStep,
              builder: (c, step, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Slider(
                  min: 0,
                  max: 4,
                  divisions: 4,
                  value: step.toDouble(),
                  label: fontNames[step],
                  activeColor: navy,
                  onChanged: (v) {
                    fontStep.value = v.round();
                    saveSetting('font', v.round());
                  },
                ),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (var i = 0; i < fontNames.length; i++)
                    Pill(fontNames[i], i == step, () {
                      fontStep.value = i;
                      saveSetting('font', i);
                    }),
                ]),
                const SizedBox(height: 10),
                const Text('Hare Krishna! This is how the text will look.', style: TextStyle(fontSize: 15)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        card(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Time zone', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const Text('Used for "Good morning / afternoon / evening". Class times are always shown in India time (IST).', style: TextStyle(color: muted, fontSize: 13)),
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
            const Divider(height: 1),
            _link('My messages', Icons.done_all, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FeedbackList(inbox: false)))),
            if (canReceive) const Divider(height: 1),
            if (canReceive) _link('Messages received', Icons.inbox_outlined, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FeedbackList(inbox: true)))),
          ]),
        ),
        const SizedBox(height: 12),
        card(
          color: cream,
          child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('My progress', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            SizedBox(height: 4),
            Text('Points, badges and long-term standing based on your attendance and steady practice will appear here. Colour themes and dark mode are also coming.',
                style: TextStyle(fontSize: 14, height: 1.4)),
          ]),
        ),
        const SizedBox(height: 12),
        card(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(children: [
            _link('Privacy policy', Icons.privacy_tip_outlined, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PrivacyScreen()))),
          ]),
        ),
        const SizedBox(height: 16),
        const Center(child: Text('Daily Morning Program\nVersion $appVersion (build $buildNumber)', textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 13))),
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
          Text(s[1], style: const TextStyle(fontSize: 14, height: 1.5)),
          const SizedBox(height: 14),
        ],
      ],
    );
  }
}
