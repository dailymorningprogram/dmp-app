import 'package:flutter/material.dart';

import 'api.dart';
import 'main.dart';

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
  _Row([String t = '', String s = '', String k = '']) {
    time.text = t;
    segment.text = s;
    taker.text = k;
  }
  void dispose() {
    time.dispose();
    segment.dispose();
    taker.dispose();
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
      rows = [for (final i in items) _Row(i['start_time'].toString(), i['segment'].toString(), (i['taker'] ?? '').toString())];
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
      items.add({'start_time': t.length == 4 ? '0$t' : t, 'segment': s, 'taker': r.taker.text.trim()});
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
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(width: 74, child: TextField(controller: rows[i].time, keyboardType: TextInputType.datetime, decoration: const InputDecoration(labelText: 'Time', hintText: '05:00'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: rows[i].segment, decoration: const InputDecoration(labelText: 'Segment'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: rows[i].taker, decoration: const InputDecoration(labelText: 'Taken by'))),
                    IconButton(
                      onPressed: () => setState(() {
                        rows.removeAt(i).dispose();
                      }),
                      icon: const Icon(Icons.close),
                    ),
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
