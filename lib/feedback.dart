import 'package:flutter/material.dart';

import 'api.dart';
import 'i18n.dart';
import 'main.dart';
import 'ui.dart';

const feedbackKinds = ['Raise Issue', 'Feedback', 'Feature Request', 'Question', 'Appreciation', 'Other'];

String _when(String raw) {
  final d = DateTime.tryParse(raw);
  if (d == null) return raw;
  final l = d.toLocal();
  return '${two(l.day)}-${two(l.month)}-${l.year} ${two(l.hour)}:${two(l.minute)}';
}

Widget _ticks(bool read, {double size = 18}) => Icon(Icons.done_all, size: size, color: read ? const Color(0xFF1E8E4E) : const Color(0xFF8A8FA3));

// Send a message to the Super Admin or to a Program Manager.
class FeedbackForm extends StatefulWidget {
  const FeedbackForm({super.key});
  @override
  State<FeedbackForm> createState() => _FeedbackFormState();
}

class _FeedbackFormState extends State<FeedbackForm> {
  final body = TextEditingController();
  String kind = feedbackKinds[1];
  String to = 'super';
  int? programId;
  bool busy = false;
  late final Future<Map<String, dynamic>> _programs = Api.programs();

  @override
  void dispose() {
    body.dispose();
    super.dispose();
  }

  Future<void> send() async {
    if (body.text.trim().length < 3) return toast(context, 'Please write your message.');
    if (to == 'manager' && programId == null) return toast(context, 'Please choose the program.');
    setState(() => busy = true);
    try {
      await Api.sendFeedback({'kind': kind, 'to': to, 'program_id': programId, 'body': body.text.trim()});
      if (!mounted) return;
      toast(context, 'Message sent.');
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return DmpPage(
      back: 'Settings',
      title: 'Send a message',
      children: [
        DropdownButtonFormField<String>(
          isExpanded: true,
          value: kind,
          decoration: const InputDecoration(labelText: 'Type of message'),
          items: [for (final k in feedbackKinds) DropdownMenuItem(value: k, child: Text(k))],
          onChanged: (v) => setState(() => kind = v ?? kind),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          isExpanded: true,
          value: to,
          decoration: const InputDecoration(labelText: 'Send to'),
          items: const [
            DropdownMenuItem(value: 'super', child: Text('Super Admin')),
            DropdownMenuItem(value: 'manager', child: Text('Program Manager')),
          ],
          onChanged: (v) => setState(() => to = v ?? 'super'),
        ),
        if (to == 'manager') ...[
          const SizedBox(height: 12),
          FutureBuilder<Map<String, dynamic>>(
            future: _programs,
            builder: (c, s) {
              if (!s.hasData) return const LinearProgressIndicator();
              final list = (s.data!['programs'] as List).cast<Map<String, dynamic>>().where((p) => p['status'] == 'approved').toList();
              return DropdownButtonFormField<int>(
                isExpanded: true,
                value: programId,
                decoration: const InputDecoration(labelText: 'Which program?'),
                items: [for (final p in list) DropdownMenuItem(value: p['id'] as int, child: Text(p['name'].toString()))],
                onChanged: (v) => setState(() => programId = v),
              );
            },
          ),
        ],
        const SizedBox(height: 12),
        TextField(controller: body, maxLines: 6, decoration: const InputDecoration(labelText: 'Your message', alignLabelWithHint: true)),
        const SizedBox(height: 14),
        SizedBox(
          height: 48,
          child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: marigold, foregroundColor: ink),
            onPressed: busy ? null : send,
            child: Text(busy ? '…' : 'Send', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
        ),
      ],
    );
  }
}

// My messages (with ticks), or the inbox for managers and the Super Admin.
class FeedbackList extends StatefulWidget {
  final bool inbox;
  const FeedbackList({super.key, required this.inbox});
  @override
  State<FeedbackList> createState() => _FeedbackListState();
}

class _FeedbackListState extends State<FeedbackList> {
  late Future<Map<String, dynamic>> _future = widget.inbox ? Api.feedbackInbox() : Api.myFeedback();

