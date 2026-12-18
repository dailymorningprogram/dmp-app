import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'api.dart';
import 'i18n.dart';
import 'main.dart';
import 'programs.dart';
import 'ui.dart';
import 'yt_player.dart';

// One course: Recordings (YouTube) and Materials (documents).
class CoursePage extends StatefulWidget {
  final Map<String, dynamic> course;
  final String programName;
  final bool canManage;
  const CoursePage({super.key, required this.course, required this.programName, required this.canManage});
  @override
  State<CoursePage> createState() => _CoursePageState();
}

class _CoursePageState extends State<CoursePage> {
  String tab = 'Recordings';
  late final int cid = widget.course['id'] as int;
  late Future<Map<String, dynamic>> _recs = Api.recordings(cid);
  late Future<Map<String, dynamic>> _mats = Api.materials(cid);
  YtController? _yt;
  final GlobalKey _playerKey = GlobalKey();
  int? _playingId;
  String _nowTitle = '';
  String _nowUrl = '';
  bool fullscreen = false;

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void play(Map<String, dynamic> r) {
    final id = YtController.idFrom(r['youtube_url'].toString());
    if (id == null) return toast(context, 'This YouTube link looks wrong.');
    setState(() {
      _nowTitle = r['title'].toString();
      _nowUrl = r['youtube_url'].toString();
      _playingId = r['id'] as int;
      _yt ??= YtController();
      _yt!.load(id);
    });
  }

  // Stops and removes the player (used when the playing recording is deleted).
  void stopPlayer() {
    if (fullscreen) setFullscreen(false);
    setState(() {
      _yt = null;
      _playingId = null;
    });
  }

