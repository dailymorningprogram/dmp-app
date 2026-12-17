import 'package:flutter/material.dart';
import 'profile.dart';
import 'api.dart';
import 'main.dart';
import 'manage.dart';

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
      ProfileScreen(user: user, first: false, onSaved: widget.reload),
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

// ---------- Profile ----------
class ProfileScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  final bool first;
  final VoidCallback onSaved;
  const ProfileScreen({super.key, required this.user, required this.first, required this.onSaved});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final legal = TextEditingController(text: (widget.user['legal_name'] ?? '').toString());
  late final initiated = TextEditingController(text: (widget.user['initiated_name'] ?? '').toString());
  late final mobile = TextEditingController(text: (widget.user['mobile'] ?? '').toString());
  late final city = TextEditingController(text: (widget.user['city'] ?? '').toString());
  late String? gender = widget.user['gender'] as String?;
  late String? marital = widget.user['marital_status'] as String?;
  late String? dob = widget.user['dob'] as String?;
  late String? anniversary = widget.user['anniversary'] as String?;
  late bool shareDates = (widget.user['share_dates'] ?? 1) == 1;
  late bool allowWishes = (widget.user['allow_wishes'] ?? 1) == 1;
  bool parentOk = false;
  bool busy = false;

  static const genders = ['Male', 'Female'];
  static const maritals = ['Single', 'Married', 'Divorced', 'Widowed', 'Other'];

  void msg(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  bool get under18 {
    if (dob == null) return false;
    final d = DateTime.tryParse(dob!);
    if (d == null) return false;
    final n = DateTime.now();
    var age = n.year - d.year;
    if (n.month < d.month || (n.month == d.month && n.day < d.day)) age--;
    return age < 18;
  }

  Future<void> pick(bool isDob) async {
    final current = DateTime.tryParse((isDob ? dob : anniversary) ?? '');
    final d = await showDatePicker(
      context: context,
      initialDate: current ?? DateTime(1990),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
    );
    if (d != null) setState(() => isDob ? dob = ymd(d) : anniversary = ymd(d));
  }

  Future<void> save() async {
    if (legal.text.trim().isEmpty || dob == null || mobile.text.trim().isEmpty) {
      return msg('Please fill your legal name, date of birth and mobile number.');
    }
    if (under18 && !parentOk) return msg('Please tick that your parent or guardian agrees.');
    setState(() => busy = true);
    try {
      await Api.saveProfile({
        'legal_name': legal.text.trim(),
        'initiated_name': initiated.text.trim(),
        'gender': gender,
        'dob': dob,
        'mobile': mobile.text.trim(),
        'city': city.text.trim(),
        'marital_status': marital,
        'anniversary': marital == 'Married' ? anniversary : null,
        'share_dates': shareDates,
        'allow_wishes': allowWishes,
      });
      if (!widget.first) msg('Profile saved.');
      widget.onSaved();
    } catch (e) {
      msg('$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> deleteAccount() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete my account?'),
        content: const Text('This removes your profile and program memberships for good.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete', style: TextStyle(color: Color(0xFFA52A1F)))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Api.deleteAccount();
    } catch (e) {
      return msg('$e');
    }
    await signOutEverywhere();
  }

  Widget dateField(String label, String? value, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(labelText: label),
        child: Text(value ?? 'Tap to choose', style: TextStyle(color: value == null ? muted : ink)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = ListView(padding: const EdgeInsets.all(20), children: [
      Text(widget.first ? 'Welcome! Please complete your profile' : 'My profile', style: const TextStyle(fontSize: 24, color: navy)),
      const SizedBox(height: 14),
      TextField(controller: legal, decoration: const InputDecoration(labelText: 'Legal name')),
      const SizedBox(height: 10),
      TextField(controller: initiated, decoration: const InputDecoration(labelText: 'Initiated name (if any)')),
      const SizedBox(height: 10),
      DropdownButtonFormField<String>(
        value: genders.contains(gender) ? gender : null,
        decoration: const InputDecoration(labelText: 'Gender'),
        items: [for (final g in genders) DropdownMenuItem(value: g, child: Text(g))],
        onChanged: (v) => setState(() => gender = v),
      ),
      const SizedBox(height: 10),
      dateField('Date of birth', dob, () => pick(true)),
      const SizedBox(height: 10),
      TextField(controller: mobile, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Mobile number (with country code)')),
      const SizedBox(height: 10),
      TextField(controller: city, decoration: const InputDecoration(labelText: 'City')),
      const SizedBox(height: 10),
      DropdownButtonFormField<String>(
        value: maritals.contains(marital) ? marital : null,
        decoration: const InputDecoration(labelText: 'Marital status'),
        items: [for (final m in maritals) DropdownMenuItem(value: m, child: Text(m))],
        onChanged: (v) => setState(() => marital = v),
      ),
      if (marital == 'Married') ...[
        const SizedBox(height: 10),
        dateField('Marriage anniversary', anniversary, () => pick(false)),
      ],
      if (under18)
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: parentOk,
          onChanged: (v) => setState(() => parentOk = v ?? false),
          title: const Text('My parent or guardian agrees to my using this app.'),
        ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Share my birthday and anniversary with my program'),
        value: shareDates,
        onChanged: (v) => setState(() => shareDates = v),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Let members send me wishes on WhatsApp'),
        value: allowWishes,
        onChanged: (v) => setState(() => allowWishes = v),
      ),
      const SizedBox(height: 8),
      SizedBox(
        height: 50,
        child: FilledButton(
          style: FilledButton.styleFrom(backgroundColor: marigold, foregroundColor: ink),
          onPressed: busy ? null : save,
          child: Text(busy ? 'Saving…' : 'Save profile', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        ),
      ),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        TextButton(onPressed: signOutEverywhere, child: const Text('Sign out')),
        if (!widget.first) TextButton(onPressed: deleteAccount, child: const Text('Delete my account', style: TextStyle(color: Color(0xFFA52A1F)))),
      ]),
    ]);
    return widget.first ? Scaffold(body: SafeArea(child: body)) : body;
  }
}
