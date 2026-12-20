import 'package:flutter/material.dart';

import 'package:dmp/core/api.dart';
import 'package:dmp/core/i18n.dart';
import 'package:dmp/main.dart';
import 'package:dmp/screens/programs.dart';
import 'package:dmp/ui/ui.dart';

// Program Manager: approve or decline people who asked to join.
class RequestsScreen extends StatefulWidget {
  final int programId;
  final String name;
  const RequestsScreen({super.key, required this.programId, required this.name});
  @override
  State<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends State<RequestsScreen> {
  late Future<Map<String, dynamic>> _future = Api.requests(widget.programId);

  Future<void> decide(int userId, String decision) async {
    try {
      if (decision == 'declined') {
        final reason = await askText(context, 'Decline request', 'Reason (optional)');
        if (reason == null) return;
        await Api.decideWithReason(widget.programId, userId, decision, reason);
      } else {
        await Api.decide(widget.programId, userId, decision);
      }
      setState(() => _future = Api.requests(widget.programId));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Join requests: ${widget.name}'), backgroundColor: ground),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) return Center(child: CircularProgressIndicator());
          if (s.hasError) return Center(child: Text('${s.error}'));
          final list = (s.data!['requests'] as List).cast<Map<String, dynamic>>();
          if (list.isEmpty) return Center(child: Text('No one is waiting for approval.', style: TextStyle(color: muted)));
          return ListView(padding: EdgeInsets.all(20), children: [
            for (final r in list)
              Container(
                margin: EdgeInsets.only(bottom: 10),
                padding: EdgeInsets.all(14),
                decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Avatar(userId: r['id'] as int, name: (r['legal_name'] ?? '').toString(), hasPhoto: r['has_photo'] == 1 || r['has_photo'] == true, size: 40),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text((r['legal_name'] ?? 'Unnamed').toString(), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      Text((r['city'] ?? '').toString(), style: TextStyle(color: muted)),
                    ]),
                  ),
                  TextButton(onPressed: () => decide(r['id'] as int, 'declined'), child: Text('Decline')),
                  FilledButton(onPressed: () => decide(r['id'] as int, 'approved'), child: Text('Approve')),
                ]),
              ),
          ]);
        },
      ),
    );
  }
}

class _Row {
  final time = TextEditingController();
  final segment = TextEditingController();
  final taker = TextEditingController();
  final email = TextEditingController();
  bool other = false;
  _Row([String t = '', String s = '', String k = '', String e = '']) {
    time.text = t;
    segment.text = s;
    taker.text = k;
    email.text = e;
  }
  void dispose() {
    time.dispose();
    segment.dispose();
    taker.dispose();
    email.dispose();
  }
}

// Program Manager: set the day's plan (time, segment, who takes it), or the default daily plan.
class ScheduleEditor extends StatefulWidget {
  final int programId;
  final String name;
  final bool template; // true: edit the default daily plan instead of one date
  const ScheduleEditor({super.key, required this.programId, required this.name, this.template = false});
  @override
  State<ScheduleEditor> createState() => _ScheduleEditorState();
}

class _ScheduleEditorState extends State<ScheduleEditor> {
  DateTime day = DateTime.now();
  List<_Row> rows = [];
  bool loading = true;
  bool saving = false;
  bool fromDefault = false;
  List<Map<String, dynamic>> teachers = [];

  @override
  void initState() {
    super.initState();
    Api.teachers().then((r) {
      if (mounted) setState(() => teachers = (r['teachers'] as List).cast<Map<String, dynamic>>());
    }).catchError((_) {});
    load();
  }

  String _selFor(_Row r) {
    final e = r.email.text.trim().toLowerCase();
    if (r.other) return '__other';
    if (e.isNotEmpty && teachers.any((x) => x['email'] == e)) return e;
    if (r.taker.text.trim().isNotEmpty || e.isNotEmpty) return '__other';
    return '';
  }

