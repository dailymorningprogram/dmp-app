import 'package:flutter/material.dart';

import 'package:dmp/core/api.dart';
import 'package:dmp/core/i18n.dart';
import 'package:dmp/main.dart';
import 'package:dmp/ui/ui.dart';

// "2h 05m" style text for a number of minutes.
String hm(num minutes) {
  final total = minutes.round();
  final h = total ~/ 60;
  final m = total % 60;
  return h > 0 ? '${h}h ${two(m)}m' : '${m}m';
}

const periods = <List<String>>[
  ['7', 'Last 7 days'],
  ['15', 'Last 15 days'],
  ['30', 'Last 30 days'],
  ['90', 'Last 90 days'],
  ['180', 'Last 180 days'],
  ['365', 'Last 1 year'],
  ['all', 'Lifetime'],
];

Future<List<Map<String, dynamic>>> usablePrograms() async {
  final r = await Api.programs();
  return (r['programs'] as List).cast<Map<String, dynamic>>().where((p) => p['status'] == 'approved' || isStaff).toList();
}

String _plain(Object e) => e.toString();

// Two drop-down boxes side by side: the program, and the time period.
Widget pickers({
  required List<Map<String, dynamic>> programs,
  required bool withAll,
  required int programId, // 0 means all programs
  required String period,
  required ValueChanged<int> onProgram,
  required ValueChanged<String> onPeriod,
}) {
  final progItems = <DropdownMenuItem<int>>[
    if (withAll) DropdownMenuItem<int>(value: 0, child: Text(t('All programs'), overflow: TextOverflow.ellipsis)),
    for (final p in programs) DropdownMenuItem<int>(value: p['id'] as int, child: Text(p['name'].toString(), overflow: TextOverflow.ellipsis)),
  ];
  final valid = progItems.any((i) => i.value == programId) ? programId : (progItems.isEmpty ? null : progItems.first.value);
  return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Expanded(
      flex: 11,
      child: DropdownButtonFormField<int>(
        isExpanded: true,
        value: valid,
        decoration: InputDecoration(labelText: t('Program')),
        items: progItems,
        onChanged: (v) {
          if (v != null) onProgram(v);
        },
      ),
    ),
    const SizedBox(width: 8),
    Expanded(
      flex: 9,
      child: DropdownButtonFormField<String>(
        isExpanded: true,
        value: period,
        decoration: InputDecoration(labelText: t('Period')),
        items: [for (final p in periods) DropdownMenuItem<String>(value: p[0], child: Text(t(p[1]), overflow: TextOverflow.ellipsis))],
        onChanged: (v) {
          if (v != null) onPeriod(v);
        },
      ),
    ),
  ]);
}

// ---------- Sadhana: my streak, minutes and chart ----------
class AttendanceView extends StatefulWidget {
  const AttendanceView({super.key});
  @override
  State<AttendanceView> createState() => _AttendanceViewState();
}

class _AttendanceViewState extends State<AttendanceView> {
  List<Map<String, dynamic>> list = [];
  String? listError;
  int progId = 0; // 0 = all programs together
  String period = '7';
  Future<Map<String, dynamic>>? data;

  @override
  void initState() {
    super.initState();
    _loadPrograms();
    data = Api.sadhana(null, period);
  }

  Future<void> _loadPrograms() async {
    try {
      final l = await usablePrograms();
      if (mounted) setState(() => list = l);
    } catch (e) {
      if (mounted) setState(() => listError = _plain(e));
    }
  }

  void _load() => data = Api.sadhana(progId == 0 ? null : progId, period);

