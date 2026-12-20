import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:dmp/core/api.dart';
import 'package:dmp/core/i18n.dart';
import 'package:dmp/main.dart';
import 'package:dmp/screens/progress.dart';
import 'package:dmp/screens/sadhana_card.dart';
import 'package:dmp/ui/ui.dart';

// One person's attendance and sadhana in a program. For Program Managers, Caretakers, Admins and the Super Admin.
class PersonProgressScreen extends StatefulWidget {
  final int programId;
  final int userId;
  final String name;
  const PersonProgressScreen({super.key, required this.programId, required this.userId, required this.name});
  @override
  State<PersonProgressScreen> createState() => _PersonProgressScreenState();
}

class _PersonProgressScreenState extends State<PersonProgressScreen> {
  String period = '30';
  late Future<Map<String, dynamic>> data = Api.memberProgress(widget.programId, widget.userId, period);

  void reload() => setState(() => data = Api.memberProgress(widget.programId, widget.userId, period));

  Widget mini(String value, String label) {
    return Expanded(
      child: Column(children: [
        FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
        const SizedBox(height: 2),
        Text(label, textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 12)),
      ]),
    );
  }

  String _t(dynamic m) => m == null ? '–' : clock12((m as num).toInt());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.name, overflow: TextOverflow.ellipsis), backgroundColor: ground),
      body: FutureBuilder<Map<String, dynamic>>(
        future: data,
        builder: (c, s) {
          return ListView(padding: const EdgeInsets.all(20), children: [
            DropdownButtonFormField<String>(
              isExpanded: true,
              value: period,
              decoration: InputDecoration(labelText: t('Period')),
              items: [for (final p in periods) DropdownMenuItem<String>(value: p[0], child: Text(t(p[1])))],
              onChanged: (v) {
                if (v == null) return;
                period = v;
                reload();
              },
            ),
            const SizedBox(height: 12),
            if (s.connectionState != ConnectionState.done) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
            else if (s.hasError) ErrorCard(s.error.toString(), onRetry: reload)
            else ..._body(s.data!),
          ]);
        },
      ),
    );
  }

  List<Widget> _body(Map<String, dynamic> d) {
    final a = (d['attendance'] as Map).cast<String, dynamic>();
    final z = (d['sadhana'] as Map).cast<String, dynamic>();
    final recent = (z['recent'] as List).cast<Map<String, dynamic>>();
    final phone = (d['person'] as Map)['phone']?.toString();
    return [
      card(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t('Attendance'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
          const SizedBox(height: 10),
          Row(children: [
            mini(hm(a['minutes'] as num), t('Time attended')),
            mini('${a['days']} / ${a['span']}', t('Days attended')),
            mini(a['avg_join'] == null ? '–' : clock12Text(a['avg_join'].toString()), t('Average joining time')),
            mini(a['avg_leave'] == null ? '–' : clock12Text(a['avg_leave'].toString()), t('Average leaving time')),
          ]),
        ]),
      ),
      const SizedBox(height: 10),
      card(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t('Sadhana'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
          const SizedBox(height: 10),
          if ((z['days_filled'] as num) == 0)
            Text(t('No sadhana cards filled in this period.'), style: TextStyle(color: muted))
          else ...[
            Row(children: [
              mini('${z['total']}', t('Sadhana points')),
              mini('${z['days_filled']}', t('days filled')),
              mini('${z['avg_points']}', t('Average points a day')),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              mini(clock12Text(z['avg_wake']?.toString()), t('Average wake-up')),
              mini(clock12Text(z['avg_sleep']?.toString()), t('Average sleep time')),
              mini('${z['avg_rounds']}', t('Average rounds')),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              mini('${z['avg_book']} min', t('Average reading')),
              mini('${z['avg_lecture']} min', t('Average hearing')),
              mini('${z['avg_rest']} min', t('Average day rest')),
            ]),
          ],
        ]),
      ),
      if (recent.isNotEmpty) ...[
        const SizedBox(height: 10),
        card(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('Recent cards'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
            const SizedBox(height: 6),
            for (final r in recent)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(r['day'].toString(), style: const TextStyle(fontWeight: FontWeight.w700))),
                    Text('${signed((r['points'] as num))} ${t('pts')}', style: TextStyle(fontWeight: FontWeight.w700, color: (r['points'] as num) < 0 ? const Color(0xFFC0392B) : titleInk)),
                  ]),
                  Text(
                    '${t('Wake')} ${_t(r['wake_min'])} · ${t('Sleep')} ${_t(r['sleep_min'])} · ${r['rounds']}/${r['committed']} ${t('rounds')} · ${t('Read')} ${r['book_min']}m · ${t('Heard')} ${r['lecture_min']}m',
                    style: TextStyle(color: muted, fontSize: 12.5),
                  ),
                ]),
              ),
          ]),
        ),
      ],
      if (phone != null) ...[
        const SizedBox(height: 12),
        SizedBox(
          height: 46,
          child: FilledButton.icon(
            onPressed: () => launchUrl(Uri.parse('tel:+$phone')),
            icon: const Icon(Icons.call),
            label: Text(t('Call')),
          ),
        ),
      ],
    ];
  }
}
