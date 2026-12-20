import 'package:flutter/material.dart';

import 'package:dmp/core/api.dart';
import 'package:dmp/core/i18n.dart';
import 'package:dmp/main.dart';
import 'package:dmp/screens/progress.dart';
import 'package:dmp/core/settings.dart';
import 'package:dmp/ui/ui.dart';

String clock12(int minutes) {
  final m = minutes % 1440;
  final h = m ~/ 60;
  final mm = (m % 60).toString().padLeft(2, '0');
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12:$mm ${h < 12 ? 'am' : 'pm'}';
}

String clock12Text(String? hhmm) {
  if (hhmm == null || hhmm.length < 5) return '–';
  return clock12(int.parse(hhmm.substring(0, 2)) * 60 + int.parse(hhmm.substring(3, 5)));
}

String signed(num v) => v > 0 ? '+$v' : '$v';

const _partNames = {
  'wake': 'Wake up',
  'rest': 'Day rest',
  'sleep': 'Night sleep',
  'book': 'Book reading',
  'lecture': 'Lecture hearing',
  'rounds': 'Rounds chanted',
  'morning': 'Morning worship',
  'evening': 'Evening worship',
};

// ---------- The Sadhana tab: my card, and attendance ----------
class SadhanaHome extends StatefulWidget {
  const SadhanaHome({super.key});
  @override
  State<SadhanaHome> createState() => _SadhanaHomeState();
}

class _SadhanaHomeState extends State<SadhanaHome> {
  int tab = 0;
  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TabHeader(t('Sadhana')),
          const SizedBox(height: 10),
          Row(children: [
            Pill(t('My sadhana card'), tab == 0, () => setState(() => tab = 0)),
            const SizedBox(width: 8),
            Pill(t('Attendance'), tab == 1, () => setState(() => tab = 1)),
          ]),
        ]),
      ),
      Expanded(child: tab == 0 ? const MyCardView() : const AttendanceView()),
    ]);
  }
}

class MyCardView extends StatefulWidget {
  const MyCardView({super.key});
  @override
  State<MyCardView> createState() => _MyCardViewState();
}

class _MyCardViewState extends State<MyCardView> {
  String period = '7';
  late Future<Map<String, dynamic>> data = Api.sadhanaSummary(period);

  Future<void> refresh() async {
    setState(() => data = Api.sadhanaSummary(period));
    try {
      await data;
    } catch (e) {
      // shown on screen
    }
  }

  String get periodName => t(periods.firstWhere((p) => p[0] == period, orElse: () => periods.first)[1]);

