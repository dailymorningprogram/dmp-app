import 'package:flutter/material.dart';

import 'api.dart';
import 'i18n.dart';
import 'main.dart';
import 'ui.dart';

// Announcements the person has posted (Admins and Super Admin see all).
class AnnouncementsScreen extends StatefulWidget {
  const AnnouncementsScreen({super.key});
  @override
  State<AnnouncementsScreen> createState() => _AnnouncementsScreenState();
}

class _AnnouncementsScreenState extends State<AnnouncementsScreen> {
  late Future<Map<String, dynamic>> _future = Api.manageAnnouncements();

  Future<void> _delete(int id) async {
    try {
      await Api.deleteAnnouncement(id);
      setState(() => _future = Api.manageAnnouncements());
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('Announcements')), backgroundColor: ground),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (s.hasError) return Padding(padding: const EdgeInsets.all(20), child: ErrorCard('${s.error}', onRetry: () => setState(() => _future = Api.manageAnnouncements())));
          final list = (s.data!['announcements'] as List).cast<Map<String, dynamic>>();
          return ListView(padding: const EdgeInsets.all(20), children: [
            SizedBox(
              height: 48,
              child: FilledButton.icon(
                onPressed: () async {
                  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AnnouncementForm()));
                  if (mounted) setState(() => _future = Api.manageAnnouncements());
                },
                icon: const Icon(Icons.campaign_outlined),
                label: Text(t('New announcement')),
              ),
            ),
            const SizedBox(height: 14),
            if (list.isEmpty) Text(t('No announcements yet.'), style: TextStyle(color: muted)),
            for (final a in list)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(14)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(a['program'] == null ? t('Everyone') : a['program'].toString(), style: TextStyle(fontSize: 12.5, color: muted, fontWeight: FontWeight.w700)),
                      if ((a['title'] ?? '').toString().isNotEmpty) Text(a['title'].toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                      Text(a['body'].toString(), style: const TextStyle(fontSize: 14.5, height: 1.3)),
                      const SizedBox(height: 4),
                      Text(
                        a['expired'] == true ? '${t('Expired')} ${a['expires_on']}' : '${t('Shown until')} ${a['expires_on']}',
                        style: TextStyle(fontSize: 12.5, color: a['expired'] == true ? const Color(0xFFC0392B) : muted),
                      ),
                    ]),
                  ),
                  IconButton(onPressed: () => _delete(a['id'] as int), icon: Icon(Icons.delete_outline, color: muted)),
                ]),
              ),
          ]);
        },
      ),
    );
  }
}

class AnnouncementForm extends StatefulWidget {
  final int? programId;
  const AnnouncementForm({super.key, this.programId});
  @override
  State<AnnouncementForm> createState() => _AnnouncementFormState();
}

class _AnnouncementFormState extends State<AnnouncementForm> {
  late Future<Map<String, dynamic>> _programs = Api.homePrograms();
  final title = TextEditingController();
  final body = TextEditingController();
  late int target = widget.programId ?? (isStaff ? 0 : -1);
  DateTime expires = DateTime.now().add(const Duration(days: 7));
  bool notify = false;
  bool busy = false;

  @override
  void dispose() {
    title.dispose();
    body.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final d = await showDatePicker(
      context: context,
      initialDate: expires,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d != null) setState(() => expires = d);
  }

