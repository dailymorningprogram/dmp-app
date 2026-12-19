import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'admin_tools.dart';
import 'api.dart';
import 'countries.dart';
import 'i18n.dart';
import 'main.dart';
import 'manage.dart';
import 'ui.dart';

const occupations = ['Student', 'Employed', 'Self employed', 'Homemaker', 'Retired', 'Other'];
const genders = ['Male', 'Female'];
const maritals = ['Single', 'Married', 'Divorced', 'Widowed', 'Other'];

class ProfileScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  final bool first;
  final VoidCallback onSaved;
  final List<Map<String, dynamic>> programs;
  final bool isSuper;
  final VoidCallback? onSkip;
  const ProfileScreen({
    super.key,
    required this.user,
    required this.first,
    required this.onSaved,
    this.programs = const [],
    this.isSuper = false,
    this.onSkip,
  });
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic> get u => widget.user;
  String _s(String k) => (u[k] ?? '').toString();

  late final legal = TextEditingController(text: _s('legal_name'));
  late final initiated = TextEditingController(text: _s('initiated_name'));
  late final mobile = TextEditingController(text: _s('mobile'));
  late final address = TextEditingController(text: _s('address'));
  late final city = TextEditingController(text: _s('city'));
  late final stateText = TextEditingController(text: _s('state'));
  late final pincode = TextEditingController(text: _s('pincode'));

  late String? gender = genders.contains(_s('gender')) ? _s('gender') : null;
  late String? occupation = occupations.contains(_s('occupation')) ? _s('occupation') : null;
  late String? marital = maritals.contains(_s('marital_status')) ? _s('marital_status') : null;
  late String? dob = _s('dob').isEmpty ? null : _s('dob');
  late String? anniversary = _s('anniversary').isEmpty ? null : _s('anniversary');
  late String country = _s('country').isEmpty ? 'India' : _s('country');
  late String code = _s('country_code').isEmpty ? '91' : _s('country_code');
  late String? indiaState = indiaStates.contains(_s('state')) ? _s('state') : null;
  late final rounds = TextEditingController(text: (u['committed_rounds'] ?? 0).toString() == '0' ? '' : u['committed_rounds'].toString());
  late bool shareDates = (u['share_dates'] ?? 1) == 1;
  late bool allowWishes = (u['allow_wishes'] ?? 1) == 1;

  late final Future<Map<String, dynamic>> _progress = widget.first ? Future.value(<String, dynamic>{}) : Api.sadhana(null, 'all').catchError((_) => <String, dynamic>{});
  String? photoData; // new photo picked this session (base64)
  bool parentOk = false;
  bool busy = false;

  void msg(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  void dispose() {
    for (final c in [legal, initiated, mobile, address, city, stateText, pincode, rounds]) {
      c.dispose();
    }
    super.dispose();
  }

  int? get age {
    final d = dob == null ? null : DateTime.tryParse(dob!);
    if (d == null) return null;
    final n = DateTime.now();
    var a = n.year - d.year;
    if (n.month < d.month || (n.month == d.month && n.day < d.day)) a--;
    return a;
  }

  bool get under18 => age != null && age! < 18;

  Future<void> pickDate(bool isDob) async {
    final current = DateTime.tryParse((isDob ? dob : anniversary) ?? '');
    final first = isDob ? DateTime(1900) : (DateTime.tryParse(dob ?? '') ?? DateTime(1900)).add(Duration(days: 1));
    var initial = current ?? (isDob ? DateTime(1990) : DateTime.now());
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(DateTime.now())) initial = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: initial, firstDate: first, lastDate: DateTime.now());
    if (d != null) {
      setState(() {
        if (isDob) {
          dob = ymd(d);
          if (anniversary != null && anniversary!.compareTo(dob!) <= 0) anniversary = null;
        } else {
          anniversary = ymd(d);
        }
      });
    }
  }

  Future<void> pickPhoto(ImageSource source) async {
    try {
      final f = await ImagePicker().pickImage(source: source, maxWidth: 256, maxHeight: 256, imageQuality: 65);
      if (f == null) return;
      final bytes = await f.readAsBytes();
      final data = base64Encode(bytes);
      setState(() => photoData = data);
      // Save the photo straight away, so it is not lost if the form is not submitted.
      await Api.saveProfile({'photo_data': data});
      final myId = u['id'];
      if (myId is int) Api.forgetPhoto(myId);
      if (mounted) msg('Photo saved.');
    } catch (e) {
      msg('Could not save the photo: $e');
    }
  }

  void photoMenu() {
    showModalBottomSheet(
      context: context,
      builder: (c) => SafeArea(
        child: Wrap(children: [
          ListTile(
            leading: Icon(Icons.photo_camera_outlined),
            title: Text('Take a photo'),
            onTap: () {
              Navigator.pop(c);
              pickPhoto(ImageSource.camera);
            },
          ),
          ListTile(
            leading: Icon(Icons.photo_library_outlined),
            title: Text('Choose from gallery'),
            onTap: () {
              Navigator.pop(c);
              pickPhoto(ImageSource.gallery);
            },
          ),
        ]),
      ),
    );
  }

  ImageProvider? get photo {
    if (photoData != null) return MemoryImage(base64Decode(photoData!));
    final saved = _s('photo_data');
    if (saved.isNotEmpty) {
      try {
        return MemoryImage(base64Decode(saved));
      } catch (e) {
        // fall through
      }
    }
    final url = _s('photo_url');
    if (url.isNotEmpty) return NetworkImage(url);
    return null;
  }

  // Returns a message if something is wrong, otherwise null.
  String? validate() {
    if (legal.text.trim().length < 2) return 'Please enter your legal name.';
    if (gender == null) return 'Please choose your gender.';
    if (dob == null) return 'Please choose your date of birth.';
    if (occupation == null) return 'Please choose your occupation.';
    final digits = mobile.text.replaceAll(RegExp(r'\D'), '');
    if (code == '91') {
      if (!RegExp(r'^[6-9]\d{9}$').hasMatch(digits)) return 'Please enter a 10 digit Indian mobile number.';
    } else if (digits.length < 6 || digits.length > 12) {
      return 'Please enter a valid mobile number.';
    }
    if (city.text.trim().isEmpty) return 'Please enter your city.';
    final st = country == 'India' ? indiaState : stateText.text.trim();
    if (st == null || st.isEmpty) return 'Please choose your state.';
    final pin = pincode.text.trim();
    if (country == 'India' ? !RegExp(r'^[1-9]\d{5}$').hasMatch(pin) : !RegExp(r'^[A-Za-z0-9 \-]{3,10}$').hasMatch(pin)) {
      return country == 'India' ? 'Please enter a 6 digit pin code.' : 'Please enter a valid postal code.';
    }
    if (marital == 'Married' && anniversary != null && anniversary!.compareTo(dob!) <= 0) {
      return 'Marriage anniversary must be after your date of birth.';
    }
    if (under18 && !parentOk) return 'Please tick that your parent or guardian agrees.';
    return null;
  }

  Future<void> save() async {
    final problem = validate();
    if (problem != null) return msg(problem);
    setState(() => busy = true);
    try {
      await Api.saveProfile({
        'legal_name': legal.text.trim(),
        'initiated_name': initiated.text.trim(),
        'gender': gender,
        'dob': dob,
        'occupation': occupation,
        'country_code': code,
        'mobile': mobile.text.replaceAll(RegExp(r'\D'), ''),
        'address': address.text.trim(),
        'city': city.text.trim(),
        'state': country == 'India' ? indiaState : stateText.text.trim(),
        'pincode': pincode.text.trim(),
        'country': country,
        'marital_status': marital,
        'anniversary': marital == 'Married' ? anniversary : null,
        'committed_rounds': int.tryParse(rounds.text.trim()) ?? 0,
        'share_dates': shareDates,
        'allow_wishes': allowWishes,
        if (photoData != null) 'photo_data': photoData,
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
    // Step 1: a gentle appeal.
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t('Please reconsider 🙏')),
        content: SingleChildScrollView(
          child: Text(t('This program is a good platform for your spiritual progress and growth. Every morning you spend here, every round you chant and every class you hear is a step towards Krishna.\n\nIf you leave now, you may miss the association, the encouragement and the opportunity that are waiting for you. Please take a moment and think again.'), style: const TextStyle(height: 1.4)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('I will stay'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(t('Continue'), style: TextStyle(color: muted))),
        ],
      ),
    );
    if (go != true) return;
    // Step 2: pause instead, or delete.
    final choice = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t('Take a break instead?')),
        content: Text(t('We would love to welcome you back. If you change your mind in the coming 3 months, just sign in again: we keep your performance, attendance and Sadhana cards safe so that you can continue from where you stopped.\n\nPause my account hides you from the programs for now and keeps everything. Delete permanently erases everything and we keep nothing.'), style: const TextStyle(height: 1.4)),
        actionsOverflowDirection: VerticalDirection.down,
        actionsOverflowAlignment: OverflowBarAlignment.end,
        actions: [
          FilledButton(onPressed: () => Navigator.pop(c, 'pause'), child: Text(t('Pause my account'))),
          TextButton(onPressed: () => Navigator.pop(c, 'delete'), child: Text(t('Delete permanently'), style: const TextStyle(color: Color(0xFFA52A1F)))),
          TextButton(onPressed: () => Navigator.pop(c, 'cancel'), child: Text(t('Cancel'))),
        ],
      ),
    );
    if (choice == 'pause') {
      try {
        await Api.pauseAccount();
      } catch (e) {
        return msg('$e');
      }
      await signOutEverywhere();
      return;
    }
    if (choice != 'delete') return;
    // Step 3: final confirmation.
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t('Delete permanently?')),
        content: Text(t('This erases your profile, memberships, attendance and Sadhana cards for good. We keep nothing, and it cannot be undone.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(t('Delete permanently'), style: const TextStyle(color: Color(0xFFA52A1F)))),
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

  List<String> get roleLines {
    final lines = <String>[];
    if (isSuperAdmin) lines.add(t('Super Admin')); else if (isStaff) lines.add(t('Admin'));
    if (isPreacher) lines.add(t('Preacher'));
    for (final p in widget.programs) {
      if (p['status'] != 'approved') continue;
      final r = p['role'];
      final label = r == 'manager' ? 'Program Manager' : r == 'caretaker' ? 'Caretaker' : 'Learner';
      lines.add('${t(label)} · ${p['name']}');
    }
    return lines.isEmpty ? [t('Learner')] : lines;
  }

  @override
  Widget build(BuildContext context) {
    final p = photo;
    final invitedBy = _s('invited_by_name');
    final body = ListView(padding: EdgeInsets.all(20), children: [
      widget.first
          ? Text(t('Welcome! Please complete your profile'), style: heading(22))
          : TabHeader(t('My profile'), size: 24),
      SizedBox(height: 4),
      Text(t('Fields marked * are required.'), style: TextStyle(color: muted, fontSize: 14)),
      SizedBox(height: 16),
      if (widget.first)
        Center(
          child: Column(children: [
            CircleAvatar(
              radius: 46,
              backgroundColor: navy,
              backgroundImage: p,
              child: p == null
                  ? Text(legal.text.isEmpty ? 'A' : legal.text.trim()[0].toUpperCase(), style: TextStyle(fontSize: 36, color: marigold, fontWeight: FontWeight.w700))
                  : null,
            ),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: photoMenu, child: Text(t('Change photo'))),
          ]),
        ),
      if (!widget.first) ...[
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(16)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            GestureDetector(
              onTap: photoMenu,
              child: Stack(children: [
                CircleAvatar(
                  radius: 36,
                  backgroundColor: navy,
                  backgroundImage: p,
                  child: p == null
                      ? Text(legal.text.isEmpty ? 'A' : legal.text.trim()[0].toUpperCase(), style: TextStyle(fontSize: 28, color: marigold, fontWeight: FontWeight.w700))
                      : null,
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(color: marigold, shape: BoxShape.circle),
                    child: const Icon(Icons.photo_camera, size: 14, color: Color(0xFF1B1D29)),
                  ),
                ),
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(initiated.text.trim().isNotEmpty ? initiated.text.trim() : legal.text.trim(), style: heading(20), maxLines: 2, overflow: TextOverflow.ellipsis),
                if (invitedBy.isNotEmpty) Text('Invited by: $invitedBy', style: TextStyle(color: muted, fontSize: 12.5)),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final l in roleLines)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(color: cream, borderRadius: BorderRadius.circular(12)),
                      child: Text(l, style: const TextStyle(fontSize: 12.5)),
                    ),
                ]),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        card(
          color: cream,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.local_fire_department_outlined, size: 20, color: Color(0xFFD9822B)),
              const SizedBox(width: 6),
              Text(t('My progress'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            ]),
            const SizedBox(height: 4),
            FutureBuilder<Map<String, dynamic>>(
              future: _progress,
              builder: (c, snap) {
                final d = snap.data ?? <String, dynamic>{};
                final hours = ((d['total_minutes'] as num?) ?? 0) / 60;
                var since = '-';
                final ms = d['member_since']?.toString();
                if (ms != null && ms.length >= 7) {
                  const mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
                  final mi = int.tryParse(ms.substring(5, 7)) ?? 1;
                  since = '${mo[(mi - 1).clamp(0, 11).toInt()]} ${ms.substring(2, 4)}';
                }
                final stats = [
                  [hours.toStringAsFixed(hours >= 10 ? 0 : 1), 'Hours'],
                  ['${d['days'] ?? 0}', 'Days attended'],
                  ['${d['programs_joined'] ?? 0}', 'Programs'],
                  [since, 'Member since'],
                ];
                return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final x in stats)
                    Expanded(
                      child: Column(children: [
                        FittedBox(fit: BoxFit.scaleDown, child: Text(x[0], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17))),
                        Text(t(x[1]), textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 11.5)),
                      ]),
                    ),
                ]);
              },
            ),
          ]),
        ),
        if (widget.isSuper) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PreachersScreen())),
              child: const Text('Guest teachers'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SampleDataScreen())),
              child: const Text('Sample data'),
            ),
          ]),
        ],
        if (widget.isSuper || managedPrograms.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AnnouncementsScreen())),
              child: Text(t('Announcements')),
            ),
            if (isSuperAdmin)
              OutlinedButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminsScreen())),
                child: Text(t('Admins')),
              ),
            if (isStaff)
              OutlinedButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NewProgramScreen())),
                child: Text(t('New program')),
              ),
          ]),
        ],
        const SizedBox(height: 16),
      ],
      TextField(controller: legal, onChanged: (_) => setState(() {}), textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: 'Legal name *')),
      SizedBox(height: 12),
      TextField(controller: initiated, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: 'Initiated name (if any)')),
      SizedBox(height: 12),
      DropdownButtonFormField<String>(
        value: gender,
        decoration: InputDecoration(labelText: 'Gender *'),
        items: [for (final g in genders) DropdownMenuItem(value: g, child: Text(g))],
        onChanged: (v) => setState(() => gender = v),
      ),
      SizedBox(height: 12),
      dateField('Date of birth *', dob, () => pickDate(true)),
      SizedBox(height: 12),
      DropdownButtonFormField<String>(
        value: occupation,
        decoration: InputDecoration(labelText: 'Occupation *'),
        items: [for (final o in occupations) DropdownMenuItem(value: o, child: Text(o))],
        onChanged: (v) => setState(() => occupation = v),
      ),
      SizedBox(height: 12),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 112,
          child: DropdownButtonFormField<String>(
            isExpanded: true,
            value: code,
            decoration: InputDecoration(labelText: 'Code *'),
            selectedItemBuilder: (c) => [for (final x in _codeOptions) Text('+${x[0]}')],
            items: [for (final x in _codeOptions) DropdownMenuItem(value: x[0], child: Text('+${x[0]}  ${x[1]}', overflow: TextOverflow.ellipsis))],
            onChanged: (v) => setState(() => code = v ?? '91'),
          ),
        ),
        SizedBox(width: 10),
        Expanded(child: TextField(controller: mobile, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: 'Mobile number (WhatsApp) *'))),
      ]),
      SizedBox(height: 12),
      TextField(controller: address, maxLines: 2, decoration: InputDecoration(labelText: t('Full address'))),
      SizedBox(height: 12),
      TextField(controller: city, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: '${t('City')} *')),
      SizedBox(height: 12),
      if (country == 'India')
        DropdownButtonFormField<String>(
          isExpanded: true,
          value: indiaState,
          decoration: InputDecoration(labelText: '${t('State')} *'),
          items: [for (final s in indiaStates) DropdownMenuItem(value: s, child: Text(s, overflow: TextOverflow.ellipsis))],
          onChanged: (v) => setState(() => indiaState = v),
        )
      else
        TextField(controller: stateText, decoration: InputDecoration(labelText: '${t('State')} / Province *')),
      SizedBox(height: 12),
      DropdownButtonFormField<String>(
        isExpanded: true,
        value: country,
        decoration: InputDecoration(labelText: '${t('Country')} *'),
        items: [for (final c in countries) DropdownMenuItem(value: c[0], child: Text(c[0]))],
        onChanged: (v) => setState(() {
          country = v ?? 'India';
          code = dialOf(country);
        }),
      ),
      SizedBox(height: 12),
      TextField(
        controller: pincode,
        keyboardType: country == 'India' ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(labelText: country == 'India' ? '${t('Pin code')} *' : 'Postal code *'),
      ),
      SizedBox(height: 12),
      TextField(
        controller: rounds,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
        decoration: InputDecoration(labelText: t('Rounds I am committed to chant daily'), helperText: t('Only a number. Used for your Sadhana points.')),
      ),
      SizedBox(height: 12),
      DropdownButtonFormField<String>(
        value: marital,
        decoration: InputDecoration(labelText: 'Marital status'),
        items: [for (final m in maritals) DropdownMenuItem(value: m, child: Text(m))],
        onChanged: (v) => setState(() => marital = v),
      ),
      if (marital == 'Married') ...[
        SizedBox(height: 12),
        dateField('Marriage anniversary', anniversary, () => pickDate(false)),
      ],
      if (under18)
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: parentOk,
          onChanged: (v) => setState(() => parentOk = v ?? false),
          title: Text('My parent or guardian agrees to my using this app. *'),
        ),
      SizedBox(height: 4),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        title: Text('Share my birthday and anniversary with my program'),
        value: shareDates,
        onChanged: (v) => setState(() => shareDates = v ?? true),
      ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        title: Text('Let members send me wishes on WhatsApp'),
        value: allowWishes,
        onChanged: (v) => setState(() => allowWishes = v ?? true),
      ),
      SizedBox(height: 8),
      SizedBox(
        height: 50,
        child: FilledButton(
          style: FilledButton.styleFrom(backgroundColor: marigold, foregroundColor: ink),
          onPressed: busy ? null : save,
          child: Text(busy ? 'Saving…' : t('Save profile'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ),
      ),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        TextButton(onPressed: signOutEverywhere, child: Text(t('Sign out'))),
        if (widget.first && widget.onSkip != null) TextButton(onPressed: widget.onSkip, child: Text(t('Skip for now'))),
        if (!widget.first) TextButton(onPressed: deleteAccount, child: Text('Delete my account', style: TextStyle(color: Color(0xFFA52A1F)))),
      ]),
    ]);
    return widget.first ? Scaffold(body: SafeArea(child: body)) : body;
  }
}

// One entry per distinct dial code, with the first country that uses it as the label.
final List<List<String>> _codeOptions = () {
  final seen = <String>{};
  final out = <List<String>>[];
  for (final c in countries) {
    if (seen.add(c[1])) out.add([c[1], c[0]]);
  }
  return out;
}();
