import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart';
import 'i18n.dart';
import 'main.dart';
import 'profile.dart';
import 'programs.dart';
import 'progress.dart';
import 'settings.dart';
import 'ui.dart';

export 'profile.dart';

// The main app: five tabs at the bottom, as in the prototype.
class Shell extends StatefulWidget {
  final Map<String, dynamic> data;
  final VoidCallback reload;
  final bool profileComplete;
  const Shell({super.key, required this.data, required this.reload, required this.profileComplete});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    final user = widget.data['user'] as Map<String, dynamic>;
    final programs = (widget.data['programs'] as List).cast<Map<String, dynamic>>();
    final approved = programs.where((p) => p['status'] == 'approved').toList();
    // A guest teacher with no programs only sees their own classes and their profile.
    final guestOnly = isPreacher && approved.isEmpty && !isSuperAdmin;

    Widget profile() => ProfileScreen(user: user, first: false, onSaved: widget.reload, programs: programs, isSuper: isSuperAdmin);
    final pages = guestOnly
        ? <Widget>[Tr(() => PreacherHome(user: user)), Tr(profile)]
        : <Widget>[
            Tr(() => HomeTab(user: user, programs: approved, goPrograms: () => setState(() => index = 1), onChanged: widget.reload, profileComplete: widget.profileComplete)),
            Tr(() => ProgramsTab(onChanged: widget.reload, profileComplete: widget.profileComplete)),
            Tr(() => SadhanaTab()),
            Tr(() => LeaderboardTab()),
            Tr(profile),
          ];
    if (index >= pages.length) index = 0;
    return Scaffold(
      body: SafeArea(child: IndexedStack(index: index, children: pages)),
      bottomNavigationBar: ValueListenableBuilder<String>(
        valueListenable: lang,
        builder: (c, l, _) => DmpNavBar(
          items: guestOnly
              ? [NavItem(t('Home'), (x) => Icon(Icons.home_outlined, size: 24, color: x)), NavItem(t('Profile'), (x) => Icon(Icons.person_outline, size: 24, color: x))]
              : [
                  NavItem(t('Home'), (x) => Icon(Icons.home_outlined, size: 24, color: x)),
                  NavItem(t('Programs'), (x) => Icon(Icons.menu_book_outlined, size: 24, color: x)),
                  NavItem(t('Sadhana'), (x) => SadhanaIcon(size: 24, color: x)),
                  NavItem(t('Leaderboard'), (x) => Icon(Icons.emoji_events_outlined, size: 24, color: x)),
                  NavItem(t('Profile'), (x) => Icon(Icons.person_outline, size: 24, color: x)),
                ],
          index: index,
          onTap: (i) => setState(() => index = i),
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
      padding: EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TabHeader(t(title)),
        SizedBox(height: 16),
        card(child: Text('${t('Coming soon')}\n\n$note', style: TextStyle(color: muted, fontSize: 15, height: 1.4))),
      ]),
    );
  }
}

void zoomSoon(BuildContext context) =>
    toast(context, 'Joining Zoom inside the app comes in the next update.');

String _firstName(Map<String, dynamic> user) {
  final n = ((user['initiated_name'] ?? '').toString().isNotEmpty ? user['initiated_name'] : user['legal_name'] ?? '').toString().trim();
  return n.isEmpty ? '' : n.split(' ').first;
}

int _mins(String hhmm) {
  final p = hhmm.split(':');
  return int.parse(p[0]) * 60 + int.parse(p[1]);
}

String _clock(String hhmm) => '${int.parse(hhmm.split(':')[0])}:${hhmm.split(':')[1]}';

// ---------- Home ----------
class HomeTab extends StatefulWidget {
  final Map<String, dynamic> user;
  final List<Map<String, dynamic>> programs;
  final VoidCallback goPrograms;
  final VoidCallback onChanged;
  final bool profileComplete;
  const HomeTab({super.key, required this.user, required this.programs, required this.goPrograms, required this.onChanged, required this.profileComplete});
  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  int selected = 0;
  final Map<int, Future<Map<String, dynamic>>> _cache = {};
  late final Future<Map<String, dynamic>> _celebrations = Api.celebrations();
  late final Future<Map<String, dynamic>>? _sessions = isPreacher ? Api.mySessions() : null;
  late Future<Map<String, dynamic>> _all = Api.programs();