  Widget stat(String value, String label) {
    return Expanded(
      child: card(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: Column(children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700))),
          const SizedBox(height: 2),
          Text(label, textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 12.5)),
        ]),
      ),
    );
  }

  String dayName(String ymdStr, int i) {
    if (i == 0) return t('Today');
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final d = DateTime.tryParse(ymdStr);
    return d == null ? ymdStr : '${d.day} ${m[d.month - 1]}';
  }

  // Three figures in a row with short vertical lines between them (the lines stop short of the edges).
  Widget avgRow(List<Widget> cells) {
    return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      for (var i = 0; i < cells.length; i++) ...[
        if (i > 0) Container(width: 1.5, height: 40, margin: const EdgeInsets.symmetric(vertical: 4), color: navy.withOpacity(0.55)),
        cells[i],
      ],
    ]);
  }

  Widget avg(String value, String label) {
    return Expanded(
      child: Column(children: [
        FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
        const SizedBox(height: 2),
        Text(label, textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 12.5)),
      ]),
    );
  }

  Widget chart(List<Map<String, dynamic>> series) {
    var maxAbs = 1.0;
    for (final s in series) {
      final v = ((s['points'] as num?) ?? 0).abs().toDouble();
      if (v > maxAbs) maxAbs = v;
    }
    return SizedBox(
      height: 150,
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final s in series)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1.5),
              child: Column(children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: FractionallySizedBox(
                      heightFactor: ((((s['points'] as num?) ?? 0).toDouble().clamp(0.0, maxAbs)) / maxAbs).clamp(0.0, 1.0).toDouble(),
                      widthFactor: 0.8,
                      child: Container(decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(3))),
                    ),
                  ),
                ),
                Container(height: 1, color: hairline),
                Expanded(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: FractionallySizedBox(
                      heightFactor: (((-((s['points'] as num?) ?? 0).toDouble()).clamp(0.0, maxAbs)) / maxAbs).clamp(0.0, 1.0).toDouble(),
                      widthFactor: 0.8,
                      child: Container(decoration: BoxDecoration(color: const Color(0xFFC0392B), borderRadius: BorderRadius.circular(3))),
                    ),
                  ),
                ),
              ]),
            ),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(20, 12, 20, 24), children: [
        FutureBuilder<Map<String, dynamic>>(
          future: data,
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
            if (s.hasError) return ErrorCard(s.error.toString(), onRetry: refresh);
            final d = s.data!;
            final recent = ((d['recent'] as List?) ?? []).cast<Map<String, dynamic>>();
            final series = ((d['series'] as List?) ?? []).cast<Map<String, dynamic>>();
            final committed = (d['committed'] as num?)?.toInt() ?? 0;
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              DropdownButtonFormField<String>(
                isExpanded: true,
                value: period,
                decoration: InputDecoration(labelText: t('Period')),
                items: [for (final p in periods) DropdownMenuItem<String>(value: p[0], child: Text(t(p[1]), overflow: TextOverflow.ellipsis))],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() {
                    period = v;
                    data = Api.sadhanaSummary(period);
                  });
                },
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(16)),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${d['total'] ?? 0}', style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: Colors.white, height: 1.05)),
                      Text('${t('Sadhana points')} · $periodName', style: const TextStyle(color: Color(0xFFE3E6F5), fontSize: 14)),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text('${d['days_filled'] ?? 0} / ${d['period_span'] ?? 0}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Colors.white)),
                    Text(t('days filled'), style: const TextStyle(color: Color(0xFFE3E6F5), fontSize: 12.5)),
                  ]),
                ]),
              ),
              const SizedBox(height: 10),
              card(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t('My averages'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                  const SizedBox(height: 10),
                  avgRow([
                    avg(clock12Text(d['avg_wake']?.toString()), t('Wake-up')),
                    avg(clock12Text(d['avg_sleep']?.toString()), t('Sleep')),
                    avg('${d['avg_points'] ?? 0}', t('Points a day')),
                  ]),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8), child: Container(height: 1.5, color: navy.withOpacity(0.55))),
                  avgRow([
                    avg('${d['avg_rounds'] ?? 0}', t('Rounds')),
                    avg('${d['avg_book'] ?? 0} min', t('Reading')),
                    avg('${d['avg_lecture'] ?? 0} min', t('Hearing')),
                  ]),
                  const SizedBox(height: 10),
                  Text('${t('Best day')}: ${d['best_day'] ?? 0} ${t('points')}', style: TextStyle(color: muted, fontSize: 13)),
                ]),
              ),
              const SizedBox(height: 14),
              Text(t('Fill your Sadhana'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              if (committed == 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(t('Set the rounds you are committed to chant in Profile, to earn points for chanting.'), style: const TextStyle(color: Color(0xFF8A5A00), fontSize: 13.5)),
                ),
              const SizedBox(height: 8),
              Row(children: [
                for (var i = 0; i < recent.length; i++)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () async {
                          final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => SadhanaCardForm(day: recent[i]['day'].toString())));
                          if (ok == true && mounted) refresh();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
                          decoration: BoxDecoration(color: recent[i]['filled'] == true ? cream : surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: recent[i]['filled'] == true ? navy : border)),
                          child: Column(children: [
                            FittedBox(fit: BoxFit.scaleDown, child: Text(dayName(recent[i]['day'].toString(), i), maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(recent[i]['filled'] == true ? '${signed((recent[i]['points'] as num).toInt())} ${t('pts')}' : t('Fill now'),
                                  style: TextStyle(fontSize: 12.5, color: recent[i]['filled'] == true ? navy : muted, fontWeight: FontWeight.w700)),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ),
              ]),
              const SizedBox(height: 14),
              card(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${t('Points')} · $periodName', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 10),
                  if (series.isEmpty) Text(t('Nothing to show yet.'), style: TextStyle(color: muted)) else chart(series),
                ]),
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ScoringScreen())),
                    icon: const Icon(Icons.table_chart_outlined, size: 18),
                    label: Text(t('Scoring table')),
                  ),
                ),
              ]),
              const SizedBox(height: 6),
              Text('${t('Best possible day')}: ${d['max_per_day'] ?? ''} ${t('points')}', style: TextStyle(color: muted, fontSize: 13)),
            ]);
          },
        ),
      ]),
    );
  }
}

