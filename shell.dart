import 'package:flutter/material.dart';

import 'api.dart';
import 'main.dart';
import 'manage.dart';
import 'profile.dart';

export 'profile.dart';

// The main app: five tabs at the bottom, as in the approved design.
class Shell extends StatefulWidget {
  final Map<String, dynamic> data;
  final VoidCallback reload;
  const Shell({super.key, required this.data, required this.reload});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    final user = widget.data['user'] as Map<String, dynamic>;
    final programs = (widget.data['programs'] as List).cast<Map<String, dynamic>>();
    final pages = <Widget>[
      HomeTab(user: user, programs: programs, goPrograms: () => setState(() => index = 1)),
      ProgramsTab(onChanged: widget.reload, isSuper: widget.data['is_super_admin'] == true),
      const ComingSoon('My Sadhana', 'Your streak, minutes and weekly chart will appear here once Zoom attendance is added.'),
      const ComingSoon('Leaderboard', 'Weekly rankings will appear here once attendance is added.'),
      ProfileScreen(user: user, first: false, onSaved: widget.reload, programs: programs, isSuper: widget.data['is_super_admin'] == true),
    ];
    const items = [
      [Icons.home_outlined, 'Home'],
      [Icons.menu_book_outlined, 'Programs'],
      [Icons.self_improvement, 'Sadhana'],
      [Icons.emoji_events_outlined, 'Leaderboard'],
      [Icons.person_outline, 'Profile'],
    ];
    return Scaffold(
      body: SafeArea(child: IndexedStack(index: index, children: pages)),
      bottomNavigationBar: Container(
        color: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => index = i),
                    child: Container(
                      height: 56,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      color: i == index ? marigold : Colors.transparent,
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(items[i][0] as IconData, size: 24, color: const Color(0xFF4A4E62)),
                        const SizedBox(height: 2),
                        Text(items[i][1] as String, style: const TextStyle(fontSize: 11, color: Color(0xFF4A4E62))),
                      ]),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class ComingSoon extends StatelessWidget {
  final String title;
  final String note;
  const ComingSoon(this.title, this.note, {super.key});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 26, color: navy)),
        const SizedBox(height: 12),
        Text(note, style: const TextStyle(color: muted, fontSize: 16)),
      ]),
    );
  }
}

// ---------- Home ----------
class HomeTab extends StatelessWidget {
  final Map<String, dynamic> user;
  final List<Map<String, dynamic>> programs;
  final VoidCallback goPrograms;
  const HomeTab({super.key, required this.user, required this.programs, required this.goPrograms});

  @override
  Widget build(BuildContext context) {
    final name = ((user['initiated_name'] ?? '').toString().isNotEmpty ? user['initiated_name'] : user['legal_name']).toString().split(' ').first;
    final mine = programs.where((p) => p['status'] == 'approved').toList();
    return ListView(padding: const EdgeInsets.all(20), children: [
      Text('Hare Krishna, $name', style: const TextStyle(fontSize: 22, color: navy)),
      const SizedBox(height: 14),
      if (mine.isEmpty)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: cream, borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('You have not joined a program yet.', style: TextStyle(fontSize: 16)),
            const SizedBox(height: 8),
            FilledButton(onPressed: goPrograms, child: const Text('See programs')),
          ]),
        ),
      for (final p in mine) TodayCard(program: p),
    ]);
  }
}

class TodayCard extends StatelessWidget {
  final Map<String, dynamic> program;
  const TodayCard({super.key, required this.program});
  @override
  Widget build(BuildContext context) {
    final today = ymd(DateTime.now());
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(program['name'].toString(), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: navy)),
        const SizedBox(height: 8),
        FutureBuilder<Map<String, dynamic>>(
          future: Api.schedule(program['id'] as int, today, today),
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) return const LinearProgressIndicator();
            if (s.hasError) return Text('${s.error}', style: const TextStyle(color: muted));
            final items = (s.data!['items'] as List).cast<Map<String, dynamic>>();
            if (items.isEmpty) return const Text('Today\'s schedule is not set yet.', style: TextStyle(color: muted));
            return Column(children: [for (final i in items) ScheduleRow(item: i)]);
          },
        ),
      ]),
    );
  }
}

