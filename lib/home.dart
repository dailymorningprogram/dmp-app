import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import 'admin_tools.dart';
import 'api.dart';
import 'i18n.dart';
import 'invite.dart';
import 'main.dart';
import 'programs.dart';
import 'settings.dart';
import 'shell.dart';
import 'ui.dart';

// ---------- How a person is addressed (ISKCON etiquette) ----------
// Initiated name first (without Das / Dasa / Dasi / Devi Dasi / DD), then legal name.
// Everyone over 12 gets Prabhuji (men) or Mataji (women). Children under 12 get just their name.
String addressName(Map<String, dynamic> u) {
  final ini = (u['initiated_name'] ?? '').toString().trim();
  final legal = (u['legal_name'] ?? '').toString().trim();
  final gender = (u['gender'] ?? '').toString().toLowerCase();
  final dob = DateTime.tryParse((u['dob'] ?? '').toString());
  if (dob != null) {
    final n = nowIn(330);
    var age = n.year - dob.year;
    if (n.month < dob.month || (n.month == dob.month && n.day < dob.day)) age--;
    if (age < 12) return ini.isNotEmpty ? ini : legal;
  }
  String low(String w) => w.toLowerCase().replaceAll('.', '').replaceAll('ā', 'a').replaceAll('ī', 'i');
  var base = legal;
  bool? female;
  if (ini.isNotEmpty) {
    final words = ini.split(RegExp(r'\s+'));
    if (words.length > 1) {
      final last = low(words.last);
      if (last == 'dasi' || last == 'dd') {
        female = true;
        words.removeLast();
        if (words.length > 1 && low(words.last) == 'devi') words.removeLast();
      } else if (last == 'das' || last == 'dasa') {
        female = false;
        words.removeLast();
      }
    }
    base = words.join(' ');
  }
  if (base.isEmpty) return '';
  final isFemale = gender.startsWith('f') ? true : gender.startsWith('m') ? false : (female ?? false);
  return '$base ${isFemale ? 'Mataji' : 'Prabhuji'}';
}

int _m(String hhmm) {
  final p = hhmm.split(':');
  return int.parse(p[0]) * 60 + int.parse(p[1]);
}

String _clk(String hhmm) => '${int.parse(hhmm.split(':')[0])}:${hhmm.split(':')[1]}';

class Seg {
  final int idx;
  final bool live;
  final int minsToStart;
  const Seg(this.idx, this.live, this.minsToStart);
}

// The segment that is on now, or starts within 15 minutes (India time).
Seg? activeSeg(List<Map<String, dynamic>> items) {
  final now = nowIn(330);
  final nm = now.hour * 60 + now.minute;
  for (var i = 0; i < items.length; i++) {
    final st = _m(items[i]['start_time'].toString());
    final en = i + 1 < items.length ? _m(items[i + 1]['start_time'].toString()) : st + 45;
    if (nm >= st && nm < en) return Seg(i, true, 0);
    if (nm < st && st - nm <= 15) return Seg(i, false, st - nm);
  }
  return null;
}

