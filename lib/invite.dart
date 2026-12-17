import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart';
import 'countries.dart';
import 'main.dart';

// Put the app download link here once there is one (Play Store link).
const appLink = 'https://dmp.krsnasakti.in/join';

class InviteScreen extends StatefulWidget {
  final String myName;
  const InviteScreen({super.key, required this.myName});
  @override
  State<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends State<InviteScreen> {
  final phone = TextEditingController();
  String code = '91';
  bool busy = false;
  late Future<Map<String, dynamic>> _future = Api.invites();
  late final Future<Map<String, dynamic>> _programs = Api.programs();
  Map<String, dynamic>? program; // the program the friend is invited to

  @override
  void dispose() {
    phone.dispose();
    super.dispose();
  }

  void msg(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> send() async {
    final digits = phone.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 6) return msg('Please enter the mobile number.');
    if (program == null) return msg('Please choose the program.');
    final full = '$code$digits';
    setState(() => busy = true);
    try {
      await Api.invite(full, program!['id'] as int);
      final who = widget.myName.isEmpty ? 'a friend' : widget.myName;
      final text = 'Hare Krishna! 🙏 $who is inviting you to join ${program!['name']} in the Daily Morning Program app.'
          '${appLink.isEmpty ? '' : ' Install it here: $appLink'}';
      final ok = await launchUrl(Uri.parse('https://wa.me/$full?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication);
      if (!ok) msg('Could not open WhatsApp.');
      phone.clear();
      setState(() => _future = Api.invites());
    } catch (e) {
      msg('$e');
    }
    if (mounted) setState(() => busy = false);
  }

  static const labels = {
    'sent': 'Invite sent',
    'joined': 'Joined app',
    'awaiting': 'Awaiting approval',
    'approved': 'Approved',
  };

  @override
  Widget build(BuildContext context) {
    final codes = <String>{for (final c in countries) c[1]}.toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Invite friends'), backgroundColor: ground),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        FutureBuilder<Map<String, dynamic>>(
          future: _programs,
          builder: (c, s) {
            if (!s.hasData) return const Padding(padding: EdgeInsets.only(bottom: 12), child: LinearProgressIndicator());
            final all = (s.data!['programs'] as List).cast<Map<String, dynamic>>();
            final list = all.where((p) => p['status'] == 'approved' || isSuperAdmin).toList();
            if (program == null && list.length == 1) program = list.first;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DropdownButtonFormField<int>(
                isExpanded: true,
                value: program == null ? null : program!['id'] as int,
                decoration: const InputDecoration(labelText: 'Invite to which program? *'),
                items: [for (final p in list) DropdownMenuItem(value: p['id'] as int, child: Text(p['name'].toString()))],
                onChanged: (v) => setState(() => program = list.firstWhere((p) => p['id'] == v)),
              ),
            );
          },
        ),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 96,
            child: DropdownButtonFormField<String>(
              isExpanded: true,
              value: code,
              decoration: const InputDecoration(labelText: 'Code'),
              items: [for (final c in codes) DropdownMenuItem(value: c, child: Text('+$c'))],
              onChanged: (v) => setState(() => code = v ?? '91'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Friend\'s WhatsApp number'))),
        ]),
        const SizedBox(height: 12),
        SizedBox(
          height: 48,
          child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F7A3D)),
            onPressed: busy ? null : send,
            child: const Text('Send invite on WhatsApp', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
        ),
        const SizedBox(height: 20),
        const Text('My invitations', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: navy)),
        const SizedBox(height: 6),
        const Text('Invite sent: message sent on WhatsApp. Joined app: they signed up. Awaiting approval: they asked to join a program. Approved: they are in.',
            style: TextStyle(color: muted, fontSize: 13)),
        const SizedBox(height: 10),
        FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) return const LinearProgressIndicator();
            if (s.hasError) return Text('${s.error}');
            final list = (s.data!['invites'] as List).cast<Map<String, dynamic>>();
            if (list.isEmpty) return const Text('You have not invited anyone yet.', style: TextStyle(color: muted));
            return Column(children: [
              for (final i in list)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text((i['name'] ?? '+${i['phone']}').toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text('${i['name'] != null ? '+${i['phone']} · ' : ''}${i['program'] ?? ''}', style: const TextStyle(color: muted, fontSize: 13)),
                      ]),
                    ),
                    Text(labels[i['status']] ?? '', style: const TextStyle(fontWeight: FontWeight.w700, color: navy)),
                  ]),
                ),
            ]);
          },
        ),
      ]),
    );
  }
}