class ScheduleRow extends StatelessWidget {
  final Map<String, dynamic> item;
  const ScheduleRow({super.key, required this.item});
  @override
  Widget build(BuildContext context) {
    final taker = (item['taker'] ?? '').toString();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        SizedBox(width: 56, child: Text(item['start_time'].toString(), style: const TextStyle(color: muted))),
        Expanded(child: Text(item['segment'].toString())),
        if (taker.isNotEmpty) Text(taker, style: const TextStyle(fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

// ---------- Programs ----------
class ProgramsTab extends StatefulWidget {
  final VoidCallback onChanged;
  final bool isSuper;
  const ProgramsTab({super.key, required this.onChanged, required this.isSuper});
  @override
  State<ProgramsTab> createState() => _ProgramsTabState();
}

class _ProgramsTabState extends State<ProgramsTab> {
  late Future<Map<String, dynamic>> _future = Api.programs();

  Future<void> join(int id) async {
    try {
      await Api.join(id);
      setState(() => _future = Api.programs());
      widget.onChanged();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (c, s) {
        if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (s.hasError) return Center(child: Text('${s.error}'));
        final list = (s.data!['programs'] as List).cast<Map<String, dynamic>>();
        return ListView(padding: const EdgeInsets.all(20), children: [
          const Text('Programs', style: TextStyle(fontSize: 26, color: navy)),
          const SizedBox(height: 12),
          for (final p in list)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p['name'].toString(), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    Text(p['visibility'] == 'public' ? 'Open to all' : 'By approval', style: const TextStyle(color: muted)),
                  ]),
                ),
                _action(p),
              ]),
            ),
        ]);
      },
    );
  }

  Widget _action(Map<String, dynamic> p) {
    final status = p['status'];
    final id = p['id'] as int;
    if (status == 'approved' || widget.isSuper) {
      final canManage = widget.isSuper || p['role'] == 'manager';
      return FilledButton(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProgramPage(id: id, name: p['name'].toString(), canManage: canManage))),
        child: const Text('Open'),
      );
    }
    if (status == 'pending') return const Text('Awaiting approval', style: TextStyle(color: Color(0xFF8A5A00), fontWeight: FontWeight.w700));
    if (status == 'declined') return const Text('Declined', style: TextStyle(color: muted));
    return FilledButton(
      style: FilledButton.styleFrom(backgroundColor: marigold, foregroundColor: ink),
      onPressed: () => join(id),
      child: Text(p['visibility'] == 'public' ? 'Join' : 'Request to join'),
    );
  }
}

class ProgramPage extends StatelessWidget {
  final int id;
  final String name;
  final bool canManage;
  const ProgramPage({super.key, required this.id, required this.name, this.canManage = false});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final days = [for (var i = 0; i < 7; i++) now.add(Duration(days: i))];
    return Scaffold(
      appBar: AppBar(title: Text(name), backgroundColor: ground),
      body: FutureBuilder<Map<String, dynamic>>(
        future: Api.schedule(id, ymd(days.first), ymd(days.last)),
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (s.hasError) return Center(child: Text('${s.error}'));
          final items = (s.data!['items'] as List).cast<Map<String, dynamic>>();
          return ListView(padding: const EdgeInsets.all(20), children: [
            if (canManage)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Wrap(spacing: 10, children: [
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ScheduleEditor(programId: id, name: name))),
                    child: const Text('Set schedule'),
                  ),
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RequestsScreen(programId: id, name: name))),
                    child: const Text('Join requests'),
                  ),
                ]),
              ),
            const Text('Next 7 days', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final d in days)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(ymd(d), style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  ...() {
                    final day = items.where((i) => i['day'] == ymd(d)).toList();
                    if (day.isEmpty) return [const Text('Schedule not set yet', style: TextStyle(color: muted))];
                    return [for (final i in day) ScheduleRow(item: i)];
                  }(),
                ]),
              ),
          ]);
        },
      ),
    );
  }
}

