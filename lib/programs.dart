import 'package:flutter/material.dart';

import 'api.dart';
import 'courses.dart';
import 'i18n.dart';
import 'invite.dart';
import 'main.dart';
import 'manage.dart';
import 'ui.dart';

// ---------- Programs tab ----------
class ProgramsTab extends StatefulWidget {
  final VoidCallback onChanged;
  final bool profileComplete;
  const ProgramsTab({super.key, required this.onChanged, required this.profileComplete});
  @override
  State<ProgramsTab> createState() => _ProgramsTabState();
}

class _ProgramsTabState extends State<ProgramsTab> {
  late Future<Map<String, dynamic>> _future = Api.programs();

  Future<void> join(int id) async {
    if (!widget.profileComplete) return toast(context, 'Please complete your profile first (Profile tab).');
    try {
      await Api.join(id);
      setState(() => _future = Api.programs());
      widget.onChanged();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  void open(Map<String, dynamic> p) {
    final canManage = isStaff || p['role'] == 'manager';
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProgramPage(id: p['id'] as int, name: p['name'].toString(), canManage: canManage)));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (c, s) {
        if (s.connectionState != ConnectionState.done) return Center(child: CircularProgressIndicator());
        if (s.hasError) return Center(child: Padding(padding: EdgeInsets.all(20), child: Text('${s.error}')));
        final list = (s.data!['programs'] as List).cast<Map<String, dynamic>>();
        final mine = list.where((p) => p['status'] == 'approved' || isStaff).toList();
        final others = list.where((p) => !(p['status'] == 'approved' || isStaff)).toList();
        return ListView(padding: EdgeInsets.fromLTRB(20, 16, 20, 20), children: [
          TabHeader(t('Programs')),
          SizedBox(height: 10),
          Text(t('My programs'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          SizedBox(height: 8),
          for (final p in mine)
            GestureDetector(
              onTap: () => open(p),
              child: Container(
                margin: EdgeInsets.only(bottom: 10),
                padding: EdgeInsets.all(16),
                width: double.infinity,
                decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(16)),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p['name'].toString(), style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
                      Text(t('Open'), style: TextStyle(color: Color(0xFFD9DCEC))),
                    ]),
                  ),
                  Icon(Icons.chevron_right, color: Colors.white),
                ]),
              ),
            ),
          if (mine.isEmpty) Text('You have not joined a program yet.', style: TextStyle(color: muted)),
          if (others.isNotEmpty) ...[
            SizedBox(height: 10),
            Text(t('You can join'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            SizedBox(height: 8),
            for (final p in others)
              Container(
                margin: EdgeInsets.only(bottom: 10),
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(16)),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p['name'].toString(), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                      Text(t(p['visibility'] == 'public' ? 'Open to all' : 'By approval'), style: TextStyle(color: muted)),
                    ]),
                  ),
                  _action(p),
                ]),
              ),
          ],
          SizedBox(height: 10),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => InviteScreen(myName: ((appData['user'] ?? {}) as Map)['legal_name']?.toString() ?? ''))),
              icon: Icon(Icons.person_add_alt_1, size: 20),
              label: Text(t('Invite friends'), style: TextStyle(fontSize: 15)),
            ),
          ),
        ]);
      },
    );
  }

  Widget _action(Map<String, dynamic> p) {
    final status = p['status'];
    if (status == 'pending') return Text(t('Awaiting approval'), style: TextStyle(color: Color(0xFF8A5A00), fontWeight: FontWeight.w700));
    if (status == 'declined') return Text(t('Declined'), style: TextStyle(color: muted));
    return FilledButton(
      onPressed: () => join(p['id'] as int),
      child: Text(t(p['visibility'] == 'public' ? 'Join' : 'Request to join')),
    );
  }
}

// ---------- One program: Schedule / Courses / Participants ----------
class ProgramPage extends StatefulWidget {
  final int id;
  final String name;
  final bool canManage;
  const ProgramPage({super.key, required this.id, required this.name, this.canManage = false});
  @override
  State<ProgramPage> createState() => _ProgramPageState();
}

class _ProgramPageState extends State<ProgramPage> {
  String tab = 'Schedule';
  DateTime? picked;
  String? expanded = ymd(DateTime.now());
  late Future<Map<String, dynamic>> _schedule = _loadSchedule();
  late Future<Map<String, dynamic>> _courses = Api.courses(widget.id);
  late Future<Map<String, dynamic>> _people = Api.participants(widget.id);

  Future<Map<String, dynamic>> _loadSchedule() {
    final from = picked ?? DateTime.now();
    final to = picked ?? DateTime.now().add(Duration(days: 6));
    return Api.schedule(widget.id, ymd(from), ymd(to));
  }