// ---------- Filling one day's card ----------
class SadhanaCardForm extends StatefulWidget {
  final String day;
  const SadhanaCardForm({super.key, required this.day});
  @override
  State<SadhanaCardForm> createState() => _SadhanaCardFormState();
}

class _SadhanaCardFormState extends State<SadhanaCardForm> {
  bool loading = true;
  bool busy = false;
  String? error;
  bool editable = true;
  int committed = 0;
  int? wake;
  int? sleep;
  bool morning = false;
  bool evening = false;
  final rest = TextEditingController();
  final rounds = TextEditingController();
  final book = TextEditingController();
  final lecture = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [rest, rounds, book, lecture]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final r = await Api.sadhanaCard(widget.day);
      final c = r['card'] as Map<String, dynamic>?;
      if (!mounted) return;
      setState(() {
        committed = (r['committed'] as num?)?.toInt() ?? 0;
        editable = r['editable'] == true;
        if (c != null) {
          wake = (c['wake_min'] as num?)?.toInt();
          sleep = (c['sleep_min'] as num?)?.toInt();
          rest.text = '${c['rest_min'] ?? 0}';
          rounds.text = '${c['rounds'] ?? 0}';
          book.text = '${c['book_min'] ?? 0}';
          lecture.text = '${c['lecture_min'] ?? 0}';
          morning = (c['morning'] ?? 0) == 1 || c['morning'] == true;
          evening = (c['evening'] ?? 0) == 1 || c['evening'] == true;
        }
        loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          error = e.toString();
          loading = false;
        });
      }
    }
  }

  Future<void> _pickTime(bool isWake) async {
    final cur = isWake ? wake : sleep;
    final init = cur != null ? TimeOfDay(hour: (cur ~/ 60) % 24, minute: cur % 60) : (isWake ? const TimeOfDay(hour: 5, minute: 0) : const TimeOfDay(hour: 22, minute: 0));
    final p = await showTimePicker(context: context, initialTime: init);
    if (p == null) return;
    setState(() {
      if (isWake) {
        wake = p.hour * 60 + p.minute;
      } else {
        sleep = p.hour * 60 + p.minute;
      }
    });
  }

  int _n(TextEditingController c) => int.tryParse(c.text.trim()) ?? 0;

  Future<void> _save() async {
    setState(() => busy = true);
    try {
      final r = await Api.saveSadhanaCard({
        'day': widget.day,
        'wake_min': wake,
        'sleep_min': sleep,
        'rest_min': _n(rest),
        'rounds': _n(rounds),
        'book_min': _n(book),
        'lecture_min': _n(lecture),
        'morning': morning,
        'evening': evening,
      });
      if (!mounted) return;
      final detail = (r['detail'] as Map).cast<String, dynamic>();
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('${signed((r['points'] as num).toInt())} ${t('points')}'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final k in _partNames.keys)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(children: [
                  Expanded(child: Text(t(_partNames[k]!))),
                  Text(signed((detail[k] as num?) ?? 0), style: TextStyle(fontWeight: FontWeight.w700, color: ((detail[k] as num?) ?? 0) < 0 ? const Color(0xFFC0392B) : titleInk)),
                ]),
              ),
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('Close')))],
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        toast(context, e.toString());
      }
    }
  }

  Widget timeRow(String label, int? v, bool isWake, String hint) {
    return InkWell(
      onTap: editable ? () => _pickTime(isWake) : null,
      child: InputDecorator(
        decoration: InputDecoration(labelText: label, helperText: hint),
        child: Row(children: [
          Expanded(child: Text(v == null ? t('Tap to set') : clock12(v), style: TextStyle(fontSize: 16, color: v == null ? muted : titleInk))),
          Icon(Icons.access_time, color: muted),
        ]),
      ),
    );
  }

  Widget numField(String label, TextEditingController c, {String? hint}) {
    return TextField(
      controller: c,
      enabled: editable,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: label, helperText: hint),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${t('Sadhana card')} · ${dayShort(widget.day)}'), backgroundColor: ground),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? Padding(padding: const EdgeInsets.all(20), child: ErrorCard(error!, onRetry: _load))
              : ListView(padding: const EdgeInsets.all(20), children: [
                  if (!editable)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(t('This day is too old to change.'), style: const TextStyle(color: Color(0xFF8A5A00), fontWeight: FontWeight.w700)),
                    ),
                  timeRow(t('Wake-up time'), wake, true, t('When you got up this morning')),
                  const SizedBox(height: 12),
                  numField(t('Day rest (minutes)'), rest, hint: t('0 if you did not rest')),
                  const SizedBox(height: 12),
                  timeRow(t('Night sleep time'), sleep, false, t('When you went to sleep this night (after midnight counts as late)')),
                  const SizedBox(height: 12),
                  numField(t('Rounds chanted'), rounds, hint: committed > 0 ? '${t('Your commitment')}: $committed ${t('rounds')}' : t('Set your committed rounds in Profile')),
                  const SizedBox(height: 12),
                  numField(t('Book reading (minutes)'), book),
                  const SizedBox(height: 12),
                  numField(t('Lecture hearing (minutes)'), lecture),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: morning,
                    onChanged: editable ? (v) => setState(() => morning = v) : null,
                    title: Text(t('Morning deity worship with full arati')),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: evening,
                    onChanged: editable ? (v) => setState(() => evening = v) : null,
                    title: Text(t('Evening deity worship with full arati')),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 50,
                    child: FilledButton(
                      onPressed: (busy || !editable) ? null : _save,
                      child: Text(busy ? '…' : t('Save card'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ]),
    );
  }
}

