import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:dmp/core/api.dart';
import 'package:dmp/core/i18n.dart';
import 'package:dmp/main.dart';
import 'package:dmp/ui/ui.dart';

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
                      if (a['has_image'] == true)
                        Padding(padding: const EdgeInsets.only(top: 6), child: AnnImage(id: a['id'] as int, height: 90)),
                      if (a['nominations'] == true)
                        TextButton.icon(
                          style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 36)),
                          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => NominationsScreen(id: a['id'] as int))),
                          icon: const Icon(Icons.how_to_reg_outlined, size: 18),
                          label: Text('${t('Nominations')} (${a['nominee_count'] ?? 0})'),
                        ),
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
  bool nominations = false;
  final question = TextEditingController();
  String? imageData;
  Uint8List? imageBytes;

  @override
  void dispose() {
    title.dispose();
    body.dispose();
    question.dispose();
    super.dispose();
  }

  Future<void> _image() async {
    try {
      final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 900, maxHeight: 900, imageQuality: 70);
      if (f == null) return;
      final bytes = await f.readAsBytes();
      if (bytes.length > 300000) return toast(context, t('That image is too large. Please choose a smaller one.'));
      setState(() {
        imageBytes = bytes;
        imageData = base64Encode(bytes);
      });
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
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
        'image_data': imageData,
        'nominations': nominations,
        'nomination_question': question.text.trim(),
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
            const SizedBox(height: 8),
            if (imageBytes != null)
              ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(imageBytes!, height: 140, width: double.infinity, fit: BoxFit.cover)),
            Row(children: [
              OutlinedButton.icon(onPressed: _image, icon: const Icon(Icons.image_outlined), label: Text(imageBytes == null ? t('Add a picture (optional)') : t('Change picture'))),
              if (imageBytes != null) TextButton(onPressed: () => setState(() {
                    imageBytes = null;
                    imageData = null;
                  }), child: Text(t('Remove'))),
            ]),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: nominations,
              onChanged: (v) => setState(() => nominations = v ?? false),
              title: Text(t('Ask for nominations')),
              subtitle: Text(t('Learners can tap Nominate me until the date above.')),
              controlAffinity: ListTileControlAffinity.leading,
            ),
            if (nominations) TextField(controller: question, maxLength: 160, decoration: InputDecoration(labelText: t('What are they nominating for? (optional)'))),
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


// A small picture belonging to an announcement (fetched with the person's sign-in).
class AnnImage extends StatelessWidget {
  final int id;
  final double? height;
  const AnnImage({super.key, required this.id, this.height});
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: Api.announcementImage(id),
      builder: (c, s) {
        if (s.data == null) return SizedBox(height: height ?? 40);
        return ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(s.data!, height: height, width: double.infinity, fit: height == null ? BoxFit.fitWidth : BoxFit.cover));
      },
    );
  }
}

// The full announcement: picture, message, and the Nominate button when nominations are open.
void showAnnouncement(BuildContext context, Map<String, dynamic> a, {VoidCallback? onChanged}) {
  showDialog<void>(
    context: context,
    builder: (ctx) => _AnnouncementDialog(a: a, onChanged: onChanged),
  );
}

class _AnnouncementDialog extends StatefulWidget {
  final Map<String, dynamic> a;
  final VoidCallback? onChanged;
  const _AnnouncementDialog({required this.a, this.onChanged});
  @override
  State<_AnnouncementDialog> createState() => _AnnouncementDialogState();
}

class _AnnouncementDialogState extends State<_AnnouncementDialog> {
  late bool done = widget.a['i_nominated'] == true;
  bool busy = false;