class _HomeData {
  final List<Map<String, dynamic>> programs;
  final Map<int, List<Map<String, dynamic>>> sched;
  const _HomeData(this.programs, this.sched);
}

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
  final Map<int, Future<Map<String, dynamic>>> _cache = {};
  late Future<_HomeData> _data = _load();
  late Future<Map<String, dynamic>> _ann = Api.announcements();
  late Future<Map<String, dynamic>> _cel = Api.homeCelebrations();
  late final Future<Map<String, dynamic>>? _sessions = isPreacher ? Api.mySessions() : null;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<Map<String, dynamic>> schedule(int id) {
    final today = ymd(nowIn(330));
    return _cache.putIfAbsent(id, () => Api.schedule(id, today, today));
  }

  Future<_HomeData> _load() async {
    final r = await Api.homePrograms();
    final list = (r['programs'] as List).cast<Map<String, dynamic>>();
    final sched = <int, List<Map<String, dynamic>>>{};
    await Future.wait(list.where((p) => p['status'] == 'approved' || p['manages'] == true).map((p) async {
      try {
        final s = await schedule(p['id'] as int);
        sched[p['id'] as int] = (s['items'] as List).cast<Map<String, dynamic>>();
      } catch (e) {
        // this program simply shows no segments
      }
    }));
    return _HomeData(list, sched);
  }

  void refresh() {
    setState(() {
      _cache.clear();
      _data = _load();
      _ann = Api.announcements();
      _cel = Api.homeCelebrations();
    });
  }

  Future<void> redeem() async {
    final code = await askText(context, t('Invite code'), t('Enter the code you received'));
    if (code == null || code.isEmpty) return;
    try {
      final r = await Api.redeemCode(code);
      if (!mounted) return;
      toast(context, '${r['program']}: ${t('now available to join')}');
      refresh();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = addressName(widget.user);
    return RefreshIndicator(
      onRefresh: () async {
        refresh();
        try {
          await _data;
        } catch (e) {
          // shown below
        }
      },
      child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(20, 12, 20, 24), children: [
        Row(children: [
          Expanded(child: Text(t('Hare Krishna'), style: heading(21))),
          LangButton(),
          const SizedBox(width: 8),
          BellButton(),
          const SizedBox(width: 8),
          const SettingsButton(),
        ]),
        Transform.translate(
          offset: const Offset(0, -8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (name.isNotEmpty)
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(name, maxLines: 1, style: heading(20)),
              ),
            Text('${t(greeting())} · ${todayLabel()}', style: TextStyle(fontSize: 14, color: muted)),
          ]),
        ),
        const SizedBox(height: 4),
        OwnCelebration(user: widget.user),
        AnnouncementBox(future: _ann),
        const SizedBox(height: 12),
        if (_sessions != null) SessionsCard(future: _sessions!),
        FutureBuilder<_HomeData>(
          future: _data,
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(20), child: LinearProgressIndicator());
            if (s.hasError) return ErrorCard('${s.error}', onRetry: refresh);
            final d = s.data!;
            if (d.programs.isEmpty) return card(child: Text(t('No programs are available yet.'), style: TextStyle(color: muted, fontSize: 15)));
            int rank(Map<String, dynamic> p) {
              final items = d.sched[p['id'] as int];
              if (p['status'] == 'approved' && items != null && activeSeg(items) != null) return 0;
              return p['status'] == 'approved' ? 1 : 2;
            }

            final list = [...d.programs];
            list.sort((a, b) {
              final r = rank(a).compareTo(rank(b));
              return r != 0 ? r : (a['id'] as int).compareTo(b['id'] as int);
            });
            Widget cardFor(Map<String, dynamic> p) => ProgramCard(
                  key: ValueKey('pc${p['id']}'),
                  p: p,
                  items: d.sched[p['id'] as int],
                  startOpen: rank(p) == 0,
                  profileComplete: widget.profileComplete,
                  cel: _cel,
                  onChanged: () {
                    widget.onChanged();
                    refresh();
                  },
                );
            final open = list.where((p) => p['visibility'] != 'private').toList();
            final invited = list.where((p) => p['visibility'] == 'private').toList();
            Widget head(String s) => Padding(padding: const EdgeInsets.only(top: 4, bottom: 8), child: Text(t(s), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)));
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (open.isNotEmpty) head('Programs open for all'),
              for (final p in open) cardFor(p),
              if (invited.isNotEmpty) head('Invited programs and classes'),
              for (final p in invited) cardFor(p),
            ]);
          },
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(onPressed: redeem, icon: const Icon(Icons.vpn_key_outlined, size: 18), label: Text(t('I have an invite code'))),
        ),
      ]),
    );
  }
}

// ---------- Announcements (top of Home) ----------
class AnnouncementBox extends StatefulWidget {
  final Future<Map<String, dynamic>> future;
  const AnnouncementBox({super.key, required this.future});
  @override
  State<AnnouncementBox> createState() => _AnnouncementBoxState();
}

class _AnnouncementBoxState extends State<AnnouncementBox> {
  final PageController _pc = PageController();
  int page = 0;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  void _show(Map<String, dynamic> a) => showAnnouncement(context, a);