// ---------- Scoring table (everyone can see it) ----------
String _ladderLimit(String key, Map<String, dynamic> l, num lim) {
  final before = l['mode'] == 'before';
  if (key == 'wake' || key == 'sleep') {
    final text = lim == 1440 ? t('12:00 am (midnight)') : clock12(lim.toInt());
    return '${t('Before')} $text';
  }
  if (lim == 0) return t('None (0 min)');
  return before ? '${t('Before')} $lim' : '${t('Up to')} $lim ${t('min')}';
}

String _ladderOther(String key, Map<String, dynamic> l) {
  final steps = (l['steps'] as List);
  final last = steps.isEmpty ? 0 : (steps.last as List)[0] as num;
  if (key == 'wake') return '${t('After')} ${clock12(last.toInt())}';
  if (key == 'sleep') return t('After midnight');
  return '${t('More than')} $last ${t('min')}';
}

class ScoringScreen extends StatefulWidget {
  const ScoringScreen({super.key});
  @override
  State<ScoringScreen> createState() => _ScoringScreenState();
}

class _ScoringScreenState extends State<ScoringScreen> {
  late Future<Map<String, dynamic>> future = Api.sadhanaConfig();

  Widget section(String key, Map<String, dynamic> cfg) {
    final l = (cfg[key] as Map).cast<String, dynamic>();
    final steps = (l['steps'] as List).cast<List>();
    return card(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t(_partNames[key]!), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
        const SizedBox(height: 4),
        for (final s in steps) ...[line(_ladderLimit(key, l, s[0] as num), s[1] as num), Divider(height: 1, thickness: 1, color: hairline)],
        line(_ladderOther(key, l), l['otherwise'] as num),
      ]),
    );
  }

  Widget line(String label, num pts) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        Expanded(child: Text(label, style: const TextStyle(fontSize: 14.5))),
        Text(signed(pts), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, color: pts < 0 ? const Color(0xFFC0392B) : titleInk)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('Scoring table')), backgroundColor: ground),
      body: FutureBuilder<Map<String, dynamic>>(
        future: future,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (s.hasError) return Padding(padding: const EdgeInsets.all(20), child: ErrorCard(s.error.toString(), onRetry: () => setState(() => future = Api.sadhanaConfig())));
          final cfg = (s.data!['config'] as Map).cast<String, dynamic>();
          final rounds = (cfg['rounds'] as Map).cast<String, dynamic>();
          final rem = (cfg['reminders'] as Map).cast<String, dynamic>();
          return ListView(padding: const EdgeInsets.all(20), children: [
            for (final k in const ['wake', 'rest', 'sleep', 'book', 'lecture']) ...[section(k, cfg), const SizedBox(height: 10)],
            card(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('Rounds chanted'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                const SizedBox(height: 4),
                Text('${t('Chant at least the rounds you committed to and earn')} ${rounds['per_two']} ${t('points for every 2 committed rounds, up to')} ${rounds['max']}. ${t('Chant fewer and you earn 0.')}', style: const TextStyle(fontSize: 14.5, height: 1.3)),
              ]),
            ),
            const SizedBox(height: 10),
            card(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('Deity worship with full arati'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                const SizedBox(height: 4),
                line(t('Morning'), cfg['morning'] as num),
                Divider(height: 1, thickness: 1, color: hairline),
                line(t('Evening'), cfg['evening'] as num),
              ]),
            ),
            const SizedBox(height: 10),
            Text(
              '${t('Best possible day')}: ${s.data!['max_per_day']} ${t('points')}.\n${t('You can fill or change the last')} ${cfg['edit_days']} ${t('days.')}'
              '${rem['enabled'] == true ? '\n${t('Reminders')}: ${clock12Text(rem['evening']?.toString())} ${t('and')} ${clock12Text(rem['morning']?.toString())}.' : ''}',
              style: TextStyle(color: muted, fontSize: 13.5, height: 1.35),
            ),
            if (s.data!['can_edit'] == true) ...[
              const SizedBox(height: 14),
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                  onPressed: () async {
                    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => SadhanaSettingsScreen(config: cfg)));
                    if (ok == true && mounted) setState(() => future = Api.sadhanaConfig());
                  },
                  icon: const Icon(Icons.tune),
                  label: Text(t('Edit points and reminders')),
                ),
              ),
            ],
          ]);
        },
      ),
    );
  }
}

