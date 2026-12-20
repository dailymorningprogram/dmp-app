import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:dmp/admin/admin_tools.dart';
import 'package:dmp/core/api.dart';
import 'package:dmp/core/i18n.dart';
import 'package:dmp/main.dart';
import 'package:dmp/admin/manage.dart';
import 'package:dmp/screens/notifications.dart';
import 'package:dmp/ui/ui.dart';

// The button next to Settings, only for Admins and the Super Admin.
class ManageButton extends StatelessWidget {
  const ManageButton({super.key});
  @override
  Widget build(BuildContext context) {
    if (!isStaff) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: RoundBtn(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ManageScreen())),
        child: Icon(Icons.admin_panel_settings_outlined, size: 22, color: ink),
      ),
    );
  }
}

// One place for everything an Admin or the Super Admin manages.
class ManageScreen extends StatelessWidget {
  const ManageScreen({super.key});

  Widget tile(BuildContext context, IconData icon, String title, String sub, Widget Function() page) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        leading: CircleAvatar(backgroundColor: cream, child: Icon(icon, color: titleInk)),
        title: Text(t(title), style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(t(sub), style: TextStyle(color: muted, fontSize: 13)),
        trailing: Icon(Icons.chevron_right, color: muted),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page())),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Tr(() => DmpPage(
          back: t('Home'),
          title: t('Manage'),
          children: [
            tile(context, Icons.campaign_outlined, 'Announcements', 'Messages shown on Home, with a picture and nominations. They disappear on their date.', () => const AnnouncementsScreen()),
            tile(context, Icons.notifications_active_outlined, 'Send notification', 'A message to chosen people. It reaches the bell list and phone push.', () => const SendScreen()),
            tile(context, Icons.record_voice_over_outlined, 'Guest teachers', 'Add Preachers and see everyone who can take a class.', () => const PreachersScreen()),
            tile(context, Icons.event_note_outlined, 'Programs', 'Create a program, change its name and description.', () => const ProgramsAdminScreen()),
            if (isSuperAdmin) tile(context, Icons.shield_outlined, 'Admins', 'Appoint or remove Admins.', () => const AdminsScreen()),
            if (isSuperAdmin) tile(context, Icons.science_outlined, 'Sample data', 'Fill the test learners and testers with sample data.', () => const SampleDataScreen()),
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(14)),
              child: ListTile(
                leading: CircleAvatar(backgroundColor: cream, child: Icon(Icons.bar_chart_outlined, color: muted)),
                title: Text(t('Reports'), style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(t('Coming soon'), style: TextStyle(color: muted, fontSize: 13)),
              ),
            ),
          ],
        ));
  }
}

// Admins: all programs, with New program and Edit details.
class ProgramsAdminScreen extends StatefulWidget {
  const ProgramsAdminScreen({super.key});
  @override
  State<ProgramsAdminScreen> createState() => _ProgramsAdminScreenState();
}

class _ProgramsAdminScreenState extends State<ProgramsAdminScreen> {
  late Future<Map<String, dynamic>> _future = Api.homePrograms();

  @override
  Widget build(BuildContext context) {
    return DmpPage(
      back: t('Manage'),
      title: t('Programs'),
      children: [
        SizedBox(
          height: 46,
          child: FilledButton.icon(
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NewProgramScreen()));
              if (mounted) setState(() => _future = Api.homePrograms());
            },
            icon: const Icon(Icons.add),
            label: Text(t('New program')),
          ),
        ),
        const SizedBox(height: 12),
        FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) return const LinearProgressIndicator();
            if (s.hasError) return ErrorCard('${s.error}', onRetry: () => setState(() => _future = Api.homePrograms()));
            final list = (s.data!['programs'] as List).cast<Map<String, dynamic>>();
            return Column(children: [
              for (final p in list)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
                  decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(14)),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(p['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                        Text(t(p['visibility'] == 'private' ? 'By invitation' : 'Open for all'), style: TextStyle(color: muted, fontSize: 13)),
                      ]),
                    ),
                    IconButton(
                      tooltip: t('Edit details'),
                      icon: Icon(Icons.edit_outlined, color: muted),
                      onPressed: () async {
                        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EditProgramScreen(programId: p['id'] as int)));
                        if (mounted) setState(() => _future = Api.homePrograms());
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

// A read-only compilation of one person's details (for managers, caretakers of that learner, and admins).
class ViewProfileScreen extends StatefulWidget {
  final int programId;
  final int userId;
  const ViewProfileScreen({super.key, required this.programId, required this.userId});
  @override
  State<ViewProfileScreen> createState() => _ViewProfileScreenState();
}

class _ViewProfileScreenState extends State<ViewProfileScreen> {
  late Future<Map<String, dynamic>> _future = Api.memberProfile(widget.programId, widget.userId);