  @override
  Widget build(BuildContext context) {
    final sf = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.7).toDouble();
    return FutureBuilder<Map<String, dynamic>>(
      future: widget.future,
      builder: (c, s) {
        var list = <Map<String, dynamic>>[];
        if (s.hasData) list = (s.data!['announcements'] as List).cast<Map<String, dynamic>>();
        return Container(
          width: double.infinity,
          height: 104 * sf,
          decoration: BoxDecoration(color: cream, borderRadius: BorderRadius.circular(16)),
          child: list.isEmpty
              ? const Mantra()
              : Column(children: [
                  Expanded(
                    child: PageView.builder(
                      controller: _pc,
                      itemCount: list.length,
                      onPageChanged: (i) => setState(() => page = i),
                      itemBuilder: (c, i) {
                        final a = list[i];
                        final title = (a['title'] ?? '').toString();
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _show(a),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                            child: ClipRect(
                              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    if (title.isNotEmpty) Text('📣 $title', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                                    Text(a['body'].toString(), maxLines: title.isEmpty ? 4 : 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14.5, height: 1.3)),
                                    if (a['nominations'] == true) Text(a['i_nominated'] == true ? '✓ ${t('Nominated')}' : t('Tap to nominate'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: titleInk)),
                                  ]),
                                ),
                                if (a['has_image'] == true)
                                  Padding(
                                    padding: const EdgeInsets.only(left: 10, bottom: 8),
                                    child: SizedBox(width: 64, height: 64, child: AnnImage(id: a['id'] as int, height: 64)),
                                  ),
                              ]),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  if (list.length > 1)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8, top: 2),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        for (var i = 0; i < list.length; i++)
                          Container(
                            width: 7,
                            height: 7,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(shape: BoxShape.circle, color: i == page ? navy : border),
                          ),
                      ]),
                    )
                  else
                    const SizedBox(height: 8),
                ]),
        );
      },
    );
  }
}

// The Mahamantra, shown when there is no announcement.
class Mantra extends StatelessWidget {
  const Mantra({super.key});
  @override
  Widget build(BuildContext context) {
    TextStyle style;
    try {
      style = GoogleFonts.getFont('Tiro Devanagari Hindi', fontSize: 24, color: titleInk, height: 1.5);
    } catch (e) {
      style = TextStyle(fontSize: 24, color: titleInk, height: 1.5);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: [
            Text('हरे कृष्ण हरे कृष्ण कृष्ण कृष्ण हरे हरे', textAlign: TextAlign.center, maxLines: 1, style: style),
            Text('हरे राम हरे राम राम राम हरे हरे', textAlign: TextAlign.center, maxLines: 1, style: style),
          ]),
        ),
      ),
    );
  }
}

// ---------- Your own birthday / anniversary ----------
class OwnCelebration extends StatefulWidget {
  final Map<String, dynamic> user;
  const OwnCelebration({super.key, required this.user});
  @override
  State<OwnCelebration> createState() => _OwnCelebrationState();
}