  @override
  Widget build(BuildContext context) {
    return DmpPage(
      back: 'Settings',
      title: widget.inbox ? 'Messages received' : 'My messages',
      children: [
        FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) return const LinearProgressIndicator();
            if (s.hasError) return Text('${s.error}');
            final list = (s.data!['items'] as List).cast<Map<String, dynamic>>();
            if (list.isEmpty) return const Text('Nothing here yet.', style: TextStyle(color: muted));
            return Column(children: [
              for (final f in list)
                GestureDetector(
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => FeedbackThread(id: f['id'] as int)));
                    setState(() => _future = widget.inbox ? Api.feedbackInbox() : Api.myFeedback());
                  },
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(14),
                    width: double.infinity,
                    decoration: BoxDecoration(color: (widget.inbox && f['is_read'] != true) ? cream : Colors.white, borderRadius: BorderRadius.circular(12)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(f['kind'].toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                        if (!widget.inbox) _ticks(f['is_read'] == true),
                      ]),
                      Text(f['body'].toString(), maxLines: 2, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 4),
                      Text(
                        '${widget.inbox ? '${f['sender']} · ' : (f['to_role'] == 'super' ? 'To Super Admin · ' : 'To ${f['program'] ?? 'Program Manager'} · ')}${_when(f['created_at'].toString())}'
                        '${(f['replies'] as int) > 0 ? ' · ${f['replies']} repl${f['replies'] == 1 ? 'y' : 'ies'}' : ''}',
                        style: const TextStyle(color: muted, fontSize: 12),
                      ),
                    ]),
                  ),
                ),
            ]);
          },
        ),
      ],
    );
  }
}

// One message with its replies.
class FeedbackThread extends StatefulWidget {
  final int id;
  const FeedbackThread({super.key, required this.id});
  @override
  State<FeedbackThread> createState() => _FeedbackThreadState();
}

class _FeedbackThreadState extends State<FeedbackThread> {
  late Future<Map<String, dynamic>> _future = Api.feedbackThread(widget.id);
  final reply = TextEditingController();
  bool busy = false;

  @override
  void dispose() {
    reply.dispose();
    super.dispose();
  }

  Future<void> send() async {
    if (reply.text.trim().isEmpty) return;
    setState(() => busy = true);
    try {
      await Api.replyFeedback(widget.id, reply.text.trim());
      reply.clear();
      setState(() => _future = Api.feedbackThread(widget.id));
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return DmpPage(
      back: 'Messages',
      title: 'Message',
      children: [
        FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) return const LinearProgressIndicator();
            if (s.hasError) return Text('${s.error}');
            final item = s.data!['item'] as Map<String, dynamic>;
            final replies = (s.data!['replies'] as List).cast<Map<String, dynamic>>();
            final isSender = s.data!['role'] == 'sender';
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              card(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(item['kind'].toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                    if (isSender) _ticks(item['is_read'] == true),
                  ]),
                  Text('${item['sender']} · ${_when(item['created_at'].toString())}', style: const TextStyle(color: muted, fontSize: 12)),
                  const SizedBox(height: 8),
                  Text(item['body'].toString(), style: const TextStyle(fontSize: 15, height: 1.4)),
                  if (isSender)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(item['is_read'] == true ? 'Read' : 'Delivered, not read yet', style: const TextStyle(color: muted, fontSize: 12)),
                    ),
                ]),
              ),
              const SizedBox(height: 10),
              for (final r in replies)
                Align(
                  alignment: r['mine'] == true ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                    decoration: BoxDecoration(color: r['mine'] == true ? cream : Colors.white, borderRadius: BorderRadius.circular(12)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${r['mine'] == true ? 'You' : r['name']} · ${_when(r['created_at'].toString())}', style: const TextStyle(color: muted, fontSize: 11)),
                      const SizedBox(height: 2),
                      Text(r['body'].toString(), style: const TextStyle(fontSize: 14)),
                    ]),
                  ),
                ),
              const SizedBox(height: 6),
              TextField(controller: reply, maxLines: 3, decoration: const InputDecoration(labelText: 'Write a reply')),
              const SizedBox(height: 8),
              FilledButton(onPressed: busy ? null : send, child: Text(busy ? '…' : 'Send reply')),
            ]);
          },
        ),
      ],
    );
  }
}