  Future<void> _nominate() async {
    final note = TextEditingController();
    final q = (widget.a['nomination_question'] ?? '').toString();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('Nominate me')),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (q.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(q)),
          TextField(controller: note, maxLength: 300, maxLines: 3, decoration: InputDecoration(labelText: t('A note for the organiser (optional)'))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('Nominate me'))),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => busy = true);
    try {
      await Api.nominate(widget.a['id'] as int, note.text.trim());
      widget.a['i_nominated'] = true;
      widget.onChanged?.call();
      if (mounted) setState(() {
            done = true;
            busy = false;
          });
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        toast(context, '$e');
      }
    }
  }

  Future<void> _withdraw() async {
    setState(() => busy = true);
    try {
      await Api.unnominate(widget.a['id'] as int);
      widget.a['i_nominated'] = false;
      widget.onChanged?.call();
      if (mounted) setState(() {
            done = false;
            busy = false;
          });
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        toast(context, '$e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.a;
    final title = (a['title'] ?? '').toString();
    final q = (a['nomination_question'] ?? '').toString();
    return AlertDialog(
      title: Text(title.isEmpty ? t('Announcement') : title),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (a['has_image'] == true) Padding(padding: const EdgeInsets.only(bottom: 10), child: AnnImage(id: a['id'] as int)),
          Text(a['body'].toString()),
          if (a['nominations'] == true) ...[
            const SizedBox(height: 14),
            if (q.isNotEmpty) Text(q, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            if (done) ...[
              Text('✓ ${t('You have nominated yourself.')}', style: const TextStyle(color: Color(0xFF1E6B45), fontWeight: FontWeight.w700)),
              TextButton(onPressed: busy ? null : _withdraw, child: Text(t('Withdraw my nomination'))),
            ] else
              SizedBox(width: double.infinity, height: 44, child: FilledButton(onPressed: busy ? null : _nominate, child: Text(t('Nominate me')))),
          ],
        ]),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(t('Close')))],
    );
  }
}

// The people who nominated themselves, with a Call button (organisers only).
class NominationsScreen extends StatefulWidget {
  final int id;
  const NominationsScreen({super.key, required this.id});
  @override
  State<NominationsScreen> createState() => _NominationsScreenState();
}

class _NominationsScreenState extends State<NominationsScreen> {
  late Future<Map<String, dynamic>> _future = Api.nominations(widget.id);
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('Nominations')), backgroundColor: ground),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (s.hasError) return Padding(padding: const EdgeInsets.all(20), child: ErrorCard('${s.error}', onRetry: () => setState(() => _future = Api.nominations(widget.id))));
          final d = s.data!;
          final list = (d['nominees'] as List).cast<Map<String, dynamic>>();
          return ListView(padding: const EdgeInsets.all(20), children: [
            if ((d['title'] ?? '').toString().isNotEmpty) Text(d['title'].toString(), style: heading(20)),
            if ((d['question'] ?? '').toString().isNotEmpty) Text(d['question'].toString(), style: TextStyle(color: muted)),
            const SizedBox(height: 10),
            if (list.isEmpty) Text(t('No nominations yet.'), style: TextStyle(color: muted)),
            for (final n in list)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(14)),
                child: Row(children: [
                  Avatar(userId: n['id'] as int, name: n['name'].toString(), hasPhoto: n['has_photo'] == 1 || n['has_photo'] == true, size: 40),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(n['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                      if ((n['note'] ?? '').toString().isNotEmpty) Text(n['note'].toString(), style: TextStyle(color: muted, fontSize: 13.5)),
                    ]),
                  ),
                  if (n['phone'] != null)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 38), padding: const EdgeInsets.symmetric(horizontal: 12)),
                      onPressed: () => launchUrl(Uri.parse('tel:+${n['phone']}')),
                      icon: const Icon(Icons.call, size: 16),
                      label: Text(t('Call')),
                    ),
                ]),
              ),
          ]);
        },
      ),
    );
  }
}

// Super Admin / Admin: create a new program.
class NewProgramScreen extends StatefulWidget {
  const NewProgramScreen({super.key});
  @override
  State<NewProgramScreen> createState() => _NewProgramScreenState();
}

class _NewProgramScreenState extends State<NewProgramScreen> {
  final name = TextEditingController();
  final nameHi = TextEditingController();
  final desc = TextEditingController();
  final descHi = TextEditingController();
  String visibility = 'private';
  bool busy = false;

