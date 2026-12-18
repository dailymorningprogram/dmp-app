import 'package:flutter/material.dart';

import 'api.dart';
import 'i18n.dart';
import 'main.dart';
import 'ui.dart';

// "2h 05m" style text for a number of minutes.
String hm(num minutes) {
  final total = minutes.round();
  final h = total ~/ 60;
  final m = total % 60;
  return h > 0 ? '${h}h ${two(m)}m' : '${m}m';
}

Future<List<Map<String, dynamic>>> usablePrograms() async {
  final r = await Api.programs();
  return (r['programs'] as List).cast<Map<String, dynamic>>().where((p) => p['status'] == 'approved' || isSuperAdmin).toList();
}

// ---------- Sadhana: my streak, minutes and weekly chart ----------
class SadhanaTab extends StatefulWidget {
  const SadhanaTab({super.key});
  @override
  State<SadhanaTab> createState() => _SadhanaTabState();
}

class _SadhanaTabState extends State<SadhanaTab> {
  List<Map<String, dynamic>> list = [];
  int? sel; // null means all programs together
  late Future<Map<String, dynamic>> data = Api.sadhana(null);

  @override
  void initState() {
    super.initState();
    usablePrograms().then((l) {
      if (mounted) setState(() => list = l);
    }).catchError((_) {});
  }

  int? get pid => sel == null || sel! >= list.length ? null : list[sel!]['id'] as int;

  void pick(int? i) => setState(() {
        sel = i;
        data = Api.sadhana(pid);
      });

  Future<void> refresh() async {
    setState(() => data = Api.sadhana(pid));
    try {
      await data;
    } catch (e) {
      // the screen shows the error
    }
  }

  Widget stat(String value, String label) {
    return Expanded(
      child: card(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Column(children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700))),
          const SizedBox(height: 2),
          Text(label, textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 12.5)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(20, 16, 20, 20), children: [
        TabHeader(t('Sadhana')),
        const SizedBox(height: 10),
        if (list.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              Pill(t('All'), sel == null, () => pick(null)),
              for (var i = 0; i < list.length; i++) Pill(list[i]['name'].toString(), sel == i, () => pick(i)),
            ]),
          ),
        FutureBuilder<Map<String, dynamic>>(
          future: data,
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
            if (s.hasError) return card(child: Text('${s.error}', style: TextStyle(color: muted)));
            final d = s.data!;
            final week = (d['week'] as List).cast<Map<String, dynamic>>();
            final maxMin = week.fold<int>(60, (m, w) => (w['minutes'] as int) > m ? w['minutes'] as int : m);
            final badges = (d['badges'] as List).cast<Map<String, dynamic>>();
            final streak = d['streak'] as int;
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(16)),
                child: Row(children: [
                  const Icon(Icons.local_fire_department, size: 44, color: Color(0xFFFFB02E)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('$streak', style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w700, color: Colors.white, height: 1.05)),
                      Text(t('day streak'), style: const TextStyle(color: Color(0xFFE3E6F5), fontSize: 14)),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text('${d['points']}', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: marigold)),
                    Text(t('points'), style: const TextStyle(color: Color(0xFFE3E6F5), fontSize: 14)),
                  ]),
                ]),
              ),
              const SizedBox(height: 10),
              Row(children: [
                stat(hm(d['week_minutes'] as int), t('This week')),
                const SizedBox(width: 8),
                stat(hm(d['total_minutes'] as int), t('Total time')),
                const SizedBox(width: 8),
                stat('${d['month_days']}', t('Days this month')),
              ]),
              const SizedBox(height: 10),
              card(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t('This week'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 120,
                    child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      for (final w in week)
                        Expanded(
                          child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                            if ((w['minutes'] as int) > 0) Text('${w['minutes']}', style: TextStyle(fontSize: 10.5, color: muted)),
                            const SizedBox(height: 2),
                            Container(
                              width: 22,
                              height: ((w['minutes'] as int) / maxMin * 80).clamp(4.0, 80.0).toDouble(),
                              decoration: BoxDecoration(
                                color: w['future'] == true ? hairline : ((w['minutes'] as int) > 0 ? navy : border),
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(w['label'].toString(), style: TextStyle(fontSize: 12, color: muted)),
                          ]),
                        ),
                    ]),
                  ),
                  Text(t('Minutes attended each day.'), style: TextStyle(fontSize: 12, color: muted)),
                ]),
              ),
              const SizedBox(height: 10),
              card(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t('Badges'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final b in badges)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: b['earned'] == true ? marigold : Colors.transparent,
                          border: Border.all(color: b['earned'] == true ? marigold : border),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(b['earned'] == true ? Icons.emoji_events : Icons.lock_outline, size: 15, color: b['earned'] == true ? const Color(0xFF1B1D29) : muted),
                          const SizedBox(width: 5),
                          Text(b['name'].toString(), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: b['earned'] == true ? const Color(0xFF1B1D29) : muted)),
                        ]),
                      ),
                  ]),
                  const SizedBox(height: 8),
                  Text(t('One missed day in a week does not break your streak.'), style: TextStyle(fontSize: 12, color: muted)),
                ]),
              ),
            ]);
          },
        ),
      ]),
    );
  }
}