  Widget row(IconData i, String label, dynamic v) {
    final text = (v ?? '').toString().trim();
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(i, size: 19, color: muted),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(color: muted, fontSize: 12.5)),
            Text(text, style: const TextStyle(fontSize: 15.5)),
          ]),
        ),
      ]),
    );
  }

  String _date(dynamic v) {
    final d = DateTime.tryParse((v ?? '').toString());
    if (d == null) return '';
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${d.day} ${m[d.month - 1]} ${d.year}';
  }

  String _age(dynamic v) {
    final d = DateTime.tryParse((v ?? '').toString());
    if (d == null) return '';
    final n = DateTime.now();
    var a = n.year - d.year;
    if (n.month < d.month || (n.month == d.month && n.day < d.day)) a--;
    return '$a';
  }

  @override
  Widget build(BuildContext context) {
    return DmpPage(
      back: t('Participants'),
      title: t('Profile'),
      children: [
        FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) return const LinearProgressIndicator();
            if (s.hasError) return ErrorCard('${s.error}', onRetry: () => setState(() => _future = Api.memberProfile(widget.programId, widget.userId)));
            final p = (s.data!['profile'] as Map).cast<String, dynamic>();
            final phone = (p['phone'] ?? '').toString();
            final place = [p['city'], p['state'], p['pincode'], p['country']].where((e) => (e ?? '').toString().isNotEmpty).join(', ');
            final role = p['role'] == 'manager' ? 'Program Manager' : p['role'] == 'caretaker' ? 'Caretaker' : 'Learner';
            return card(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Center(
                  child: Column(children: [
                    Avatar(userId: p['id'] as int, name: (p['legal_name'] ?? '').toString(), hasPhoto: p['has_photo'] == true, size: 84),
                    const SizedBox(height: 8),
                    Text(((p['initiated_name'] ?? '').toString().isNotEmpty ? p['initiated_name'] : p['legal_name']).toString(), textAlign: TextAlign.center, style: heading(22)),
                    Text(t(role), style: TextStyle(color: titleInk, fontWeight: FontWeight.w700)),
                  ]),
                ),
                const SizedBox(height: 10),
                row(Icons.badge_outlined, t('Legal name'), p['legal_name']),
                row(Icons.person_outline, t('Gender'), p['gender']),
                row(Icons.cake_outlined, t('Date of birth'), _date(p['dob']).isEmpty ? '' : '${_date(p['dob'])}  (${_age(p['dob'])} ${t('years')})'),
                row(Icons.favorite_border, t('Marriage anniversary'), _date(p['anniversary'])),
                row(Icons.phone_outlined, t('Mobile'), phone.isEmpty ? '' : '+$phone'),
                row(Icons.mail_outline, t('Email'), p['email']),
                row(Icons.home_outlined, t('Address'), p['address']),
                row(Icons.location_on_outlined, t('City, state and country'), place),
                row(Icons.work_outline, t('Occupation'), p['occupation']),
                row(Icons.self_improvement, t('Committed rounds'), (p['committed_rounds'] ?? 0) == 0 ? '' : p['committed_rounds']),
                row(Icons.event_available_outlined, t('Joined this program'), _date(p['joined'])),
                row(Icons.support_agent, t('Caretaker'), p['caretaker_name']),
                if (phone.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(children: [
                    FilledButton.icon(onPressed: () => launchUrl(Uri.parse('tel:+$phone')), icon: const Icon(Icons.call, size: 18), label: Text(t('Call'))),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(onPressed: () => launchUrl(Uri.parse('https://wa.me/$phone'), mode: LaunchMode.externalApplication), icon: const Icon(Icons.chat_bubble_outline, size: 18), label: const Text('WhatsApp')),
                  ]),
                ],
              ]),
            );
          },
        ),
      ],
    );
  }
}


// Who left or was removed from a program, and why (managers and admins).
class PastMembersScreen extends StatelessWidget {
  final int programId;
  final String name;
  const PastMembersScreen({super.key, required this.programId, required this.name});

  String _date(dynamic v) {
    final d = DateTime.tryParse((v ?? '').toString());
    if (d == null) return '';
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final l = d.toLocal();
    return '${l.day} ${m[l.month - 1]} ${l.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ground,
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          BackRow(name),
          Text(t('Left or removed'), style: heading(24)),
          const SizedBox(height: 4),
          Text(t('Kept for one year, then deleted.'), style: TextStyle(color: muted, fontSize: 14)),
          const SizedBox(height: 12),
          FutureBuilder<Map<String, dynamic>>(
            future: Api.pastMembers(programId),
            builder: (c, s) {
              if (s.connectionState != ConnectionState.done) return const LinearProgressIndicator();
              if (s.hasError) return Text('${s.error}');
              final list = (s.data!['past'] as List).cast<Map<String, dynamic>>();
              if (list.isEmpty) return card(child: Text(t('Nobody has left yet.')));
              return card(
                child: Column(children: [
                  for (var i = 0; i < list.length; i++)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(border: i == list.length - 1 ? null : Border(bottom: BorderSide(color: hairline))),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text((list[i]['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                        Text('${list[i]['status'] == 'removed' ? t('Removed') : t('Left')} · ${_date(list[i]['when'])}', style: TextStyle(color: titleInk, fontSize: 13.5, fontWeight: FontWeight.w600)),
                        if ((list[i]['reason'] ?? '').toString().isNotEmpty)
                          Padding(padding: const EdgeInsets.only(top: 2), child: Text('${t('Reason')}: ${list[i]['reason']}', style: TextStyle(color: muted, fontSize: 14))),
                      ]),
                    ),
                ]),
              );
            },
          ),
        ]),
      ),
    );
  }
}