  Widget _takenBy(_Row r) {
    final sel = _selFor(r);
    return Column(children: [
      DropdownButtonFormField<String>(
        value: sel,
        isExpanded: true,
        decoration: InputDecoration(labelText: t('Taken by')),
        items: [
          DropdownMenuItem(value: '', child: Text('—', style: TextStyle(color: muted))),
          for (final x in teachers) DropdownMenuItem(value: x['email'].toString(), child: Text('${x['name']} · ${t(x['role'].toString())}', overflow: TextOverflow.ellipsis)),
          DropdownMenuItem(value: '__other', child: Text(t('Other (type a name)'))),
        ],
        onChanged: (v) => setState(() {
          if (v == null || v.isEmpty) {
            r.other = false;
            r.taker.clear();
            r.email.clear();
          } else if (v == '__other') {
            r.other = true;
            r.email.clear();
          } else {
            r.other = false;
            final x = teachers.firstWhere((e) => e['email'] == v);
            r.taker.text = x['name'].toString();
            r.email.text = v;
          }
        }),
      ),
      if (sel == '__other') Padding(padding: const EdgeInsets.only(top: 8), child: TextField(controller: r.taker, decoration: InputDecoration(labelText: t('Name of the speaker')))),
    ]);
  }

  @override
  void dispose() {
    for (final r in rows) {
      r.dispose();
    }
    super.dispose();
  }

  void msg(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  void fill(List<Map<String, dynamic>> items) {
    for (final r in rows) {
      r.dispose();
    }
    rows = [for (final i in items) _Row(i['start_time'].toString().replaceFirst(RegExp(r'^0'), '0'), i['segment'].toString(), (i['taker'] ?? '').toString(), (i['taker_email'] ?? '').toString())];
    if (rows.isEmpty) rows.add(_Row());
  }

  Future<void> load() async {
    setState(() => loading = true);
    try {
      if (widget.template) {
        final res = await Api.template(widget.programId);
        fill((res['items'] as List).cast<Map<String, dynamic>>());
        fromDefault = false;
      } else {
        final d = ymd(day);
        final res = await Api.schedule(widget.programId, d, d);
        final items = (res['items'] as List).cast<Map<String, dynamic>>();
        fill(items);
        fromDefault = items.isNotEmpty && items.every((i) => i['from_template'] == true);
      }
    } catch (e) {
      msg('$e');
    }
    if (mounted) setState(() => loading = false);
  }

  Future<DateTime?> askDay(DateTime initial) => showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: DateTime.now().subtract(const Duration(days: 365)),
        lastDate: DateTime.now().add(const Duration(days: 365)),
      );

  Future<void> pickDay() async {
    final d = await askDay(day);
    if (d != null) {
      day = d;
      load();
    }
  }

  // Loads another day's plan into the boxes below, ready to change names and times. Nothing is saved yet.
  Future<void> copyFromDay() async {
    final d = await askDay(day);
    if (d == null) return;
    try {
      final res = await Api.schedule(widget.programId, ymd(d), ymd(d));
      final items = (res['items'] as List).cast<Map<String, dynamic>>();
      if (items.isEmpty) return msg('There is no plan on ${ymd(d)} to copy.');
      setState(() {
        fill(items);
        fromDefault = false;
      });
      msg('Copied from ${ymd(d)}. Change what you need, then press Save.');
    } catch (e) {
      msg('$e');
    }
  }

  Future<void> useDefault() async {
    try {
      final res = await Api.template(widget.programId);
      final dow = day.weekday % 7; // 0 = Sunday, as on the server
      final items = (res['items'] as List).cast<Map<String, dynamic>>().where((i) => i['days'] == null || (i['days'] as List).isEmpty || (i['days'] as List).contains(dow)).toList();
      if (items.isEmpty) return msg('No default plan has been set yet. Use "Default daily plan" on the program page.');
      setState(() {
        fill(items);
        fromDefault = false;
      });
    } catch (e) {
      msg('$e');
    }
  }

  List<Map<String, dynamic>>? collect() {
    final items = <Map<String, dynamic>>[];
    for (final r in rows) {
      final t = r.time.text.trim();
      final s = r.segment.text.trim();
      if (t.isEmpty && s.isEmpty) continue;
      if (!RegExp(r'^\d{1,2}:\d{2}$').hasMatch(t) || s.isEmpty) {
        msg('Each line needs a time like 05:00 and a segment name.');
        return null;
      }
      items.add({'start_time': t.length == 4 ? '0$t' : t, 'segment': s, 'taker': r.taker.text.trim(), 'taker_email': r.email.text.trim()});
    }
    return items;
  }

  Future<void> save() async {
    final items = collect();
    if (items == null) return;
    setState(() => saving = true);
    try {
      if (widget.template) {
        await Api.saveTemplate(widget.programId, items);
        msg('Default daily plan saved. It shows on every day that has no plan of its own.');
      } else {
        await Api.saveSchedule(widget.programId, ymd(day), items);
        fromDefault = false;
        msg('Schedule saved for ${ymd(day)}.');
      }
    } catch (e) {
      msg('$e');
    }
    if (mounted) setState(() => saving = false);
  }

