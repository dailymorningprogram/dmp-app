import 'package:flutter/material.dart';

import 'api.dart';
import 'i18n.dart';
import 'main.dart';
import 'ui.dart';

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
      await Api.decide(widget.programId, userId, decision);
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
          if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (s.hasError) return Center(child: Text('${s.error}'));
          final list = (s.data!['requests'] as List).cast<Map<String, dynamic>>();
          if (list.isEmpty) return const Center(child: Text('No one is waiting for approval.', style: TextStyle(color: muted)));
          return ListView(padding: const EdgeInsets.all(20), children: [
            for (final r in list)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text((r['legal_name'] ?? 'Unnamed').toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      Text((r['city'] ?? '').toString(), style: const TextStyle(color: muted)),
                    ]),
                  ),
                  TextButton(onPressed: () => decide(r['id'] as int, 'declined'), child: const Text('Decline')),
                  FilledButton(onPressed: () => decide(r['id'] as int, 'approved'), child: const Text('Approve')),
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

// Program Manager: set the day's plan (time, segment, who takes it).
class ScheduleEditor extends StatefulWidget {
  final int programId;
  final String name;
  const ScheduleEditor({super.key, required this.programId, required this.name});
  @override
  State<ScheduleEditor> createState() => _ScheduleEditorState();
}

class _ScheduleEditorState extends State<ScheduleEditor> {
  DateTime day = DateTime.now();
  List<_Row> rows = [];
  bool loading = true;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    for (final r in rows) {
      r.dispose();
    }
    super.dispose();
  }

  void msg(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> load() async {
    setState(() => loading = true);
    try {
      final d = ymd(day);
      final res = await Api.schedule(widget.programId, d, d);
      final items = (res['items'] as List).cast<Map<String, dynamic>>();
      for (final r in rows) {
        r.dispose();
      }
      rows = [for (final i in items) _Row(i['start_time'].toString(), i['segment'].toString(), (i['taker'] ?? '').toString(), (i['taker_email'] ?? '').toString())];
      if (rows.isEmpty) rows.add(_Row());
    } catch (e) {
      msg('$e');
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> pickDay() async {
    final d = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d != null) {
      day = d;
      load();
    }
  }

  Future<void> save() async {
    final items = <Map<String, dynamic>>[];
    for (final r in rows) {
      final t = r.time.text.trim();
      final s = r.segment.text.trim();
      if (t.isEmpty && s.isEmpty) continue;
      if (!RegExp(r'^\d{1,2}:\d{2}$').hasMatch(t) || s.isEmpty) {
        return msg('Each line needs a time like 05:00 and a segment name.');
      }
      items.add({'start_time': t.length == 4 ? '0$t' : t, 'segment': s, 'taker': r.taker.text.trim(), 'taker_email': r.email.text.trim()});
    }
    setState(() => saving = true);
    try {
      await Api.saveSchedule(widget.programId, ymd(day), items);
      msg('Schedule saved for ${ymd(day)}.');
    } catch (e) {
      msg('$e');
    }
    if (mounted) setState(() => saving = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Schedule: ${widget.name}'), backgroundColor: ground),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(20), children: [
              InkWell(
                onTap: pickDay,
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Date'),
                  child: Text(ymd(day)),
                ),
              ),
              const SizedBox(height: 14),
              for (var i = 0; i < rows.length; i++)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                  child: Column(children: [
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(width: 74, child: TextField(controller: rows[i].time, keyboardType: TextInputType.datetime, decoration: const InputDecoration(labelText: 'Time', hintText: '05:00'))),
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
                    TextField(controller: rows[i].taker, decoration: const InputDecoration(labelText: 'Taken by (name)')),
                    const SizedBox(height: 8),
                    TextField(controller: rows[i].email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Guest preacher\'s email (optional)')),
                  ]),
                ),
              TextButton.icon(onPressed: () => setState(() => rows.add(_Row())), icon: const Icon(Icons.add), label: const Text('Add a segment')),
              const SizedBox(height: 10),
              SizedBox(
                height: 50,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: marigold, foregroundColor: ink),
                  onPressed: saving ? null : save,
                  child: Text(saving ? 'Saving…' : 'Save schedule', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                ),
              ),
            ]),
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
  late Future<Map<String, dynamic>> _future = Api.preachers();

  @override
  void dispose() {
    email.dispose();
    name.dispose();
    super.dispose();
  }

  Future<void> add() async {
    try {
      await Api.addPreacher(email.text.trim(), name.text.trim());
      email.clear();
      name.clear();
      setState(() => _future = Api.preachers());
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return DmpPage(
      back: 'Profile',
      title: 'Preachers (guest teachers)',
      children: [
        const Text(
            'A Preacher signs in with the email you add here, sees only their own classes, and joins the class they are scheduled for. To schedule them, put their email in the "Guest preacher\'s email" box when you set a day\'s schedule.',
            style: TextStyle(color: muted, fontSize: 14, height: 1.4)),
        const SizedBox(height: 12),
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
        const SizedBox(height: 8),
        TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email (the one they sign in with)')),
        const SizedBox(height: 8),
        FilledButton(onPressed: add, child: Text(t('Add'))),
        const SizedBox(height: 16),
        FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) return const LinearProgressIndicator();
            if (s.hasError) return Text('${s.error}');
            final list = (s.data!['preachers'] as List).cast<Map<String, dynamic>>();
            if (list.isEmpty) return const Text('No preachers added yet.', style: TextStyle(color: muted));
            return Column(children: [
              for (final p in list)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text((p['name'] ?? p['email']).toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(p['email'].toString(), style: const TextStyle(color: muted, fontSize: 13)),
                      ]),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: muted),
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