// ---------- Leaderboard ----------
class LeaderboardTab extends StatefulWidget {
  const LeaderboardTab({super.key});
  @override
  State<LeaderboardTab> createState() => _LeaderboardTabState();
}

class _LeaderboardTabState extends State<LeaderboardTab> {
  List<Map<String, dynamic>> list = [];
  int sel = 0;
  String period = 'week';
  Future<Map<String, dynamic>>? data;

  @override
  void initState() {
    super.initState();
    usablePrograms().then((l) {
      if (!mounted) return;
      setState(() {
        list = l;
        _load();
      });
    }).catchError((_) {});
  }

  void _load() {
    if (list.isEmpty) return;
    data = Api.leaderboard(list[sel.clamp(0, list.length - 1).toInt()]['id'] as int, period);
  }

  Future<void> refresh() async {
    setState(_load);
    try {
      await data;
    } catch (e) {
      // the screen shows the error
    }
  }

  Widget row(Map<String, dynamic> r) {
    final me = r['me'] == true;
    final rank = r['rank'] as int;
    final medal = rank == 1 ? '🥇' : rank == 2 ? '🥈' : rank == 3 ? '🥉' : '$rank';
    return Container(
      constraints: const BoxConstraints(minHeight: 54),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: me ? cream : Colors.transparent, borderRadius: BorderRadius.circular(10)),
      child: Row(children: [
        SizedBox(width: 34, child: Text(medal, style: TextStyle(fontSize: rank <= 3 ? 20 : 15, fontWeight: FontWeight.w700, color: muted))),
        Avatar(userId: r['id'] as int, name: r['name'].toString(), hasPhoto: r['has_photo'] == 1 || r['has_photo'] == true, size: 36),
        const SizedBox(width: 10),
        Expanded(child: Text(r['name'].toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: me ? FontWeight.w700 : FontWeight.w400))),
        const SizedBox(width: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(hm(r['minutes'] as num), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          Text('${r['days']} ${t('days')}', style: TextStyle(color: muted, fontSize: 12)),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(20, 16, 20, 20), children: [
        TabHeader(t('Leaderboard')),
        const SizedBox(height: 10),
        if (list.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (var i = 0; i < list.length; i++)
                Pill(list[i]['name'].toString(), sel == i, () {
                  sel = i;
                  refresh();
                }),
            ]),
          ),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final p in const [['week', 'This week'], ['month', 'This month'], ['all', 'All time']])
            Pill(t(p[1]), period == p[0], () {
              period = p[0];
              refresh();
            }),
        ]),
        const SizedBox(height: 12),
        if (list.isEmpty)
          card(child: Text(t('Join a program to see its leaderboard.'), style: TextStyle(color: muted)))
        else
          FutureBuilder<Map<String, dynamic>>(
            future: data,
            builder: (c, s) {
              if (s.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
              if (s.hasError) return card(child: Text('${s.error}', style: TextStyle(color: muted)));
              final rows = (s.data!['list'] as List).cast<Map<String, dynamic>>();
              final me = s.data!['me'] as Map<String, dynamic>?;
              final meShown = rows.any((r) => r['me'] == true);
              if (rows.isEmpty) return card(child: Text(t('No attendance yet for this period.'), style: TextStyle(color: muted)));
              return card(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                child: Column(children: [
                  for (final r in rows) row(r),
                  if (me != null && !meShown) ...[
                    Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Text('· · ·', style: TextStyle(color: muted))),
                    row(me),
                  ],
                ]),
              );
            },
          ),
      ]),
    );
  }
}