  Future<void> refresh() async {
    setState(() {
      listError = null;
      _load();
    });
    if (list.isEmpty) _loadPrograms();
    try {
      await data;
    } catch (e) {
      // the screen shows the error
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

  Widget chart(List<Map<String, dynamic>> series) {
    if (series.isEmpty) return Text(t('No attendance yet for this period.'), style: TextStyle(color: muted));
    final maxMin = series.fold<int>(60, (m, w) => (w['minutes'] as int) > m ? w['minutes'] as int : m);
    final n = series.length;
    final step = (n / 7).ceil();
    return SizedBox(
      height: 124,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < n; i++)
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              if (n <= 10 && (series[i]['minutes'] as int) > 0) Text('${series[i]['minutes']}', style: TextStyle(fontSize: 10, color: muted)),
              const SizedBox(height: 2),
              Container(
                width: n > 20 ? 6 : n > 10 ? 12 : 22,
                height: ((series[i]['minutes'] as int) / maxMin * 80).clamp(3.0, 80.0).toDouble(),
                decoration: BoxDecoration(color: (series[i]['minutes'] as int) > 0 ? navy : border, borderRadius: BorderRadius.circular(4)),
              ),
              const SizedBox(height: 4),
              SizedBox(
                height: 16,
                child: i % step == 0 ? OverflowBox(maxWidth: 60, child: Text(series[i]['label'].toString(), maxLines: 1, style: TextStyle(fontSize: 10.5, color: muted))) : null,
              ),
            ]),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(20, 16, 20, 20), children: [
        if (listError != null)
          Padding(padding: const EdgeInsets.only(bottom: 10), child: ErrorCard(listError!, onRetry: refresh))
        else
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: pickers(
              programs: list,
              withAll: true,
              programId: progId,
              period: period,
              onProgram: (v) => setState(() {
                progId = v;
                _load();
              }),
              onPeriod: (v) => setState(() {
                period = v;
                _load();
              }),
            ),
          ),
        FutureBuilder<Map<String, dynamic>>(
          future: data,
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
            if (s.hasError) return ErrorCard(_plain(s.error!), onRetry: refresh);
            final d = s.data!;
            final series = ((d['series'] as List?) ?? []).cast<Map<String, dynamic>>();
            final badges = ((d['badges'] as List?) ?? []).cast<Map<String, dynamic>>();
            final streak = (d['streak'] as num?)?.toInt() ?? 0;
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
                    Text('${d['points'] ?? 0}', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: marigold)),
                    Text(t('points'), style: const TextStyle(color: Color(0xFFE3E6F5), fontSize: 14)),
                  ]),
                ]),
              ),
              const SizedBox(height: 10),
              Row(children: [
                stat(hm((d['period_minutes'] as num?) ?? 0), t('Time attended')),
                const SizedBox(width: 8),
                stat('${d['period_days'] ?? 0}', t('Days attended')),
                const SizedBox(width: 8),
                stat('${d['period_rate'] ?? 0}%', t('Attendance')),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                stat((d['avg_join'] ?? '–').toString(), t('Average joining time')),
                const SizedBox(width: 10),
                stat((d['avg_leave'] ?? '–').toString(), t('Average leaving time')),
              ]),
              const SizedBox(height: 10),
              card(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${t('Minutes attended')} · $periodName', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 10),
                  chart(series),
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
  String? listError;
  bool loadingList = true;
  int progId = 0;
  String period = '7';
  bool bySadhana = false;
  Future<Map<String, dynamic>>? data;

  @override
  void initState() {
    super.initState();
    _loadPrograms();
  }

  void _retryPrograms() {
    setState(() {
      loadingList = true;
      listError = null;
    });
    _loadPrograms();
  }

  Future<void> _loadPrograms() async {
    try {
      final l = await usablePrograms();
      if (!mounted) return;
      setState(() {
        list = l;
        loadingList = false;
        if (l.isNotEmpty && !l.any((p) => p['id'] == progId)) progId = l.first['id'] as int;
        _load();
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          listError = _plain(e);
          loadingList = false;
        });
      }
    }
  }

  void _load() {
    if (list.isEmpty || progId == 0) return;
    data = bySadhana ? Api.sadhanaBoard(progId, period) : Api.leaderboard(progId, period);
  }

  Future<void> refresh() async {
    if (list.isEmpty) {
      _retryPrograms();
      return;
    }
    setState(_load);
    try {
      await data;
    } catch (e) {
      // the screen shows the error
    }
  }

  Widget row(Map<String, dynamic> r) {
    final me = r['me'] == true;
    final rank = (r['rank'] as num).toInt();
    final medal = rank == 1 ? '🥇' : rank == 2 ? '🥈' : rank == 3 ? '🥉' : '$rank';
    return Container(
      constraints: const BoxConstraints(minHeight: 54),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: me ? cream : Colors.transparent, border: Border(bottom: BorderSide(color: hairline))),
      child: Row(children: [
        SizedBox(width: 34, child: Text(medal, style: TextStyle(fontSize: rank <= 3 ? 20 : 15, fontWeight: FontWeight.w700, color: muted))),
        Avatar(userId: (r['id'] as num).toInt(), name: r['name'].toString(), hasPhoto: r['has_photo'] == 1 || r['has_photo'] == true, size: 36),
        const SizedBox(width: 10),
        Expanded(child: Text(r['name'].toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: me ? FontWeight.w700 : FontWeight.w400))),
        const SizedBox(width: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(r['points'] != null ? '${r['points']} ${t('pts')}' : hm(r['minutes'] as num), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          Text('${r['days']} ${t('days')}', style: TextStyle(color: muted, fontSize: 12)),
        ]),
      ]),
    );
  }

  Widget body() {
    if (loadingList) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
    if (listError != null) return ErrorCard(listError!, onRetry: _retryPrograms);
    if (list.isEmpty) return card(child: Text(t('Join a program to see its leaderboard.'), style: TextStyle(color: muted)));
    return FutureBuilder<Map<String, dynamic>>(
      future: data,
      builder: (c, s) {
        if (s.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
        if (s.hasError) return ErrorCard(_plain(s.error!), onRetry: refresh);
        final rows = ((s.data!['list'] as List?) ?? []).cast<Map<String, dynamic>>();
        final me = s.data!['me'] as Map<String, dynamic>?;
        final meShown = rows.any((r) => r['me'] == true);
        if (rows.isEmpty) return card(child: Text(t(bySadhana ? 'No sadhana cards filled yet for this period.' : 'No attendance yet for this period.'), style: TextStyle(color: muted)));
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(20, 16, 20, 20), children: [
        TabHeader(t('Leaderboard')),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<bool>(
            isExpanded: true,
            value: bySadhana,
            decoration: InputDecoration(labelText: t('Ranking by')),
            items: [
              DropdownMenuItem<bool>(value: false, child: Text(t('Attendance time'))),
              DropdownMenuItem<bool>(value: true, child: Text(t('Sadhana points'))),
            ],
            onChanged: (v) => setState(() {
              bySadhana = v ?? false;
              _load();
            }),
          ),
        ),
        if (list.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: pickers(
              programs: list,
              withAll: false,
              programId: progId,
              period: period,
              onProgram: (v) => setState(() {
                progId = v;
                _load();
              }),
              onPeriod: (v) => setState(() {
                period = v;
                _load();
              }),
            ),
          ),
        body(),
      ]),
    );
  }
}