class _OwnCelebrationState extends State<OwnCelebration> with SingleTickerProviderStateMixin {
  late final AnimationController _ac = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);

  @override
  void dispose() {
    _ac.dispose();
    super.dispose();
  }

  bool _today(dynamic v) {
    final d = DateTime.tryParse((v ?? '').toString());
    if (d == null) return false;
    final n = nowIn(330);
    return d.month == n.month && d.day == n.day;
  }

  Widget _card(String emoji, String title, String sub, String msg, String who, List<String> sparks) {
    final end = Color.lerp(navy, marigold, 0.5) ?? navy;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [navy, end]),
      ),
      child: Stack(children: [
        for (var i = 0; i < sparks.length; i++)
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _ac,
              builder: (c, child) => Align(
                alignment: Alignment(-0.9 + 1.8 * i / (sparks.length - 1 == 0 ? 1 : sparks.length - 1), -1.0 + 0.25 * ((_ac.value + i * 0.37) % 1.0)),
                child: child,
              ),
              child: Opacity(opacity: 0.9, child: Text(sparks[i], style: const TextStyle(fontSize: 18))),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              AnimatedBuilder(
                animation: _ac,
                builder: (c, child) => Transform.translate(offset: Offset(0, -6 * _ac.value), child: child),
                child: Container(
                  width: 70,
                  height: 70,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: marigold),
                  child: Text(emoji, style: const TextStyle(fontSize: 38)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(title, maxLines: 1, style: heading(26).copyWith(color: Colors.white))),
                  FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(who, maxLines: 1, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: marigold))),
                  FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(sub, maxLines: 1, style: const TextStyle(fontSize: 14, color: Colors.white))),
                ]),
              ),
            ]),
            const SizedBox(height: 10),
            Text(msg, style: const TextStyle(fontSize: 14, color: Color(0xFFEFF1FA), height: 1.35)),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.user;
    final who = addressName(u);
    final out = <Widget>[];
    if (_today(u['dob'])) {
      out.add(_card('🎂', t('Happy Birthday!'), t('Today is your special day'), t('May Lord Krishna shower His blessings on you today and always. May your devotional journey grow stronger every day.'), who, const ['🎉', '🎈', '✨', '🎁', '🎊']));
    }
    if (_today(u['anniversary'])) {
      out.add(_card('💞', t('Happy Anniversary!'), t('Celebrating your journey together'), t('May Radha Krishna bless your family with love, harmony and devotion. May your home always echo with the holy names.'), who, const ['💐', '✨', '🪔', '💞', '🎊']));
    }
    return Column(children: out);
  }
}

// ---------- A program on Home ----------
class ProgramCard extends StatefulWidget {
  final Map<String, dynamic> p;
  final List<Map<String, dynamic>>? items;
  final bool startOpen;
  final bool profileComplete;
  final Future<Map<String, dynamic>> cel;
  final VoidCallback onChanged;
  const ProgramCard({super.key, required this.p, required this.items, required this.startOpen, required this.profileComplete, required this.cel, required this.onChanged});
  @override
  State<ProgramCard> createState() => _ProgramCardState();
}

class _ProgramCardState extends State<ProgramCard> {
  late bool open = widget.startOpen;
  Future<Map<String, dynamic>>? _sched;
  Future<Map<String, dynamic>>? _ann;
  bool _week = false;

  int get id => widget.p['id'] as int;
  String get status => (widget.p['status'] ?? '').toString();
  bool get approved => status == 'approved';
  bool get manages => widget.p['manages'] == true;
  bool get canOpen => approved || manages;

  void _ensure() {
    if (widget.items == null && !approved && !manages) {
      final today = ymd(nowIn(330));
      _sched ??= Api.schedule(id, today, today);
    }
    if (canOpen) {
      _ann ??= Api.programAnnouncements(id);
    }
  }

