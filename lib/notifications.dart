import 'package:flutter/material.dart';

import 'api.dart';
import 'i18n.dart';
import 'main.dart';
import 'ui.dart';

bool get canSendNotifications => isSuperAdmin || managedPrograms.isNotEmpty;

String _when(String raw) {
  final d = DateTime.tryParse(raw);
  if (d == null) return raw;
  final l = d.toLocal();
  return '${two(l.day)}-${two(l.month)}-${l.year} ${two(l.hour)}:${two(l.minute)}';
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late Future<Map<String, dynamic>> _future = Api.notifications();
  final Set<int> _seen = {};

  void _open(Map<String, dynamic> n) {
    final id = n['id'] as int;
    if (n['is_read'] != true && _seen.add(id)) {
      Api.markRead(id).catchError((_) => <String, dynamic>{});
    }
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(n['title'].toString()),
        content: Text((n['body'] ?? '').toString()),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
      ),
    ).then((_) => setState(() {}));
  }

  @override
  Widget build(BuildContext context) {
    return Tr(() => DmpPage(
          back: t('Home'),
          title: t('Notifications'),
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () async {
                  final r = await _future;
                  final unread = (r['notifications'] as List).cast<Map<String, dynamic>>().where((n) => n['is_read'] != true);
                  for (final n in unread) {
                    _seen.add(n['id'] as int);
                    Api.markRead(n['id'] as int).catchError((_) => <String, dynamic>{});
                  }
                  if (mounted) setState(() {});
                },
                child: const Text('Mark all as read'),
              ),
            ),
            if (canSendNotifications)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: marigold, foregroundColor: ink),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SendScreen())),
                    child: Text(t('Send notification')),
                  ),
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SentScreen())),
                    child: Text(t('Sent')),
                  ),
                ]),
              ),
            FutureBuilder<Map<String, dynamic>>(
              future: _future,
              builder: (c, s) {
                if (s.connectionState != ConnectionState.done) return const LinearProgressIndicator();
                if (s.hasError) return Text('${s.error}');
                final list = (s.data!['notifications'] as List).cast<Map<String, dynamic>>();
                if (list.isEmpty) return Text(t('No notifications yet.'), style: const TextStyle(color: muted));
                return Column(children: [
                  for (final n in list)
                    GestureDetector(
                      onTap: () => _open(n),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(14),
                        width: double.infinity,
                        decoration: BoxDecoration(color: (n['is_read'] == true || _seen.contains(n['id'])) ? Colors.white : cream, borderRadius: BorderRadius.circular(12)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(n['title'].toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                          if ((n['body'] ?? '').toString().isNotEmpty) Text(n['body'].toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14)),
                          const SizedBox(height: 4),
                          Text('${n['sender']} · ${n['program'] ?? t('Everyone')} · ${_when(n['created_at'].toString())}', style: const TextStyle(color: muted, fontSize: 12)),
                        ]),
                      ),
                    ),
                ]);
              },
            ),
          ],
        ));
  }
}

class SendScreen extends StatefulWidget {
  const SendScreen({super.key});
  @override
  State<SendScreen> createState() => _SendScreenState();
}

class _SendScreenState extends State<SendScreen> {
  final title = TextEditingController();
  final body = TextEditingController();
  late Future<Map<String, dynamic>> _programs = Api.programs();
  int? programId; // null = everyone (Super Admin only)
  bool chosen = false;
  bool busy = false;

  @override
  void dispose() {
    title.dispose();
    body.dispose();
    super.dispose();
  }

  Future<void> send() async {
    if (title.text.trim().isEmpty) return toast(context, 'Please enter a title.');
    setState(() => busy = true);
    try {
      final r = await Api.sendNotification({'program_id': programId, 'title': title.text.trim(), 'body': body.text.trim()});
      if (!mounted) return;
      toast(context, 'Sent to ${r['recipients']} people.');
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Tr(() => DmpPage(
          back: t('Notifications'),
          title: t('Send notification'),
          children: [
            FutureBuilder<Map<String, dynamic>>(
              future: _programs,
              builder: (c, s) {
                if (!s.hasData) return const LinearProgressIndicator();
                final all = (s.data!['programs'] as List).cast<Map<String, dynamic>>();
                final allowed = isSuperAdmin ? all : all.where((p) => p['status'] == 'approved' && p['role'] == 'manager').toList();
                if (!chosen) {
                  programId = isSuperAdmin ? null : (allowed.isEmpty ? null : allowed.first['id'] as int);
                  chosen = true;
                }
                return DropdownButtonFormField<int?>(
                  isExpanded: true,
                  value: programId,
                  decoration: InputDecoration(labelText: t('Send to')),
                  items: [
                    if (isSuperAdmin) DropdownMenuItem<int?>(value: null, child: Text(t('Everyone'))),
                    for (final p in allowed) DropdownMenuItem<int?>(value: p['id'] as int, child: Text(p['name'].toString())),
                  ],
                  onChanged: (v) => setState(() => programId = v),
                );
              },
            ),
            const SizedBox(height: 12),
            TextField(controller: title, decoration: InputDecoration(labelText: t('Title'))),
            const SizedBox(height: 12),
            TextField(controller: body, maxLines: 5, decoration: InputDecoration(labelText: t('Message'), alignLabelWithHint: true)),
            const SizedBox(height: 14),
            SizedBox(
              height: 48,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: marigold, foregroundColor: ink),
                onPressed: busy ? null : send,
                child: Text(busy ? '…' : t('Send'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ));
  }
}

class SentScreen extends StatelessWidget {
  const SentScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Tr(() => DmpPage(
          back: t('Notifications'),
          title: t('Sent'),
          children: [
            FutureBuilder<Map<String, dynamic>>(
              future: Api.sentNotifications(),
              builder: (c, s) {
                if (s.connectionState != ConnectionState.done) return const LinearProgressIndicator();
                if (s.hasError) return Text('${s.error}');
                final list = (s.data!['sent'] as List).cast<Map<String, dynamic>>();
                if (list.isEmpty) return const Text('Nothing sent yet.', style: TextStyle(color: muted));
                return Column(children: [
                  for (final n in list)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(14),
                      width: double.infinity,
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(n['title'].toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                        Text('${n['program'] ?? t('Everyone')} · ${_when(n['created_at'].toString())}', style: const TextStyle(color: muted, fontSize: 12)),
                        const SizedBox(height: 6),
                        Row(children: [
                          Icon(Icons.done_all, size: 20, color: (n['read_count'] as int) > 0 ? const Color(0xFF1E8E4E) : const Color(0xFF8A8FA3)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              (n['read_count'] as int) > 0
                                  ? 'Read by ${n['read_count']} of ${n['recipients']}'
                                  : 'Delivered to ${n['recipients']} · not read yet',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        ]),
                      ]),
                    ),
                ]);
              },
            ),
          ],
        ));
  }
}
