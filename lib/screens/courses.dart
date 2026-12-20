import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'package:dmp/core/api.dart';
import 'package:dmp/core/i18n.dart';
import 'package:dmp/main.dart';
import 'package:dmp/ui/pdf_view.dart';
import 'package:dmp/screens/programs.dart';
import 'package:dmp/ui/ui.dart';
import 'package:dmp/ui/yt_player.dart';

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
          title: Text('Add a recording'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: title, decoration: InputDecoration(labelText: 'Title')),
              SizedBox(height: 8),
              TextField(controller: speaker, decoration: InputDecoration(labelText: 'Speaker')),
              SizedBox(height: 8),
              TextField(controller: link, keyboardType: TextInputType.url, decoration: InputDecoration(labelText: 'YouTube link')),
              SizedBox(height: 8),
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
        title: Text('Add a document'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: title, decoration: InputDecoration(labelText: 'Title')),
            SizedBox(height: 8),
            TextField(controller: link, keyboardType: TextInputType.url, decoration: InputDecoration(labelText: 'Link of the file (Google Drive, PDF, slides)')),
            SizedBox(height: 8),
            Text('Upload the file to Google Drive, set sharing to "Anyone with the link", and paste that link here.', style: TextStyle(fontSize: 12, color: muted)),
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
          SizedBox(width: 8),
          Expanded(child: _tabBtn('Materials')),
        ]),
        SizedBox(height: 12),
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
        decoration: BoxDecoration(color: sel ? navy : surface, border: Border.all(color: border), borderRadius: BorderRadius.circular(22)),
        child: Text(t(x), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: sel ? Colors.white : ink)),
      ),
    );
  }

  List<Widget> _recordings() {
    final yt = _yt;
    return [
      if (yt != null)
        Container(
          decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(14)),
          clipBehavior: Clip.antiAlias,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AspectRatio(aspectRatio: 16 / 9, child: WebViewWidget(key: _playerKey, controller: yt.web)),
            ValueListenableBuilder<String?>(
              valueListenable: yt.error,
              builder: (c, e, _) => e == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                      child: Text(
                        'YouTube could not play this video here (code $e). The owner may have turned off playing it outside YouTube. Tap the YouTube icon below to watch it there.',
                        style: const TextStyle(color: Color(0xFFC0392B), fontSize: 13),
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Text(_nowTitle, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
            _controls(yt),
          ]),
        ),
      if (yt != null) SizedBox(height: 10),
      FutureBuilder<Map<String, dynamic>>(
        future: _recs,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) return LinearProgressIndicator();
          if (s.hasError) return Text('${s.error}');
          final list = (s.data!['recordings'] as List).cast<Map<String, dynamic>>();
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (widget.canManage)
              Align(alignment: Alignment.centerRight, child: OutlinedButton(onPressed: addRecording, child: Text('+ ${t('Add')}'))),
            if (list.isEmpty) Padding(padding: EdgeInsets.all(8), child: Text('No recordings yet.', style: TextStyle(color: muted))),
            for (final r in list)
              GestureDetector(
                onTap: () => play(r),
                child: Container(
                  margin: EdgeInsets.only(top: 8),
                  padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  constraints: BoxConstraints(minHeight: 56),
                  decoration: BoxDecoration(color: _playingId == r['id'] ? cream : surface, borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(r['title'].toString(), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        Text('${r['rec_date'] ?? ''}${(r['speaker'] ?? '').toString().isEmpty ? '' : ' · ${r['speaker']}'}', style: TextStyle(color: muted, fontSize: 13)),
                      ]),
                    ),
                    Icon(Icons.play_circle_outline, color: titleInk),
                    if (widget.canManage)
                      IconButton(
                        icon: Icon(Icons.delete_outline, color: muted, size: 20),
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

  String _fmt(double sec) {
    final s = sec.isNaN || sec < 0 ? 0 : sec.floor();
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final r = s % 60;
    return h > 0 ? '$h:${two(m)}:${two(r)}' : '$m:${two(r)}';
  }

  double? _drag;

  // Standard player controls, placed below the video (YouTube does not allow anything on top of it).
  Widget _controls(YtController yt) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
      child: Column(children: [
        ValueListenableBuilder<double>(
          valueListenable: yt.dur,
          builder: (c, d, _) => ValueListenableBuilder<double>(
            valueListenable: yt.pos,
            builder: (c2, p, _) {
              final shown = (_drag ?? p).clamp(0.0, d > 0 ? d : 1.0).toDouble();
              return Row(children: [
                SizedBox(width: 44, child: Text(_fmt(shown), style: TextStyle(fontSize: 12, color: muted))),
                Expanded(
                  child: Slider(
                    value: d > 0 ? shown : 0.0,
                    max: d > 0 ? d : 1.0,
                    activeColor: titleInk,
                    onChanged: d > 0 ? (v) => setState(() => _drag = v) : null,
                    onChangeEnd: (v) {
                      yt.seekTo(v);
                      setState(() => _drag = null);
                    },
                  ),
                ),
                SizedBox(width: 44, child: Text(_fmt(d), textAlign: TextAlign.right, style: TextStyle(fontSize: 12, color: muted))),
              ]);
            },
          ),
        ),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          ValueListenableBuilder<double>(
            valueListenable: yt.speed,
            builder: (c, sp, _) => PopupMenuButton<double>(
              tooltip: 'Speed',
              onSelected: yt.rate,
              itemBuilder: (_) => [for (final r in [0.75, 1.0, 1.25, 1.5, 2.0]) PopupMenuItem<double>(value: r, child: Text('${r}x'))],
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(16)),
                child: Text('${sp}x', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              ),
            ),
          ),
          IconButton(tooltip: 'Back 10 seconds', iconSize: 30, onPressed: () => yt.seekBy(-10), icon: const Icon(Icons.replay_10)),
          ValueListenableBuilder<bool>(
            valueListenable: yt.playing,
            builder: (c, pl, _) => IconButton(
              tooltip: pl ? 'Pause' : 'Play',
              iconSize: 40,
              style: IconButton.styleFrom(backgroundColor: navy, foregroundColor: Colors.white),
              onPressed: yt.toggle,
              icon: Icon(pl ? Icons.pause : Icons.play_arrow),
            ),
          ),
          IconButton(tooltip: 'Forward 10 seconds', iconSize: 30, onPressed: () => yt.seekBy(10), icon: const Icon(Icons.forward_10)),
          IconButton(tooltip: 'Watch on YouTube', onPressed: () => launchUrl(Uri.parse(_nowUrl), mode: LaunchMode.externalApplication), icon: const Icon(Icons.open_in_new)),
          IconButton(tooltip: 'Full screen', onPressed: () => setFullscreen(true), icon: const Icon(Icons.fullscreen)),
        ]),
        ValueListenableBuilder<double>(
          valueListenable: yt.volume,
          builder: (c, v, _) => Row(children: [
            IconButton(
              tooltip: v == 0 ? 'Unmute' : 'Mute',
              onPressed: () => yt.setVolume(v == 0 ? 100 : 0),
              icon: Icon(v == 0 ? Icons.volume_off : v < 50 ? Icons.volume_down : Icons.volume_up),
            ),
            Expanded(
              child: Slider(
                value: v.clamp(0.0, 100.0).toDouble(),
                max: 100,
                activeColor: titleInk,
                onChanged: yt.setVolume,
              ),
            ),
          ]),
        ),
      ]),
    );
  }

  List<Widget> _materials() {
    return [
      FutureBuilder<Map<String, dynamic>>(
        future: _mats,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) return LinearProgressIndicator();
          if (s.hasError) return Text('${s.error}');
          final list = (s.data!['materials'] as List).cast<Map<String, dynamic>>();
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (widget.canManage)
              Align(alignment: Alignment.centerRight, child: OutlinedButton(onPressed: addMaterial, child: Text('+ ${t('Add')}'))),
            if (list.isEmpty) Padding(padding: EdgeInsets.all(8), child: Text('No documents yet.', style: TextStyle(color: muted))),
            if (list.isNotEmpty)
              card(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Column(children: [
                  for (var i = 0; i < list.length; i++)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DocViewer(title: list[i]['title'].toString(), url: list[i]['url'].toString()))),
                      child: Container(
                        constraints: BoxConstraints(minHeight: 54),
                        decoration: BoxDecoration(border: i == list.length - 1 ? null : Border(bottom: BorderSide(color: hairline))),
                        child: Row(children: [
                          Expanded(child: Text(list[i]['title'].toString(), style: TextStyle(fontSize: 15))),
                          Text('›', style: TextStyle(color: muted, fontSize: 20)),
                          if (widget.canManage)
                            IconButton(
                              icon: Icon(Icons.delete_outline, color: muted, size: 20),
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
              IconButton(style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white), onPressed: () => yt.seekBy(-10), icon: const Icon(Icons.replay_10)),
              const SizedBox(width: 6),
              ValueListenableBuilder<bool>(
                valueListenable: yt.playing,
                builder: (c, pl, _) => IconButton(style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white), onPressed: yt.toggle, icon: Icon(pl ? Icons.pause : Icons.play_arrow)),
              ),
              const SizedBox(width: 6),
              IconButton(style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white), onPressed: () => yt.seekBy(10), icon: const Icon(Icons.forward_10)),
              const SizedBox(width: 6),
              IconButton(style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white), onPressed: () => setFullscreen(false), icon: const Icon(Icons.fullscreen_exit)),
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

// Opens a document inside the app. PDFs (and Google Docs / Slides, which are turned into PDFs) open in our own
// viewer with pinch zoom and page jump; anything else opens in a web view.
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
  bool loading = true;
  Uint8List? pdf;

  static String viewerUrl(String u) {
    final f = RegExp(r'drive\.google\.com/file/d/([^/?]+)').firstMatch(u);
    if (f != null) return 'https://drive.google.com/file/d/${f[1]}/preview';
    final d = RegExp(r'docs\.google\.com/(document|presentation|spreadsheets)/d/([^/?]+)').firstMatch(u);
    if (d != null) return 'https://docs.google.com/${d[1]}/d/${d[2]}/preview';
    return 'https://docs.google.com/gview?embedded=1&url=${Uri.encodeComponent(u)}';
  }

  // Where the PDF bytes can be downloaded from, if this link is (or can become) a PDF.
  static String? pdfSource(String u) {
    final f = RegExp(r'drive\.google\.com/file/d/([^/?]+)').firstMatch(u);
    if (f != null) return 'https://drive.google.com/uc?export=download&id=${f[1]}';
    final id = RegExp(r'drive\.google\.com/(?:open|uc)\?(?:.*&)?id=([^&]+)').firstMatch(u);
    if (id != null) return 'https://drive.google.com/uc?export=download&id=${id[1]}';
    final doc = RegExp(r'docs\.google\.com/document/d/([^/?]+)').firstMatch(u);
    if (doc != null) return 'https://docs.google.com/document/d/${doc[1]}/export?format=pdf';
    final ppt = RegExp(r'docs\.google\.com/presentation/d/([^/?]+)').firstMatch(u);
    if (ppt != null) return 'https://docs.google.com/presentation/d/${ppt[1]}/export/pdf';
    if (Uri.tryParse(u)?.path.toLowerCase().endsWith('.pdf') ?? false) return u;
    return null;
  }

  static const _viewportJs =
      "(function(){var m=document.querySelector('meta[name=viewport]');if(!m){m=document.createElement('meta');m.name='viewport';document.head.appendChild(m);}m.content='width=device-width, initial-scale=1, minimum-scale=1, maximum-scale=6, user-scalable=yes';})();";

  @override
  void initState() {
    super.initState();
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..enableZoom(true)
      ..setNavigationDelegate(NavigationDelegate(onPageFinished: (_) => _c.runJavaScript(_viewportJs)))
      ..loadRequest(Uri.parse(viewerUrl(widget.url)));
    _tryPdf();
  }

  Future<void> _tryPdf() async {
    final src = pdfSource(widget.url);
    if (src == null) {
      if (mounted) setState(() => loading = false);
      return;
    }
    try {
      final r = await http.get(Uri.parse(src)).timeout(const Duration(seconds: 40));
      final b = r.bodyBytes;
      final isPdf = r.statusCode == 200 && b.length > 8 && b[0] == 0x25 && b[1] == 0x50 && b[2] == 0x44 && b[3] == 0x46;
      if (mounted) {
        setState(() {
          pdf = isPdf ? b : null;
          loading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => loading = false);
    }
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
          IconButton(tooltip: 'Rotate screen', icon: const Icon(Icons.screen_rotation), onPressed: rotate),
          if (pdf == null) IconButton(tooltip: 'Reload', icon: const Icon(Icons.refresh), onPressed: () => _c.reload()),
          IconButton(tooltip: 'Open in another app', icon: const Icon(Icons.open_in_new), onPressed: () => launchUrl(Uri.parse(widget.url), mode: LaunchMode.externalApplication)),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : pdf != null
              ? PdfPane(bytes: pdf!)
              : WebViewWidget(controller: _c),
    );
  }
}