  Future<void> _join() async {
    if (!widget.profileComplete) return toast(context, t('Please complete your profile first (Profile tab).'));
    try {
      await Api.join(id);
      widget.onChanged();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  Future<void> _leave() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text('${t('Leave')} ${widget.p['name']}? ${t('Your history is kept for a year in case you come back.')}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('Leave program'))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Api.leaveProgram(id);
      widget.onChanged();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  Future<void> _code() async {
    try {
      final r = await Api.inviteCode(id);
      if (!mounted) return;
      final code = r['code'].toString();
      final text = 'Hare Krishna! You are invited to join ${widget.p['name']} on the Daily Morning Program app. Invite code: $code\n${r['link']}\nIn the app, open Home and tap "I have an invite code".';
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('${t('Invite code')} · ${widget.p['name']}'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            SelectableText(code, style: heading(30)),
            const SizedBox(height: 6),
            Text(t('Anyone with this code can see this program and ask to join. You still approve each request.'), style: TextStyle(color: muted, fontSize: 13.5)),
          ]),
          actions: [
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: text));
                Navigator.pop(ctx);
                toast(context, t('Copied'));
              },
              child: Text(t('Copy')),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication);
              },
              child: Text(t('Share on WhatsApp')),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  Widget _segments(List<Map<String, dynamic>> items) {
    if (items.isEmpty) return Text(t('Nothing scheduled today.'), style: TextStyle(color: muted, fontSize: 14.5));
    final now = nowIn(330);
    final nm = now.hour * 60 + now.minute;
    final act = activeSeg(items);
    return Column(children: [
      for (var i = 0; i < items.length; i++)
        Builder(builder: (c) {
          final st = _m(items[i]['start_time'].toString());
          final en = i + 1 < items.length ? _m(items[i + 1]['start_time'].toString()) : st + 45;
          final live = nm >= st && nm < en;
          final done = nm >= en;
          final hi = act != null && act.idx == i;
          return Container(
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(border: i == items.length - 1 ? null : Border(bottom: BorderSide(color: hairline))),
            child: Row(children: [
              Expanded(
                child: Text('${_clk(items[i]['start_time'].toString())}  ${t(items[i]['segment'].toString())}',
                    style: TextStyle(fontSize: 14.5, fontWeight: hi ? FontWeight.w700 : FontWeight.w400)),
              ),
              Text(live ? t('Now') : done ? t('Done') : t('Upcoming'),
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: live ? const Color(0xFF8A5A00) : done ? const Color(0xFF1E6B45) : muted)),
            ]),
          );
        }),
    ]);
  }

  Widget _joinNow(List<Map<String, dynamic>> items, Seg a) {
    final it = items[a.idx];
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(a.live ? t('Live now').toUpperCase() : '${t('Starts in').toUpperCase()} ${a.minsToStart} ${t('min').toUpperCase()}',
            style: TextStyle(fontSize: 12.5, color: marigold, fontWeight: FontWeight.w700)),
        Text(it['segment'].toString(), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Colors.white)),
        if ((it['taker'] ?? '').toString().isNotEmpty) Text(it['taker'].toString(), style: const TextStyle(fontSize: 13.5, color: Color(0xFFD9DCEC))),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          height: 44,
          child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: marigold, foregroundColor: const Color(0xFF1B1D29)),
            onPressed: () => zoomSoon(context),
            child: Text(t('Join now'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
        ),
      ]),
    );
  }

  Widget _statusLine() {
    if (approved) return Text(t('Joined'), style: const TextStyle(color: Color(0xFF1E6B45), fontSize: 13, fontWeight: FontWeight.w700));
    if (status == 'pending') return Text(t('Awaiting approval'), style: const TextStyle(color: Color(0xFF8A5A00), fontSize: 13, fontWeight: FontWeight.w700));
    if (status == 'declined') return Text(t('Request declined'), style: TextStyle(color: muted, fontSize: 13));
    return Text(t(widget.p['visibility'] == 'private' ? 'By invitation' : 'Open to join'), style: TextStyle(color: muted, fontSize: 13));
  }

  Widget _actions() {
    Widget small(String label, VoidCallback f, {bool filled = false}) => Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: SizedBox(
              height: 38,
              child: filled
                  ? FilledButton(style: FilledButton.styleFrom(padding: EdgeInsets.zero), onPressed: f, child: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)))
                  : OutlinedButton(style: OutlinedButton.styleFrom(padding: EdgeInsets.zero), onPressed: f, child: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700))),
            ),
          ),
        );
    Widget link(String label, VoidCallback f) => TextButton(
          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: const Size(0, 36)),
          onPressed: f,
          child: Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: titleInk, fontSize: 14.5)),
        );
    if (canOpen) {
      return Row(children: [
        small(t('Open'), () {
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProgramPage(id: id, name: widget.p['name'].toString(), canManage: manages)));
        }, filled: true),
        if (manages) small(t('Announce'), () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AnnouncementForm(programId: id)))),
        small(t('Invite'), _invite),
      ]);
    }
    if (status == 'pending') {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Text(t('Awaiting approval'), style: const TextStyle(color: Color(0xFF8A5A00), fontWeight: FontWeight.w700, fontSize: 14.5)),
      );
    }
    if (status == 'declined') return link(t('Request again'), _join);
    if (status == 'left') return link(t('Join again'), _join);
    if (status == 'removed') return link(t('Ask to join again'), _join);
    return link(t('Join this program'), _join);
  }

  // Invite: friends on WhatsApp for everyone, and the invite code for managers.
  void _invite() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: ground,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.p['name'].toString(), style: heading(20)),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => InviteScreen(myName: addressName(Map<String, dynamic>.from((appData['user'] ?? {}) as Map)))));
                },
                icon: const Icon(Icons.group_add_outlined),
                label: Text(t('Invite friends on WhatsApp')),
              ),
            ),
            if (manages) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _code();
                  },
                  icon: const Icon(Icons.vpn_key_outlined),
                  label: Text(t('Share program invite code')),
                ),
              ),
            ],
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (open) _ensure();
    final items = widget.items;
    final act = (approved && items != null) ? activeSeg(items) : null;
    final badge = act == null ? null : (act.live ? t('Live now') : '${t('Starts in')} ${act.minsToStart} ${t('min')}');
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(16), border: act != null ? Border.all(color: navy, width: 1.5) : null),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() => open = !open),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(widget.p['name'].toString(), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  _statusLine(),
                ]),
              ),
              if (badge != null)
                Container(
                  margin: const EdgeInsets.only(right: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(20)),
                  child: Text(badge, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              Icon(open ? Icons.expand_less : Icons.expand_more, color: muted),
            ]),
          ),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (_ann != null)
                FutureBuilder<Map<String, dynamic>>(
                  future: _ann,
                  builder: (c, s) {
                    if (!s.hasData) return const SizedBox.shrink();
                    final list = (s.data!['announcements'] as List).cast<Map<String, dynamic>>();
                    return Column(children: [
                      for (final a in list)
                        GestureDetector(
                          onTap: () => showAnnouncement(context, a),
                          child: Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: cream, borderRadius: BorderRadius.circular(12)),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              if (a['has_image'] == true) Padding(padding: const EdgeInsets.only(bottom: 6), child: AnnImage(id: a['id'] as int, height: 120)),
                              Text('📣 ${(a['title'] ?? '').toString().isEmpty ? '' : '${a['title']}: '}${a['body']}', maxLines: 4, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, height: 1.3)),
                              if (a['nominations'] == true) Text(a['i_nominated'] == true ? '✓ ${t('Nominated')}' : t('Tap to nominate'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: titleInk)),
                            ]),
                          ),
                        ),
                    ]);
                  },
                ),
              if (act != null && items != null) _joinNow(items, act),
              if (items != null)
                _segments(items)
              else if (_sched != null)
                FutureBuilder<Map<String, dynamic>>(
                  future: _sched,
                  builder: (c, s) {
                    if (s.connectionState != ConnectionState.done) return const LinearProgressIndicator();
                    if (s.hasError) return Text('${s.error}', style: TextStyle(color: muted));
                    return _segments((s.data!['items'] as List).cast<Map<String, dynamic>>());
                  },
                )
              else
                Text(t('Nothing scheduled today.'), style: TextStyle(color: muted, fontSize: 14.5)),
              const SizedBox(height: 4),
              _actions(),
              if (canOpen)
                FutureBuilder<Map<String, dynamic>>(
                  future: widget.cel,
                  builder: (c, s) {
                    if (!s.hasData) return const SizedBox.shrink();
                    final all = (((s.data!['by_program'] as Map?)?['$id']) as List? ?? const []).cast<Map<String, dynamic>>();
                    if (all.isEmpty) return const SizedBox.shrink();
                    final today = all.where((i) => ((i['days_away'] as num?)?.toInt() ?? 0) == 0).toList();
                    final later = all.where((i) => ((i['days_away'] as num?)?.toInt() ?? 0) > 0).toList();
                    return Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(color: cream, borderRadius: BorderRadius.circular(12)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Padding(padding: const EdgeInsets.only(top: 4), child: Text(t('Birthdays and anniversaries today'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5))),
                        if (today.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(t('None today.'), style: TextStyle(color: muted, fontSize: 14))),
                        for (final i in today) CelebrationRow(item: i, program: widget.p['name'].toString()),
                        if (later.isNotEmpty)
                          TextButton(
                            style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 34), alignment: Alignment.centerLeft),
                            onPressed: () => setState(() => _week = !_week),
                            child: Text(_week ? t('Hide next 7 days') : '${t('Show next 7 days')} (${later.length})'),
                          ),
                        if (_week) for (final i in later) CelebrationRow(item: i, program: widget.p['name'].toString()),
                      ]),
                    );
                  },
                ),
              if (approved)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4), minimumSize: const Size(0, 34)),
                    onPressed: _leave,
                    child: Text(t('Leave program'), style: TextStyle(color: muted, fontSize: 13.5)),
                  ),
                ),
            ]),
          ),
      ]),
    );
  }
}