// ---------- Admins: change the points table and reminders ----------
class _LadderEdit {
  final String key;
  final bool isTime; // limits shown as HH:MM
  final List<TextEditingController> limits;
  final List<TextEditingController> pts;
  final TextEditingController other;
  _LadderEdit(this.key, this.isTime, this.limits, this.pts, this.other);
}

class SadhanaSettingsScreen extends StatefulWidget {
  final Map<String, dynamic> config;
  const SadhanaSettingsScreen({super.key, required this.config});
  @override
  State<SadhanaSettingsScreen> createState() => _SadhanaSettingsScreenState();
}

class _SadhanaSettingsScreenState extends State<SadhanaSettingsScreen> {
  final ladders = <String, _LadderEdit>{};
  late final TextEditingController perTwo;
  late final TextEditingController maxRounds;
  late final TextEditingController morning;
  late final TextEditingController evening;
  late final TextEditingController editDays;
  late final TextEditingController remEvening;
  late final TextEditingController remMorning;
  bool remOn = true;
  bool busy = false;

  String _hhmm(int m) => '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    final c = widget.config;
    for (final k in const ['wake', 'rest', 'sleep', 'book', 'lecture']) {
      final l = (c[k] as Map).cast<String, dynamic>();
      final steps = (l['steps'] as List).cast<List>();
      final time = k == 'wake' || k == 'sleep';
      ladders[k] = _LadderEdit(
        k,
        time,
        [for (final s in steps) TextEditingController(text: time ? _hhmm((s[0] as num).toInt()) : '${s[0]}')],
        [for (final s in steps) TextEditingController(text: '${s[1]}')],
        TextEditingController(text: '${l['otherwise']}'),
      );
    }
    final r = (c['rounds'] as Map).cast<String, dynamic>();
    perTwo = TextEditingController(text: '${r['per_two']}');
    maxRounds = TextEditingController(text: '${r['max']}');
    morning = TextEditingController(text: '${c['morning']}');
    evening = TextEditingController(text: '${c['evening']}');
    editDays = TextEditingController(text: '${c['edit_days']}');
    final rem = (c['reminders'] as Map).cast<String, dynamic>();
    remOn = rem['enabled'] != false;
    remEvening = TextEditingController(text: '${rem['evening']}');
    remMorning = TextEditingController(text: '${rem['morning']}');
  }

  @override
  void dispose() {
    for (final l in ladders.values) {
      for (final c in [...l.limits, ...l.pts, l.other]) {
        c.dispose();
      }
    }
    for (final c in [perTwo, maxRounds, morning, evening, editDays, remEvening, remMorning]) {
      c.dispose();
    }
    super.dispose();
  }

  int _int(TextEditingController c, String what) {
    final v = int.tryParse(c.text.trim());
    if (v == null) throw FormatException('$what: ${t('please enter a number')}');
    return v;
  }

  int _time(TextEditingController c, String what) {
    final p = c.text.trim().split(':');
    final h = p.length == 2 ? int.tryParse(p[0]) : null;
    final m = p.length == 2 ? int.tryParse(p[1]) : null;
    if (h == null || m == null || m < 0 || m > 59) throw FormatException('$what: ${t('use the form 04:30')}');
    return h * 60 + m;
  }

  Future<void> _save() async {
    try {
      final body = <String, dynamic>{};
      for (final e in ladders.entries) {
        final l = e.value;
        final name = t(_partNames[e.key]!);
        body[e.key] = {
          'steps': [
            for (var i = 0; i < l.limits.length; i++) [l.isTime ? _time(l.limits[i], name) : _int(l.limits[i], name), _int(l.pts[i], name)],
          ],
          'otherwise': _int(l.other, name),
        };
      }
      body['rounds'] = {'per_two': _int(perTwo, t('Rounds chanted')), 'max': _int(maxRounds, t('Rounds chanted'))};
      body['morning'] = _int(morning, t('Morning worship'));
      body['evening'] = _int(evening, t('Evening worship'));
      body['edit_days'] = _int(editDays, t('Days allowed to edit'));
      body['reminders'] = {'enabled': remOn, 'evening': remEvening.text.trim(), 'morning': remMorning.text.trim()};
      setState(() => busy = true);
      await Api.saveSadhanaConfig(body);
      if (!mounted) return;
      toast(context, t('Saved'));
      Navigator.pop(context, true);
    } on FormatException catch (e) {
      toast(context, e.message);
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        toast(context, e.toString());
      }
    }
  }

  Widget num_(TextEditingController c, String label, {bool signedNum = true, TextInputType? type}) {
    return TextField(
      controller: c,
      keyboardType: type ?? TextInputType.numberWithOptions(signed: signedNum),
      decoration: InputDecoration(labelText: label, isDense: true),
    );
  }

  Widget ladderCard(String key) {
    final l = ladders[key]!;
    final unit = key == 'wake' || key == 'sleep' ? t('Before (24-hour, 04:30)') : t('Up to (minutes)');
    return card(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t(_partNames[key]!), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
        const SizedBox(height: 8),
        for (var i = 0; i < l.limits.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Expanded(flex: 3, child: num_(l.limits[i], unit, type: l.isTime ? TextInputType.datetime : TextInputType.number)),
              const SizedBox(width: 10),
              Expanded(flex: 2, child: num_(l.pts[i], t('Points'))),
            ]),
          ),
        Row(children: [
          Expanded(flex: 3, child: Text(t('Anything later / more'), style: TextStyle(color: muted))),
          const SizedBox(width: 10),
          Expanded(flex: 2, child: num_(l.other, t('Points'))),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('Edit points and reminders')), backgroundColor: ground),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text(t('Changes apply from now on. Days already saved keep their points.'), style: TextStyle(color: muted, fontSize: 13.5)),
        const SizedBox(height: 10),
        for (final k in const ['wake', 'rest', 'sleep', 'book', 'lecture']) ...[ladderCard(k), const SizedBox(height: 10)],
        card(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('Rounds and worship'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: num_(perTwo, t('Points per 2 committed rounds'))),
              const SizedBox(width: 10),
              Expanded(child: num_(maxRounds, t('Maximum for rounds'))),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: num_(morning, t('Morning worship points'))),
              const SizedBox(width: 10),
              Expanded(child: num_(evening, t('Evening worship points'))),
            ]),
          ]),
        ),
        const SizedBox(height: 10),
        card(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('Editing and reminders'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
            const SizedBox(height: 8),
            num_(editDays, t('How many days back can be filled'), signedNum: false),
            SwitchListTile(contentPadding: EdgeInsets.zero, value: remOn, onChanged: (v) => setState(() => remOn = v), title: Text(t('Send reminders'))),
            Row(children: [
              Expanded(child: num_(remEvening, t('Evening reminder (24-hour)'), type: TextInputType.datetime)),
              const SizedBox(width: 10),
              Expanded(child: num_(remMorning, t('Morning reminder (24-hour)'), type: TextInputType.datetime)),
            ]),
            const SizedBox(height: 6),
            Text(t('Evening: for today. Morning: for yesterday, if still empty.'), style: TextStyle(color: muted, fontSize: 13)),
          ]),
        ),
        const SizedBox(height: 14),
        SizedBox(height: 50, child: FilledButton(onPressed: busy ? null : _save, child: Text(busy ? '…' : t('Save'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)))),
      ]),
    );
  }
}
