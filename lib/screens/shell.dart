import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:dmp/core/api.dart';
import 'package:dmp/screens/home.dart';
import 'package:dmp/screens/sadhana_card.dart';
import 'package:dmp/core/i18n.dart';
import 'package:dmp/main.dart';
import 'package:dmp/screens/profile.dart';
import 'package:dmp/screens/programs.dart';
import 'package:dmp/screens/progress.dart';
import 'package:dmp/core/settings.dart';
import 'package:dmp/ui/ui.dart';

export 'package:dmp/screens/profile.dart';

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
    final guestOnly = isPreacher && approved.isEmpty && !isStaff;

    Widget profile() => ProfileScreen(user: user, first: false, onSaved: widget.reload, programs: programs, isSuper: isStaff);
    final pages = guestOnly
        ? <Widget>[Tr(() => PreacherHome(user: user)), Tr(profile)]
        : <Widget>[
            Tr(() => HomeTab(user: user, programs: approved, goPrograms: () => setState(() => index = 1), onChanged: widget.reload, profileComplete: widget.profileComplete)),
            Tr(() => ProgramsTab(onChanged: widget.reload, profileComplete: widget.profileComplete)),
            Tr(() => SadhanaHome()),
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
      SessionsCard(future: Api.mySessions(), alwaysShow: true),
    ]);
  }
}

class SessionsCard extends StatelessWidget {
  final Future<Map<String, dynamic>> future;
  final bool alwaysShow;
  const SessionsCard({required this.future, this.alwaysShow = false});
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
