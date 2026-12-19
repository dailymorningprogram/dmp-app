import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'admin_tools.dart';
import 'api.dart';
import 'courses.dart';
import 'i18n.dart';
import 'invite.dart';
import 'main.dart';
import 'manage.dart';
import 'person_progress.dart';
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
                decoration: BoxDecoration(color: marigold, borderRadius: BorderRadius.circular(16)),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p['name'].toString(), style: TextStyle(color: Color(0xFF1B1D29), fontSize: 17, fontWeight: FontWeight.w700)),
                      Text(t('Open'), style: TextStyle(color: Color(0xFF3D3A2E))),
                    ]),
                  ),
                  Icon(Icons.chevron_right, color: Color(0xFF1B1D29)),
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
  final Set<int> _openIds = {};
  bool _onlyMine = true;
  int _pending = 0;

  @override
  void initState() {
    super.initState();
    _countPending();
  }

  void _countPending() {
    if (!widget.canManage) return;
    Api.requests(widget.id).then((r) {
      if (mounted) setState(() => _pending = (r['requests'] as List).length);
    }).catchError((_) {});
  }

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
              Row(children: [
                Expanded(child: Text(widget.name, style: heading(26))),
                if (widget.canManage)
                  IconButton(
                    tooltip: t('Edit details'),
                    icon: Icon(Icons.edit_outlined, color: muted),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => EditProgramScreen(programId: widget.id))),
                  ),
              ]),
              SizedBox(height: 10),
              Row(children: [
                for (final x in const [['Schedule', Icons.calendar_month_outlined], ['Courses', Icons.menu_book_outlined], ['Participants', Icons.groups_outlined]])
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: x[0] == 'Participants' ? 0 : 6),
                      child: GestureDetector(
                        onTap: () => setState(() => tab = x[0] as String),
                        child: Container(
                          height: 44,
                          decoration: BoxDecoration(color: tab == x[0] ? navy : surface, border: Border.all(color: border), borderRadius: BorderRadius.circular(22)),
                          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(x[1] as IconData, size: 18, color: tab == x[0] ? Colors.white : ink),
                            SizedBox(width: 5),
                            Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(t(x[0] as String), maxLines: 1, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: tab == x[0] ? Colors.white : ink)))),
                          ]),
                        ),
                      ),
                    ),
                  ),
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
                    Expanded(child: _smallBtn(_pending > 0 ? '${t('Join requests')} ($_pending)' : t('Join requests'), () async {
                      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => RequestsScreen(programId: widget.id, name: widget.name)));
                      _countPending();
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
    final summary = daySummary(rows);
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
                    Expanded(child: Text(t(r['segment'].toString()), style: TextStyle(fontSize: 14, fontWeight: r['segment'].toString().startsWith('Hosting') ? FontWeight.w700 : FontWeight.w400))),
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

  Widget _roundIcon(IconData i, String tip, VoidCallback f) => Padding(
        padding: EdgeInsets.only(left: 6),
        child: Tooltip(
          message: tip,
          child: InkResponse(
            onTap: f,
            radius: 22,
            child: Container(width: 40, height: 40, decoration: BoxDecoration(shape: BoxShape.circle, color: surface, border: Border.all(color: border)), child: Icon(i, size: 19, color: titleInk)),
          ),
        ),
      );

  Widget _personPanel(Map<String, dynamic> p, List<Map<String, dynamic>>? caretakers) {
    final phone = '${p['country_code'] ?? ''}${p['mobile'] ?? ''}';
    final place = [p['city'], p['state'], p['country']].where((e) => (e ?? '').toString().isNotEmpty).join(', ');
    final name = ((p['initiated_name'] ?? '').toString().isNotEmpty ? p['initiated_name'] : p['legal_name']).toString();
    Widget line(IconData i, String text) => Padding(
          padding: EdgeInsets.symmetric(vertical: 2),
          child: Row(children: [Icon(i, size: 16, color: muted), SizedBox(width: 8), Expanded(child: Text(text, style: TextStyle(fontSize: 14)))]),
        );
    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(bottom: 8, left: 44),
      padding: EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(color: cream, borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (phone.isNotEmpty) line(Icons.phone_outlined, '+$phone'),
        if (place.isNotEmpty) line(Icons.location_on_outlined, place),
        if ((p['occupation'] ?? '').toString().isNotEmpty) line(Icons.work_outline, p['occupation'].toString()),
        if (p['joined'] != null) line(Icons.event_available_outlined, '${t('Joined')} ${p['joined'].toString().substring(0, 10)}'),
        SizedBox(height: 8),
        Row(children: [
          if (caretakers != null && p['role'] == 'devotee')
            Expanded(
              child: DropdownButtonFormField<int>(
                value: caretakers.any((c) => c['id'] == p['caretaker_id']) ? p['caretaker_id'] as int : 0,
                isExpanded: true,
                isDense: true,
                decoration: InputDecoration(labelText: t('Caretaker'), isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
                items: [
                  DropdownMenuItem<int>(value: 0, child: Text(caretakers.isEmpty ? t('Make someone a Caretaker first') : t('Not assigned'), overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: muted))),
                  for (final c in caretakers)
                    DropdownMenuItem<int>(value: c['id'] as int, child: Text(((c['initiated_name'] ?? '').toString().isNotEmpty ? c['initiated_name'] : c['legal_name']).toString(), overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5))),
                ],
                onChanged: (v) async {
                  try {
                    await Api.setCaretaker(widget.id, p['id'] as int, (v == null || v == 0) ? null : v);
                    if (mounted) setState(() => _people = Api.participants(widget.id));
                  } catch (e) {
                    if (mounted) toast(context, '$e');
                  }
                },
              ),
            )
          else
            Expanded(child: Text((p['caretaker_name'] ?? '').toString().isEmpty ? '' : '${t('Caretaker')}: ${p['caretaker_name']}', style: TextStyle(fontSize: 13.5, color: muted))),
          if (phone.isNotEmpty) _roundIcon(Icons.call, t('Call'), () => launchUrl(Uri.parse('tel:+$phone'))),
          if (phone.isNotEmpty) _roundIcon(Icons.chat_bubble_outline, 'WhatsApp', () => launchUrl(Uri.parse('https://wa.me/$phone'), mode: LaunchMode.externalApplication)),
          _roundIcon(Icons.insights, t('View progress'), () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PersonProgressScreen(programId: widget.id, userId: p['id'] as int, name: name)))),
        ]),
      ]),
    );
  }

  Widget _peopleTab() {
    return FutureBuilder<Map<String, dynamic>>(
      future: _people,
      builder: (c, s) {
        if (s.connectionState != ConnectionState.done) return LinearProgressIndicator();
        if (s.hasError) return Text('${s.error}');
        final list = (s.data!['participants'] as List).cast<Map<String, dynamic>>();
        final details = s.data!['details'] == true;
        final myRole = (s.data!['my_role'] ?? '').toString();
        final isCaretaker = myRole == 'caretaker';
        final careList = list.where((x) => x['role'] == 'caretaker').toList();
        final shown = (isCaretaker && _onlyMine) ? list.where((x) => x['mine'] == true).toList() : list;
        return card(
          padding: EdgeInsets.symmetric(horizontal: 18, vertical: 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (isStaff)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () async {
                    final email = await askText(context, t('Add Program Manager'), t('Email (they must have signed in once)'));
                    if (email == null || email.isEmpty) return;
                    try {
                      await Api.addManager(widget.id, email);
                      if (mounted) {
                        toast(context, t('Added as Program Manager'));
                        setState(() => _people = Api.participants(widget.id));
                      }
                    } catch (e) {
                      if (mounted) toast(context, '$e');
                    }
                  },
                  icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                  label: Text(t('Add Program Manager by email')),
                ),
              ),
            if (isCaretaker)
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 4),
                child: Wrap(spacing: 8, children: [
                  ChoiceChip(label: Text(t('My learners')), selected: _onlyMine, onSelected: (_) => setState(() => _onlyMine = true)),
                  ChoiceChip(label: Text(t('Everyone')), selected: !_onlyMine, onSelected: (_) => setState(() => _onlyMine = false)),
                ]),
              ),
            if (isCaretaker && _onlyMine && shown.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text(t('No learners have been assigned to you yet.'), style: TextStyle(color: muted))),
            for (final p in shown) ...[
              InkWell(
                onTap: p['can_see'] == true ? () => setState(() => _openIds.contains(p['id'] as int) ? _openIds.remove(p['id'] as int) : _openIds.add(p['id'] as int)) : null,
                child: Container(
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
                  if (p['mine'] == true) Padding(padding: const EdgeInsets.only(right: 6), child: Icon(Icons.star, size: 16, color: marigold)),
                  if (p['role'] != 'devotee') Text(_roleName(p['role'].toString()), style: TextStyle(color: muted, fontSize: 13)),
                  if (widget.canManage)
                    PopupMenuButton<String>(
                      icon: Icon(Icons.more_vert, size: 20, color: muted),
                      onSelected: (role) async {
                        try {
                          if (role == 'remove') {
                            final reason = await askReason(context, t('Remove this person from the program?'), t('They can ask to join again later.'), t('Remove'));
                            if (reason == null) return;
                            await Api.removeMember(widget.id, p['id'] as int, reason: reason);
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
                  if (p['can_see'] == true) Icon(_openIds.contains(p['id'] as int) ? Icons.expand_less : Icons.expand_more, size: 20, color: muted),
                ]),
              )),
              if (p['can_see'] == true && _openIds.contains(p['id'] as int)) _personPanel(p, details ? careList : null),
            ],
            SizedBox(height: 6),
            if (!details && !isCaretaker) Text('Names only. Phone numbers stay hidden.', style: TextStyle(color: muted, fontSize: 13)),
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


// Asks for an optional private reason before leaving or removing someone. Returns null when cancelled.
Future<String?> askReason(BuildContext context, String title, String note, String action) {
  final c = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(note, style: TextStyle(color: muted, fontSize: 14)),
        const SizedBox(height: 10),
        TextField(controller: c, maxLength: 300, maxLines: 2, decoration: InputDecoration(labelText: t('Reason (optional, only the managers see it)'))),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('Cancel'))),
        TextButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: Text(action)),
      ],
    ),
  );
}

// Day summary line: the class or lecture and who gives it (usually the last item, not always).
String daySummary(List<Map<String, dynamic>> rows) {
  if (rows.isEmpty) return t('Schedule not set yet');
  final key = RegExp(r'lecture|class|reading|presentation|katha|pravachan|discourse', caseSensitive: false);
  var pick = rows.last;
  for (final r in rows) {
    if (key.hasMatch(r['segment'].toString())) pick = r;
  }
  final who = (pick['taker'] ?? '').toString();
  return who.isEmpty ? t(pick['segment'].toString()) : '${t(pick['segment'].toString())} · $who';
}