  Future<void> _send() async {
    if (body.text.trim().isEmpty) return toast(context, t('Please write the message.'));
    if (target < 0) return toast(context, t('Please choose who should see it.'));
    setState(() => busy = true);
    try {
      final r = await Api.postAnnouncement({
        'program_id': target == 0 ? null : target,
        'title': title.text.trim(),
        'body': body.text.trim(),
        'expires_on': ymd(expires),
        'notify': notify,
      });
      if (!mounted) return;
      toast(context, notify ? '${t('Posted')} · ${r['notified']} ${t('notified')}' : t('Posted'));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        toast(context, '$e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('New announcement')), backgroundColor: ground),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _programs,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (s.hasError) return Padding(padding: const EdgeInsets.all(20), child: ErrorCard('${s.error}'));
          final mine = (s.data!['programs'] as List).cast<Map<String, dynamic>>().where((p) => p['manages'] == true).toList();
          if (target > 0 && !mine.any((p) => p['id'] == target)) target = mine.isEmpty ? -1 : mine.first['id'] as int;
          if (target == -1 && mine.isNotEmpty) target = mine.first['id'] as int;
          return ListView(padding: const EdgeInsets.all(20), children: [
            DropdownButtonFormField<int>(
              value: target < 0 ? null : target,
              decoration: InputDecoration(labelText: t('Who should see it')),
              items: [
                if (isStaff) DropdownMenuItem<int>(value: 0, child: Text(t('Everyone (top of Home)'))),
                for (final p in mine) DropdownMenuItem<int>(value: p['id'] as int, child: Text(p['name'].toString())),
              ],
              onChanged: (v) => setState(() => target = v ?? -1),
            ),
            const SizedBox(height: 12),
            TextField(controller: title, maxLength: 120, decoration: InputDecoration(labelText: t('Heading (optional)'))),
            TextField(controller: body, maxLines: 4, maxLength: 600, decoration: InputDecoration(labelText: '${t('Message')} *')),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _pick,
              icon: const Icon(Icons.event),
              label: Text('${t('Show until')} ${ymd(expires)}'),
            ),
            Text(t('After this day the message disappears by itself.'), style: TextStyle(color: muted, fontSize: 13)),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: notify,
              onChanged: (v) => setState(() => notify = v ?? false),
              title: Text(t('Also send as a notification')),
              controlAffinity: ListTileControlAffinity.leading,
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 50,
              child: FilledButton(onPressed: busy ? null : _send, child: Text(busy ? '…' : t('Post'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
            ),
          ]);
        },
      ),
    );
  }
}

// Super Admin only: who are the Admins.
class AdminsScreen extends StatefulWidget {
  const AdminsScreen({super.key});
  @override
  State<AdminsScreen> createState() => _AdminsScreenState();
}

class _AdminsScreenState extends State<AdminsScreen> {
  late Future<Map<String, dynamic>> _future = Api.admins();
  final email = TextEditingController();

  @override
  void dispose() {
    email.dispose();
    super.dispose();
  }

  Future<void> _set(String e, bool on) async {
    try {
      await Api.setAdmin(e, on);
      email.clear();
      setState(() => _future = Api.admins());
    } catch (err) {
      if (mounted) toast(context, '$err');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('Admins')), backgroundColor: ground),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (s.hasError) return Padding(padding: const EdgeInsets.all(20), child: ErrorCard('${s.error}', onRetry: () => setState(() => _future = Api.admins())));
          final list = (s.data!['admins'] as List).cast<Map<String, dynamic>>();
          return ListView(padding: const EdgeInsets.all(20), children: [
            Text(t('Admins can see and set everything except who the Admins are.'), style: TextStyle(color: muted, fontSize: 14)),
            const SizedBox(height: 12),
            TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(labelText: t('Email of the person (they must have signed in once)'))),
            const SizedBox(height: 8),
            SizedBox(height: 46, child: FilledButton(onPressed: () => _set(email.text.trim(), true), child: Text(t('Make Admin')))),
            const SizedBox(height: 16),
            for (final a in list)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(((a['initiated_name'] ?? '').toString().isNotEmpty ? a['initiated_name'] : a['legal_name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text((a['email'] ?? '').toString(), style: TextStyle(color: muted, fontSize: 13)),
                    ]),
                  ),
                  TextButton(onPressed: () => _set(a['email'].toString(), false), child: Text(t('Remove'))),
                ]),
              ),
            if (list.isEmpty) Text(t('No Admins yet.'), style: TextStyle(color: muted)),
          ]);
        },
      ),
    );
  }
}