String _hiAddress(String s) => s.replaceAll(RegExp(r'Prabhuji$'), 'प्रभुजी').replaceAll(RegExp(r'Mataji$'), 'माताजी');

// The WhatsApp wishes text, in English or Hindi depending on the app language.
String wishText(Map<String, dynamic> item, String program) {
  final hi = lang.value == 'hi';
  final birthday = item['type'] == 'birthday';
  var who = addressName(item);
  if (who.isEmpty) who = item['name'].toString();
  var me = addressName(Map<String, dynamic>.from((appData['user'] ?? {}) as Map));
  if (hi) {
    who = _hiAddress(who);
    me = _hiAddress(me);
    final head = 'हरे कृष्ण $who! 🙏';
    final wish = birthday
        ? 'आपको कृष्णभावनाभावित जन्मदिन की हार्दिक शुभकामनाएँ! 🎂🎉🎈'
        : 'आपको कृष्णभावनाभावित विवाह वर्षगांठ की हार्दिक शुभकामनाएँ! 💐🎉🎊';
    const bless = 'भगवान श्रीकृष्ण आप पर सदा अपनी कृपा बरसाते रहें और आप इस अद्भुत आध्यात्मिक कार्यक्रम का हिस्सा बने रहें। कृष्णभावनामृत में आपके उत्तम स्वास्थ्य और कुशलता की प्रार्थना है। 🌸';
    return '$head\n\n$wish\n\n$bless\n\nसादर,\n$me\n$program';
  }
  final head = 'Hare Krishna $who! 🙏';
  final wish = birthday ? 'Wishing you a very happy Krishna conscious birthday! 🎂🎉🎈' : 'Wishing you a very happy Krishna conscious marriage anniversary! 💐🎉🎊';
  const bless = 'May Lord Krishna shower His blessings on you always, and may you continue to remain a part of this wonderful spiritual program. Praying for your good health and well-being in Krishna consciousness. 🌸';
  return '$head\n\n$wish\n\n$bless\n\nYours sincerely,\n$me\n$program';
}