  void setFullscreen(bool on) {
    if (on) {
      SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setPreferredOrientations(DeviceOrientation.values);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    setState(() => fullscreen = on);
  }

  Future<void> addRecording() async {
    final title = TextEditingController();
    final speaker = TextEditingController();
    final link = TextEditingController();
    String? date = ymd(DateTime.now());
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Add a recording'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: title, decoration: const InputDecoration(labelText: 'Title')),
              const SizedBox(height: 8),
              TextField(controller: speaker, decoration: const InputDecoration(labelText: 'Speaker')),
              const SizedBox(height: 8),
              TextField(controller: link, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'YouTube link')),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () async {
                  final d = await showDatePicker(context: ctx, initialDate: DateTime.now(), firstDate: DateTime(2015), lastDate: DateTime.now());
                  if (d != null) setD(() => date = ymd(d));
                },
                child: Text('Date: $date'),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Cancel'))),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('Save'))),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await Api.addRecording(cid, {'title': title.text, 'speaker': speaker.text, 'youtube_url': link.text.trim(), 'rec_date': date});
      setState(() => _recs = Api.recordings(cid));
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  Future<void> addMaterial() async {
    final title = TextEditingController();
    final link = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add a document'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: title, decoration: const InputDecoration(labelText: 'Title')),
            const SizedBox(height: 8),
            TextField(controller: link, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Link of the file (Google Drive, PDF, slides)')),
            const SizedBox(height: 8),
            const Text('Upload the file to Google Drive, set sharing to "Anyone with the link", and paste that link here.', style: TextStyle(fontSize: 12, color: muted)),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('Save'))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Api.addMaterial(cid, {'title': title.text, 'url': link.text.trim()});
      setState(() => _mats = Api.materials(cid));
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  Widget _body() {
    return DmpPage(
      back: widget.programName,
      title: widget.course['title'].toString(),
      children: [
        Row(children: [
          Expanded(child: _tabBtn('Recordings')),
          const SizedBox(width: 8),
          Expanded(child: _tabBtn('Materials')),
        ]),
        const SizedBox(height: 12),
        if (tab == 'Recordings') ..._recordings(),
        if (tab == 'Materials') ..._materials(),
      ],
    );
  }

  Widget _tabBtn(String x) {
    final sel = tab == x;
    return GestureDetector(
      onTap: () => setState(() => tab = x),
      child: Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: sel ? navy : Colors.white, border: Border.all(color: border), borderRadius: BorderRadius.circular(22)),
        child: Text(t(x), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: sel ? Colors.white : ink)),
      ),
    );
  }

  List<Widget> _recordings() {
    final yt = _yt;
    return [
      if (yt != null)
        Container(
          decoration: BoxDecoration(color: const Color(0xFF14172A), borderRadius: BorderRadius.circular(12)),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(children: [
                Expanded(child: Text(_nowTitle, style: const TextStyle(color: Colors.white, fontSize: 13), maxLines: 1, overflow: TextOverflow.ellipsis)),
                GestureDetector(
                  onTap: () => launchUrl(Uri.parse(_nowUrl), mode: LaunchMode.externalApplication),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(border: Border.all(color: Colors.white), borderRadius: BorderRadius.circular(14)),
                    child: Text(t('Watch on YouTube'), style: const TextStyle(color: Colors.white, fontSize: 12)),
                  ),
                ),
              ]),
            ),
            AspectRatio(aspectRatio: 16 / 9, child: WebViewWidget(key: _playerKey, controller: yt.web)),
            ValueListenableBuilder<String?>(
              valueListenable: yt.error,
              builder: (c, e, _) => e == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(
                        'YouTube could not play this video here (code $e). The owner may have turned off playing it outside YouTube. Tap "Watch on YouTube".',
                        style: const TextStyle(color: Color(0xFFFFC9C0), fontSize: 13),
                      ),
                    ),
            ),
            _controls(yt),
          ]),
        ),
      if (yt != null) const SizedBox(height: 10),
      FutureBuilder<Map<String, dynamic>>(
        future: _recs,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) return const LinearProgressIndicator();
          if (s.hasError) return Text('${s.error}');
          final list = (s.data!['recordings'] as List).cast<Map<String, dynamic>>();
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (widget.canManage)
              Align(alignment: Alignment.centerRight, child: OutlinedButton(onPressed: addRecording, child: Text('+ ${t('Add')}'))),
            if (list.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('No recordings yet.', style: TextStyle(color: muted))),
            for (final r in list)
              GestureDetector(
                onTap: () => play(r),
                child: Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  constraints: const BoxConstraints(minHeight: 56),
                  decoration: BoxDecoration(color: _playingId == r['id'] ? cream : Colors.white, borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(r['title'].toString(), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        Text('${r['rec_date'] ?? ''}${(r['speaker'] ?? '').toString().isEmpty ? '' : ' · ${r['speaker']}'}', style: const TextStyle(color: muted, fontSize: 13)),
                      ]),
                    ),
                    const Icon(Icons.play_circle_outline, color: navy),
                    if (widget.canManage)
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: muted, size: 20),
                        onPressed: () async {
                          if (!await confirm(context, 'Delete this recording?')) return;
                          try {
                            await Api.deleteRecording(r['id'] as int);
                            if (_playingId == r['id']) stopPlayer();
                            setState(() => _recs = Api.recordings(cid));
                          } catch (e) {
                            if (mounted) toast(context, '$e');
                          }
                        },
                      ),
                  ]),
                ),
              ),
          ]);
        },
      ),
    ];
  }

  // Our own buttons, placed below the video (YouTube does not allow anything on top of it).
  Widget _controls(YtController yt) {
    Widget b(String label, VoidCallback f) => TextButton(
          style: TextButton.styleFrom(foregroundColor: Colors.white, minimumSize: const Size(40, 40), padding: const EdgeInsets.symmetric(horizontal: 6)),
          onPressed: f,
          child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
        );
    return Wrap(alignment: WrapAlignment.center, children: [
      b('−10s', () => yt.seekBy(-10)),
      b('Play', yt.play),
      b('Pause', yt.pause),
      b('+10s', () => yt.seekBy(10)),
      b('0.75x', () => yt.rate(0.75)),
      b('1x', () => yt.rate(1.0)),
      b('1.5x', () => yt.rate(1.5)),
      b('2x', () => yt.rate(2.0)),
      b('Full screen', () => setFullscreen(true)),
    ]);
  }

  List<Widget> _materials() {
    return [
      FutureBuilder<Map<String, dynamic>>(
        future: _mats,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) return const LinearProgressIndicator();
          if (s.hasError) return Text('${s.error}');
          final list = (s.data!['materials'] as List).cast<Map<String, dynamic>>();
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (widget.canManage)
              Align(alignment: Alignment.centerRight, child: OutlinedButton(onPressed: addMaterial, child: Text('+ ${t('Add')}'))),
            if (list.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('No documents yet.', style: TextStyle(color: muted))),
            if (list.isNotEmpty)
              card(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(children: [
                  for (var i = 0; i < list.length; i++)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DocViewer(title: list[i]['title'].toString(), url: list[i]['url'].toString()))),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 54),
                        decoration: BoxDecoration(border: i == list.length - 1 ? null : const Border(bottom: BorderSide(color: Color(0xFFECE9E0)))),
                        child: Row(children: [
                          Expanded(child: Text(list[i]['title'].toString(), style: const TextStyle(fontSize: 15))),
                          const Text('›', style: TextStyle(color: muted, fontSize: 20)),
                          if (widget.canManage)
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: muted, size: 20),
                              onPressed: () async {
                                if (!await confirm(context, 'Delete this document?')) return;
                                try {
                                  await Api.deleteMaterial(list[i]['id'] as int);
                                  setState(() => _mats = Api.materials(cid));
                                } catch (e) {
                                  if (mounted) toast(context, '$e');
                                }
                              },
                            ),
                        ]),
                      ),
                    ),
                ]),
              ),
          ]);
        },
      ),
    ];
  }

  Widget _fullView() {
    final yt = _yt!;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        Positioned.fill(child: WebViewWidget(key: _playerKey, controller: yt.web)),
        Positioned(
          top: 8,
          right: 8,
          child: SafeArea(
            child: Row(children: [
              TextButton(style: TextButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white), onPressed: () => yt.seekBy(-10), child: const Text('−10s')),
              const SizedBox(width: 6),
              TextButton(style: TextButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white), onPressed: () => yt.seekBy(10), child: const Text('+10s')),
              const SizedBox(width: 6),
              TextButton(style: TextButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white), onPressed: () => setFullscreen(false), child: const Text('Exit full screen')),
            ]),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !fullscreen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && fullscreen) setFullscreen(false);
      },
      child: Tr(() => (fullscreen && _yt != null) ? _fullView() : _body()),
    );
  }
}