  Future<void> joinProgram(int id) async {
    if (!widget.profileComplete) return toast(context, 'Please complete your profile first (Profile tab).');
    try {
      await Api.join(id);
      setState(() => _all = Api.programs());
      widget.onChanged();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  // Programs the person has not joined yet, with a button to join.
  Widget _newPrograms() {
    if (isSuperAdmin) return const SizedBox.shrink();
    return FutureBuilder<Map<String, dynamic>>(
      future: _all,
      builder: (c, s) {
        if (!s.hasData) return const SizedBox.shrink();
        final list = (s.data!['programs'] as List).cast<Map<String, dynamic>>().where((p) => p['status'] != 'approved').toList();
        if (list.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: card(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('New programs you can join'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 4),
              for (final p in list)
                Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(p['name'].toString(), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        Text(t(p['visibility'] == 'public' ? 'Open to all' : 'By approval'), style: TextStyle(color: muted, fontSize: 12.5)),
                      ]),
                    ),
                    if (p['status'] == 'pending')
                      Text(t('Awaiting approval'), style: const TextStyle(color: Color(0xFF8A5A00), fontWeight: FontWeight.w700, fontSize: 13))
                    else if (p['status'] == 'declined')
                      Text(t('Declined'), style: TextStyle(color: muted, fontSize: 13))
                    else
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: marigold, foregroundColor: const Color(0xFF1B1D29), minimumSize: const Size(0, 38)),
                        onPressed: () => joinProgram(p['id'] as int),
                        child: Text(t(p['visibility'] == 'public' ? 'Join' : 'Request to join')),
                      ),
                  ]),
                ),
            ]),
          ),
        );
      },
    );
  }

  Future<Map<String, dynamic>> schedule(int id) {
    final today = ymd(DateTime.now());
    return _cache.putIfAbsent(id, () => Api.schedule(id, today, today));
  }

  @override
  Widget build(BuildContext context) {
    final programs = widget.programs;
    if (selected >= programs.length) selected = 0;
    final name = _firstName(widget.user);
    return ListView(padding: EdgeInsets.fromLTRB(20, 16, 20, 20), children: [
      TabHeader('${t('Hare Krishna')}${name.isEmpty ? '' : ', $name'}', size: 21, subtitle: '${t(greeting())} · ${todayLabel()}'),
      SizedBox(height: 12),
      if (_sessions != null) _SessionsCard(future: _sessions!),
      if (programs.isEmpty)
        card(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('You have not joined a program yet.', style: TextStyle(fontSize: 15)),
            SizedBox(height: 10),
            FilledButton(onPressed: widget.goPrograms, child: Text(t('Programs'))),
          ]),
        )
      else ...[
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (var i = 0; i < programs.length; i++) Pill(programs[i]['name'].toString(), i == selected, () => setState(() => selected = i)),
        ]),
        SizedBox(height: 12),
        FutureBuilder<Map<String, dynamic>>(
          future: schedule(programs[selected]['id'] as int),
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) return Padding(padding: EdgeInsets.all(20), child: LinearProgressIndicator());
            if (s.hasError) return card(child: Text('${s.error}', style: TextStyle(color: muted)));
            final items = (s.data!['items'] as List).cast<Map<String, dynamic>>();
            return _TodayBlock(items: items);
          },
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () {
              final p = programs[selected];
              Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ProgramPage(id: p['id'] as int, name: p['name'].toString(), canManage: isSuperAdmin || p['role'] == 'manager')));
            },
            child: Text('${t('Open')} ${programs[selected]['name']} ›'),
          ),
        ),
      ],
      _newPrograms(),
      SizedBox(height: 12),
      FutureBuilder<Map<String, dynamic>>(
        future: _celebrations,
        builder: (c, s) {
          if (!s.hasData) return SizedBox.shrink();
          final items = (s.data!['items'] as List).cast<Map<String, dynamic>>();
          if (items.isEmpty) return SizedBox.shrink();
          return card(
            color: cream,
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: EdgeInsets.only(top: 6), child: Text(t('Birthdays and anniversaries'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
              for (final i in items) _CelebrationRow(item: i),
            ]),
          );
        },
      ),
    ]);
  }
}

class _TodayBlock extends StatelessWidget {
  final List<Map<String, dynamic>> items;
  const _TodayBlock({required this.items});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return card(child: Text(t('Nothing scheduled today.'), style: TextStyle(color: muted, fontSize: 15)));
    final now = nowIn(330); // class times are in India time
    final nowMin = now.hour * 60 + now.minute;
    // Index of the segment happening now, and the next one.
    var current = -1;
    for (var i = 0; i < items.length; i++) {
      final start = _mins(items[i]['start_time'].toString());
      final end = i + 1 < items.length ? _mins(items[i + 1]['start_time'].toString()) : start + 45;
      if (nowMin >= start && nowMin < end) current = i;
    }
    final next = items.indexWhere((e) => _mins(e['start_time'].toString()) > nowMin);
    final show = current >= 0 ? current : next;
    final live = current >= 0;
    Widget top = const SizedBox.shrink();
    if (show >= 0) {
      final it = items[show];
      final start = it['start_time'].toString();
      final end = show + 1 < items.length ? items[show + 1]['start_time'].toString() : null;
      top = Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(live ? '${t('Live now').toUpperCase()} · ${_clock(start)}${end == null ? '' : '–${_clock(end)}'} IST' : '${t('Next').toUpperCase()} · ${_clock(start)} IST',
              style: TextStyle(fontSize: 13, color: marigold, fontWeight: FontWeight.w700)),
          SizedBox(height: 4),
          Text(it['segment'].toString(), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white)),
          if ((it['taker'] ?? '').toString().isNotEmpty) Text(it['taker'].toString(), style: TextStyle(fontSize: 14, color: Color(0xFFD9DCEC))),
          SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: marigold, foregroundColor: ink, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: () => zoomSoon(context),
              child: Text(t('Join now'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
          ),
        ]),
      );
    }
    return Column(children: [
      top,
      SizedBox(height: 12),
      card(
        padding: EdgeInsets.symmetric(horizontal: 18, vertical: 4),
        child: Column(children: [
          for (var i = 0; i < items.length; i++)
            Container(
              padding: EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(border: i == items.length - 1 ? null : Border(bottom: BorderSide(color: hairline))),
              child: Row(children: [
                Expanded(
                  child: Text('${_clock(items[i]['start_time'].toString())} ${t(items[i]['segment'].toString())}',
                      style: TextStyle(fontSize: 14, fontWeight: i == current ? FontWeight.w700 : FontWeight.w400)),
                ),
                Text(
                  i == current ? t('Now') : (i < current || (current < 0 && _mins(items[i]['start_time'].toString()) < nowMin)) ? t('Done') : t('Upcoming'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: i == current ? Color(0xFF8A5A00) : (i < current || (current < 0 && _mins(items[i]['start_time'].toString()) < nowMin)) ? Color(0xFF1E6B45) : muted,
                  ),
                ),
              ]),
            ),
        ]),
      ),
    ]);
  }
}