  Future<void> chooseDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: picked ?? DateTime.now(),
      firstDate: DateTime.now().subtract(Duration(days: 365)),
      lastDate: DateTime.now().add(Duration(days: 365)),
    );
    if (d != null) {
      setState(() {
        picked = d;
        expanded = ymd(d);
        _schedule = _loadSchedule();
      });
    }
  }

  static const _wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context) {
    return Tr(() => Scaffold(
          body: SafeArea(
            child: ListView(padding: EdgeInsets.fromLTRB(20, 6, 20, 20), children: [
              BackRow(t('Programs')),
              Text(widget.name, style: heading(26)),
              SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final x in const ['Schedule', 'Courses', 'Participants']) Pill(t(x), tab == x, () => setState(() => tab = x)),
              ]),
              SizedBox(height: 12),
              if (widget.canManage)
                Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Row(children: [
                    Expanded(child: _smallBtn(t('Set schedule'), () async {
                      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ScheduleEditor(programId: widget.id, name: widget.name)));
                      setState(() => _schedule = _loadSchedule());
                    })),
                    SizedBox(width: 6),
                    Expanded(child: _smallBtn(t('Default daily plan'), () async {
                      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ScheduleEditor(programId: widget.id, name: widget.name, template: true)));
                      setState(() => _schedule = _loadSchedule());
                    })),
                    SizedBox(width: 6),
                    Expanded(child: _smallBtn(t('Join requests'), () async {
                      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => RequestsScreen(programId: widget.id, name: widget.name)));
                      setState(() => _people = Api.participants(widget.id));
                    })),
                  ]),
                ),
              if (tab == 'Schedule') _scheduleTab(),
              if (tab == 'Courses') _coursesTab(),
              if (tab == 'Participants') _peopleTab(),
            ]),
          ),
        ));
  }

  Widget _smallBtn(String label, VoidCallback f) => SizedBox(
        height: 38,
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(padding: EdgeInsets.symmetric(horizontal: 4), minimumSize: Size(0, 38)),
          onPressed: f,
          child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: TextStyle(fontSize: 13))),
        ),
      );

  Widget _scheduleTab() {
    return FutureBuilder<Map<String, dynamic>>(
      future: _schedule,
      builder: (c, s) {
        if (s.connectionState != ConnectionState.done) return LinearProgressIndicator();
        if (s.hasError) return Text('${s.error}');
        final items = (s.data!['items'] as List).cast<Map<String, dynamic>>();
        final days = picked != null ? [picked!] : [for (var i = 0; i < 7; i++) DateTime.now().add(Duration(days: i))];
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(picked == null ? t('Next 7 days') : ymd(picked!), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
            OutlinedButton(
              style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), backgroundColor: surface),
              onPressed: chooseDate,
              child: Text('${t('Choose date')} ▾'),
            ),
          ]),
          if (picked != null)
            TextButton(onPressed: () => setState(() { picked = null; expanded = ymd(DateTime.now()); _schedule = _loadSchedule(); }), child: Text(t('Next 7 days'))),
          SizedBox(height: 8),
          for (final d in days) _dayCard(d, items.where((i) => i['day'] == ymd(d)).toList()),
        ]);
      },
    );
  }

  Widget _dayCard(DateTime d, List<Map<String, dynamic>> rows) {
    final key = ymd(d);
    final open = expanded == key && rows.isNotEmpty;
    final summary = rows.isEmpty ? t('Schedule not set yet') : '${rows.length} · ${rows.last['segment']}';
    return Container(
      margin: EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => expanded = open ? null : key),
          child: Container(
            constraints: BoxConstraints(minHeight: 44),
            color: expanded == key ? cream : surface,
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Row(children: [
              SizedBox(width: 64, child: Text('${_wd[d.weekday - 1]} ${d.day}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
              Expanded(child: Text(summary, style: TextStyle(fontSize: 14, color: rows.isEmpty ? muted : ink))),
            ]),
          ),
        ),
        if (open)
          Padding(
            padding: EdgeInsets.fromLTRB(14, 4, 14, 10),
            child: Column(children: [
              for (final r in rows)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    SizedBox(width: 46, child: Text(r['start_time'].toString().replaceFirst(RegExp(r'^0'), ''), style: TextStyle(color: muted, fontSize: 14))),
                    Expanded(child: Text(t(r['segment'].toString()), style: TextStyle(fontSize: 14))),
                    Text((r['taker'] ?? '').toString(), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  ]),
                ),
            ]),
          ),
      ]),
    );
  }

  Widget _coursesTab() {
    return FutureBuilder<Map<String, dynamic>>(
      future: _courses,
      builder: (c, s) {
        if (s.connectionState != ConnectionState.done) return LinearProgressIndicator();
        if (s.hasError) return Text('${s.error}');
        final list = (s.data!['courses'] as List).cast<Map<String, dynamic>>();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(t('All courses'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
            if (widget.canManage)
              OutlinedButton(
                onPressed: () async {
                  final title = await askText(context, 'New course', 'Course name');
                  if (title == null || title.isEmpty) return;
                  try {
                    await Api.addCourse(widget.id, title);
                    setState(() => _courses = Api.courses(widget.id));
                  } catch (e) {
                    if (mounted) toast(context, '$e');
                  }
                },
                child: Text(t('Add')),
              ),
          ]),
          SizedBox(height: 8),
          if (list.isEmpty) Text('No courses yet.', style: TextStyle(color: muted)),
          for (final co in list)
            GestureDetector(
              onTap: () async {
                await Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => CoursePage(course: co, programName: widget.name, canManage: widget.canManage)));
                setState(() => _courses = Api.courses(widget.id));
              },
              child: Container(
                margin: EdgeInsets.only(bottom: 10),
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                width: double.infinity,
                decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(16)),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(co['title'].toString(), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                      Text('${t('Recordings')} ${co['recordings']} · ${t('Materials')} ${co['materials']}', style: TextStyle(color: muted, fontSize: 14)),
                    ]),
                  ),
                  if (widget.canManage)
                    IconButton(
                      icon: Icon(Icons.delete_outline, color: muted),
                      onPressed: () async {
                        final ok = await confirm(context, 'Delete this course with its recordings and materials?');
                        if (!ok) return;
                        try {
                          await Api.deleteCourse(co['id'] as int);
                          setState(() => _courses = Api.courses(widget.id));
                        } catch (e) {
                          if (mounted) toast(context, '$e');
                        }
                      },
                    ),
                ]),
              ),
            ),
        ]);
      },
    );
  }

  String _roleName(String r) => t(r == 'manager' ? 'Program Manager' : r == 'caretaker' ? 'Caretaker' : 'Learner');

  Widget _peopleTab() {
    return FutureBuilder<Map<String, dynamic>>(
      future: _people,
      builder: (c, s) {
        if (s.connectionState != ConnectionState.done) return LinearProgressIndicator();
        if (s.hasError) return Text('${s.error}');
        final list = (s.data!['participants'] as List).cast<Map<String, dynamic>>();
        return card(
          padding: EdgeInsets.symmetric(horizontal: 18, vertical: 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final p in list)
              Container(
                constraints: BoxConstraints(minHeight: 44),
                child: Row(children: [
                  Avatar(
                      userId: p['id'] as int,
                      name: ((p['initiated_name'] ?? '').toString().isNotEmpty ? p['initiated_name'] : p['legal_name']).toString(),
                      hasPhoto: p['has_photo'] == 1 || p['has_photo'] == true,
                      size: 34),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(((p['initiated_name'] ?? '').toString().isNotEmpty ? p['initiated_name'] : p['legal_name']).toString(), style: TextStyle(fontSize: 15)),
                  ),
                  if (p['role'] != 'devotee') Text(_roleName(p['role'].toString()), style: TextStyle(color: muted, fontSize: 13)),
                  if (widget.canManage)
                    PopupMenuButton<String>(
                      icon: Icon(Icons.more_vert, size: 20, color: muted),
                      onSelected: (role) async {
                        try {
                          if (role == 'remove') {
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                content: Text(t('Remove this person from the program?')),
                                actions: [
                                  TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Cancel'))),
                                  TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('Remove'))),
                                ],
                              ),
                            );
                            if (ok != true) return;
                            await Api.removeMember(widget.id, p['id'] as int);
                            setState(() => _people = Api.participants(widget.id));
                            return;
                          }
                          await Api.setRole(widget.id, p['id'] as int, role);
                          setState(() => _people = Api.participants(widget.id));
                        } catch (e) {
                          if (mounted) toast(context, '$e');
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(value: 'devotee', child: Text(t('Learner'))),
                        PopupMenuItem(value: 'caretaker', child: Text(t('Caretaker'))),
                        if (isStaff) PopupMenuItem(value: 'manager', child: Text(t('Program Manager'))),
                        PopupMenuItem(value: 'remove', child: Text(t('Remove from program'))),
                      ],
                    ),
                ]),
              ),
            SizedBox(height: 6),
            Text('Names only. Phone numbers stay hidden.', style: TextStyle(color: muted, fontSize: 13)),
          ]),
        );
      },
    );
  }
}

// Small helpers for asking a question.
Future<String?> askText(BuildContext context, String title, String label) {
  final c = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(controller: c, autofocus: true, decoration: InputDecoration(labelText: label)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('Cancel'))),
        TextButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: Text(t('Save'))),
      ],
    ),
  );
}

Future<bool> confirm(BuildContext context, String question) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      content: Text(question),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Cancel'))),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('Delete'), style: TextStyle(color: Color(0xFFA52A1F)))),
      ],
    ),
  );
  return r == true;
}