  Future<void> copyToOthers() async {
    final items = collect();
    if (items == null || items.isEmpty) return msg('Add at least one segment first.');
    final range = await showDateRangePicker(
      context: context,
      helpText: 'Copy this plan to these days',
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (range == null || !mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text('Copy this plan to ${ymd(range.start)} – ${ymd(range.end)}? Any plan already on those days will be replaced.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Copy')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final r = await Api.copySchedule(widget.programId, ymd(range.start), ymd(range.end), items);
      msg('Copied to ${r['days']} days. You can open any of them to change names or timings.');
    } catch (e) {
      msg('$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.template ? 'Default daily plan' : 'Schedule: ${widget.name}', style: const TextStyle(fontSize: 18)), backgroundColor: ground),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(20), children: [
              if (widget.template)
                Text('This plan is shown every day for ${widget.name} unless you set a plan for a particular day. You only change a day when something is different, such as the speaker.',
                    style: TextStyle(color: muted, fontSize: 14, height: 1.4))
              else ...[
                InkWell(
                  onTap: pickDay,
                  child: InputDecorator(
                    decoration: const InputDecoration(labelText: 'Date'),
                    child: Text(ymd(day)),
                  ),
                ),
                const SizedBox(height: 8),
                Row(children: [
                  for (final b in [[t('Copy from'), copyFromDay], [t('Use default plan'), useDefault], [t('Copy to'), copyToOthers]])
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: b[0] == t('Copy to') ? 0 : 6),
                        child: SizedBox(
                          height: 40,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
                            onPressed: b[1] as VoidCallback,
                            child: FittedBox(fit: BoxFit.scaleDown, child: Text(b[0] as String, maxLines: 1, style: const TextStyle(fontSize: 14))),
                          ),
                        ),
                      ),
                    ),
                ]),
                if (fromDefault)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('Showing the default plan. Change anything and press Save to keep it for this day.', style: TextStyle(color: muted, fontSize: 13)),
                  ),
              ],
              const SizedBox(height: 14),
              for (var i = 0; i < rows.length; i++)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(12)),
                  child: Column(children: [
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(width: 78, child: TextField(controller: rows[i].time, keyboardType: TextInputType.datetime, decoration: const InputDecoration(labelText: 'Time', hintText: '05:00'))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: rows[i].segment, decoration: const InputDecoration(labelText: 'Segment'))),
                      IconButton(
                        onPressed: () => setState(() {
                          rows.removeAt(i).dispose();
                        }),
                        icon: const Icon(Icons.close),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    _takenBy(rows[i]),
                  ]),
                ),
              TextButton.icon(onPressed: () => setState(() => rows.add(_Row())), icon: const Icon(Icons.add), label: const Text('Add a segment')),
              const SizedBox(height: 10),
              SizedBox(
                height: 50,
                child: FilledButton(
                  
                  onPressed: saving ? null : save,
                  child: Text(saving ? 'Saving…' : widget.template ? 'Save default plan' : 'Save schedule', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                ),
              ),
            ]),
    );
  }
}

// Super Admin: add or remove the sample learners used for testing.
class SampleDataScreen extends StatefulWidget {
  const SampleDataScreen({super.key});
  @override
  State<SampleDataScreen> createState() => _SampleDataScreenState();
}

class _SampleDataScreenState extends State<SampleDataScreen> {
  bool busy = false;
  String note = '';

  Future<void> run(Future<Map<String, dynamic>> Function() f, String Function(Map<String, dynamic>) done) async {
    setState(() {
      busy = true;
      note = '';
    });
    try {
      final r = await f();
      note = done(r);
    } catch (e) {
      note = '$e';
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return DmpPage(
      back: 'Manage',
      title: 'Sample data',
      children: [
        Text(
            'Adds 40 made-up learners (30 from India, 10 from other countries) with photos, full profiles, birthdays and anniversaries (some today and in the next 7 days), different program memberships, 60 days of attendance, and a schedule from last week to 15 days ahead. Your real learners and your own schedules are never touched. "Remove" deletes only the made-up data. Pressing "Add" again replaces the sample data with a fresh set.',
            style: TextStyle(color: muted, fontSize: 14, height: 1.4)),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: busy ? null : () => run(Api.addSampleData, (r) => 'Done. ${r['total']} sample learners, ${r['plan_days']} schedule days, ${r['attendance']} attendance records, ${r['birthdays']} birthdays and ${r['anniversaries']} anniversaries are in place. Your testers found: ${r['testers_found'] ?? 0}${(r['testers_waiting'] as List?)?.isNotEmpty == true ? ', waiting to sign in: ${(r['testers_waiting'] as List).join(', ')}' : ''}. Restart the app to see everything; pull down on Sadhana or Leaderboard to refresh.'),
          child: const Text('Add sample data'),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: busy ? null : () => run(Api.removeSampleData, (r) => 'Removed ${r['removed']} sample learners with their attendance and sample schedules.'),
          child: const Text('Remove all sample data'),
        ),
        const SizedBox(height: 14),
        if (busy) LinearProgressIndicator(),
        if (note.isNotEmpty) Text(note, style: const TextStyle(fontSize: 15)),
      ],
    );
  }
}