class CelebrationRow extends StatelessWidget {
  final Map<String, dynamic> item;
  final String program;
  const CelebrationRow({super.key, required this.item, this.program = ''});
  @override
  Widget build(BuildContext context) {
    final birthday = item['type'] == 'birthday';
    final phone = item['phone']?.toString();
    final away = (item['days_away'] as num?)?.toInt() ?? 0;
    final name = item['name'].toString();
    final kind = t(birthday ? 'Birthday' : 'Anniversary');
    final when = away == 0 ? t('Today') : '${dayShort(item['date'].toString())} · ${t('In')} $away ${t('days')}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        Avatar(userId: (item['id'] as num?)?.toInt() ?? 0, name: name, hasPhoto: item['has_photo'] == 1 || item['has_photo'] == true, size: 38),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text('${birthday ? '🎂' : '💐'} $kind · $when', style: TextStyle(fontSize: 12.5, color: muted)),
          ]),
        ),
        if (phone != null && away == 0)
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 36), padding: const EdgeInsets.symmetric(horizontal: 12)),
            onPressed: () => launchUrl(Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent(wishText(item, program))}'), mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.chat_bubble_outline, size: 16),
            label: Text(t('Send wishes'), style: const TextStyle(fontSize: 13.5)),
          ),
      ]),
    );
  }
}