  @override
  void dispose() {
    name.dispose();
    nameHi.dispose();
    desc.dispose();
    descHi.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (name.text.trim().length < 3) return toast(context, t('Please enter the program name.'));
    setState(() => busy = true);
    try {
      await Api.createProgram({'name': name.text.trim(), 'name_hi': nameHi.text.trim(), 'visibility': visibility, 'description': desc.text.trim(), 'description_hi': descHi.text.trim()});
      if (!mounted) return;
      toast(context, t('Program created. Add its manager from the Participants tab.'));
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
      appBar: AppBar(title: Text(t('New program')), backgroundColor: ground),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        TextField(controller: name, maxLength: 120, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: '${t('Program name')} *')),
        TextField(controller: nameHi, maxLength: 120, decoration: InputDecoration(labelText: t('Name in Hindi (optional)'))),
        TextField(controller: desc, maxLength: 200, maxLines: 2, decoration: InputDecoration(labelText: t('Short description in English (max 200 characters)'))),
        TextField(controller: descHi, maxLength: 200, maxLines: 2, decoration: InputDecoration(labelText: t('Short description in Hindi (max 200 characters)'))),
        const SizedBox(height: 8),
        RadioListTile<String>(contentPadding: EdgeInsets.zero, value: 'public', groupValue: visibility, onChanged: (v) => setState(() => visibility = v!), title: Text(t('Open for all')), subtitle: Text(t('Everyone can see it and ask to join.'))),
        RadioListTile<String>(contentPadding: EdgeInsets.zero, value: 'private', groupValue: visibility, onChanged: (v) => setState(() => visibility = v!), title: Text(t('By invitation')), subtitle: Text(t('Only people with an invite code or link can see it.'))),
        const SizedBox(height: 12),
        SizedBox(height: 50, child: FilledButton(onPressed: busy ? null : _save, child: Text(busy ? '…' : t('Create program'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)))),
      ]),
    );
  }
}


// Program Managers and Admins: change a program's description (and, for Admins, its name).
class EditProgramScreen extends StatefulWidget {
  final int programId;
  const EditProgramScreen({super.key, required this.programId});
  @override
  State<EditProgramScreen> createState() => _EditProgramScreenState();
}

class _EditProgramScreenState extends State<EditProgramScreen> {
  final name = TextEditingController();
  final nameHi = TextEditingController();
  final desc = TextEditingController();
  final descHi = TextEditingController();
  bool loaded = false;
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    Api.homePrograms().then((r) {
      final p = (r['programs'] as List).cast<Map<String, dynamic>>().firstWhere((x) => x['id'] == widget.programId, orElse: () => <String, dynamic>{});
      name.text = (p['name'] ?? '').toString();
      nameHi.text = (p['name_hi'] ?? '').toString();
      desc.text = (p['description'] ?? '').toString();
      descHi.text = (p['description_hi'] ?? '').toString();
      if (mounted) setState(() => loaded = true);
    }).catchError((e) {
      if (mounted) setState(() => error = '$e');
    });
  }

  @override
  void dispose() {
    name.dispose();
    nameHi.dispose();
    desc.dispose();
    descHi.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => busy = true);
    try {
      await Api.updateProgramDetails(widget.programId, {
        if (isStaff) 'name': name.text.trim(),
        if (isStaff) 'name_hi': nameHi.text.trim(),
        'description': desc.text.trim(),
        'description_hi': descHi.text.trim(),
      });
      if (!mounted) return;
      toast(context, t('Saved'));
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
      appBar: AppBar(title: Text(t('Edit details')), backgroundColor: ground),
      body: error != null
          ? Padding(padding: const EdgeInsets.all(20), child: ErrorCard(error!))
          : !loaded
              ? const Center(child: CircularProgressIndicator())
              : ListView(padding: const EdgeInsets.all(20), children: [
                  if (isStaff) ...[
                    TextField(controller: name, maxLength: 120, decoration: InputDecoration(labelText: t('Program name'))),
                    TextField(controller: nameHi, maxLength: 120, decoration: InputDecoration(labelText: t('Name in Hindi (optional)'))),
                  ],
                  TextField(controller: desc, maxLength: 200, maxLines: 2, decoration: InputDecoration(labelText: t('Short description in English (max 200 characters)'))),
                  TextField(controller: descHi, maxLength: 200, maxLines: 2, decoration: InputDecoration(labelText: t('Short description in Hindi (max 200 characters)'))),
                  const SizedBox(height: 12),
                  SizedBox(height: 50, child: FilledButton(onPressed: busy ? null : _save, child: Text(busy ? '…' : t('Save'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)))),
                ]),
    );
  }
}