// Super Admin: choose the guest teachers (Preachers) by email.
class PreachersScreen extends StatefulWidget {
  const PreachersScreen({super.key});
  @override
  State<PreachersScreen> createState() => _PreachersScreenState();
}

class _PreachersScreenState extends State<PreachersScreen> {
  final email = TextEditingController();
  final name = TextEditingController();
  final phone = TextEditingController();
  final program = TextEditingController();
  String gender = '';
  late Future<Map<String, dynamic>> _future = Api.preachers();

  @override
  void dispose() {
    email.dispose();
    name.dispose();
    phone.dispose();
    program.dispose();
    super.dispose();
  }

  Future<void> add() async {
    try {
      await Api.addPreacher(email.text.trim(), name.text.trim(), phone: phone.text.trim(), gender: gender, program: program.text.trim());
      email.clear();
      name.clear();
      phone.clear();
      program.clear();
      gender = '';
      if (mounted) toast(context, t('Added'));
      setState(() => _future = Api.preachers());
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return DmpPage(
      back: t('Manage'),
      title: t('Guest teachers'),
      children: [
        Text(
            'Add a new Preacher here first. Then you can choose them in "Taken by" when you set a schedule. People who already use the app (Admins, Program Managers) are in that list already, and if the email belongs to an app user, the missing details are taken from their profile. A Preacher signs in with this email, sees only their own classes, and joins the class they are scheduled for.',
            style: TextStyle(color: muted, fontSize: 14, height: 1.4)),
        SizedBox(height: 12),
        TextField(controller: name, decoration: InputDecoration(labelText: 'Name')),
        SizedBox(height: 8),
        TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(labelText: 'Email (the one they sign in with)')),
        SizedBox(height: 8),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: t('Phone number (with country code)'))),
        SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: gender,
          decoration: InputDecoration(labelText: t('Gender')),
          items: [
            DropdownMenuItem(value: '', child: Text('—')),
            DropdownMenuItem(value: 'Male', child: Text(t('Male'))),
            DropdownMenuItem(value: 'Female', child: Text(t('Female'))),
          ],
          onChanged: (v) => setState(() => gender = v ?? ''),
        ),
        SizedBox(height: 8),
        TextField(controller: program, decoration: InputDecoration(labelText: t('Program name'))),
        SizedBox(height: 8),
        FilledButton(onPressed: add, child: Text(t('Add'))),
        SizedBox(height: 16),
        FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) return LinearProgressIndicator();
            if (s.hasError) return Text('${s.error}');
            final list = (s.data!['preachers'] as List).cast<Map<String, dynamic>>();
            if (list.isEmpty) return Text('No preachers added yet.', style: TextStyle(color: muted));
            return Column(children: [
              for (final p in list)
                Container(
                  margin: EdgeInsets.only(bottom: 8),
                  padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text((p['name'] ?? p['email']).toString(), style: TextStyle(fontWeight: FontWeight.w700)),
                        Text([p['email'], p['phone'], p['program']].where((e) => (e ?? '').toString().isNotEmpty).join(' · '), style: TextStyle(color: muted, fontSize: 13)),
                      ]),
                    ),
                    IconButton(
                      icon: Icon(Icons.delete_outline, color: muted),
                      onPressed: () async {
                        try {
                          await Api.removePreacher(p['email'].toString());
                          setState(() => _future = Api.preachers());
                        } catch (e) {
                          if (mounted) toast(context, '$e');
                        }
                      },
                    ),
                  ]),
                ),
            ]);
          },
        ),
      ],
    );
  }
}