// Opens a document inside the app.
class DocViewer extends StatefulWidget {
  final String title;
  final String url;
  const DocViewer({super.key, required this.title, required this.url});
  @override
  State<DocViewer> createState() => _DocViewerState();
}

class _DocViewerState extends State<DocViewer> {
  late final WebViewController _c;
  bool landscape = false;

  static String viewerUrl(String u) {
    final f = RegExp(r'drive\.google\.com/file/d/([^/?]+)').firstMatch(u);
    if (f != null) return 'https://drive.google.com/file/d/${f[1]}/preview';
    final d = RegExp(r'docs\.google\.com/(document|presentation|spreadsheets)/d/([^/?]+)').firstMatch(u);
    if (d != null) return 'https://docs.google.com/${d[1]}/d/${d[2]}/preview';
    return 'https://docs.google.com/gview?embedded=1&url=${Uri.encodeComponent(u)}';
  }

  @override
  void initState() {
    super.initState();
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..enableZoom(true)
      ..loadRequest(Uri.parse(viewerUrl(widget.url)));
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    super.dispose();
  }

  void rotate() {
    landscape = !landscape;
    SystemChrome.setPreferredOrientations(
        landscape ? [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight] : [DeviceOrientation.portraitUp]);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, style: const TextStyle(fontSize: 16)),
        actions: [
          IconButton(tooltip: 'Rotate', icon: const Icon(Icons.screen_rotation), onPressed: rotate),
          IconButton(tooltip: 'Reload', icon: const Icon(Icons.refresh), onPressed: () => _c.reload()),
          IconButton(tooltip: 'Open outside the app', icon: const Icon(Icons.open_in_new), onPressed: () => launchUrl(Uri.parse(widget.url), mode: LaunchMode.externalApplication)),
        ],
      ),
      body: WebViewWidget(controller: _c),
    );
  }
}