class _CelebrationRow extends StatelessWidget {
  final Map<String, dynamic> item;
  const _CelebrationRow({required this.item});
  @override
  Widget build(BuildContext context) {
    final birthday = item['type'] == 'birthday';
    final phone = item['phone']?.toString();
    final away = (item['days_away'] as num?)?.toInt() ?? 0;
    final name = item['name'].toString();
    final first = name.trim().split(' ').first;
    final text = birthday
        ? 'Hare Krishna $first! Wishing you a very happy Krishna conscious birthday! May Lord Krishna shower His blessings on you always.'
        : 'Hare Krishna $first! Wishing you a very happy Krishna conscious marriage anniversary! May Radha Krishna bless your family.';
    final kind = t(birthday ? 'Birthday' : 'Anniversary');
    final when = away == 0 ? t('Today') : '${dayShort(item['date'].toString())} · ${t('In')} $away ${t('days')}';
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        Avatar(userId: (item['id'] as num?)?.toInt() ?? 0, name: name, hasPhoto: item['has_photo'] == 1 || item['has_photo'] == true, size: 38),
        SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text('${birthday ? '🎂' : '💐'} $kind · $when', style: TextStyle(fontSize: 12.5, color: muted)),
          ]),
        ),
        if (phone != null && away == 0)
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Color(0xFF0F7A40), foregroundColor: Colors.white, minimumSize: Size(0, 38)),
            onPressed: () => launchUrl(Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication),
            icon: Icon(Icons.chat_bubble_outline, size: 18),
            label: Text(t('Send wishes')),
          ),
      ]),
    );
  }
}

// ---------- Guest teacher (Preacher) ----------
class PreacherHome extends StatelessWidget {
  final Map<String, dynamic> user;
  const PreacherHome({super.key, required this.user});
  @override
  Widget build(BuildContext context) {
    final name = _firstName(user);
    return ListView(padding: EdgeInsets.fromLTRB(20, 16, 20, 20), children: [
      TabHeader('${t('Hare Krishna')}${name.isEmpty ? '' : ', $name'}', size: 21),
      SizedBox(height: 12),
      _SessionsCard(future: Api.mySessions(), alwaysShow: true),
    ]);
  }
}

class _SessionsCard extends StatelessWidget {
  final Future<Map<String, dynamic>> future;
  final bool alwaysShow;
  const _SessionsCard({required this.future, this.alwaysShow = false});
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: future,
      builder: (c, s) {
        if (s.connectionState != ConnectionState.done) return alwaysShow ? LinearProgressIndicator() : SizedBox.shrink();
        if (s.hasError) return alwaysShow ? card(child: Text('${s.error}')) : SizedBox.shrink();
        final list = (s.data!['sessions'] as List).cast<Map<String, dynamic>>();
        if (list.isEmpty && !alwaysShow) return SizedBox.shrink();
        return Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: card(
            color: navy,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('Your sessions'), style: TextStyle(color: marigold, fontWeight: FontWeight.w700, fontSize: 15)),
              SizedBox(height: 8),
              if (list.isEmpty) Text('You have no classes scheduled in the next two weeks.', style: TextStyle(color: Color(0xFFD9DCEC))),
              for (final i in list)
                Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${i['day']} · ${_clock(i['start_time'].toString())}', style: TextStyle(color: Color(0xFFD9DCEC), fontSize: 13)),
                        Text(i['segment'].toString(), style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                        Text(i['program'].toString(), style: TextStyle(color: Color(0xFFD9DCEC), fontSize: 13)),
                      ]),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: marigold, foregroundColor: ink),
                      onPressed: () => zoomSoon(context),
                      child: Text(t('Join')),
                    ),
                  ]),
                ),
            ]),
          ),
        );
      },
    );
  }
}
