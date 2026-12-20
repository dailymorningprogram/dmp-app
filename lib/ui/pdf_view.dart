import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

import 'package:dmp/main.dart';

// Our own PDF reader: pages stacked one after another with only a thin gap,
// pinch to zoom, a "page / total" counter, and tap the counter to jump to a page.
class PdfPane extends StatefulWidget {
  final Uint8List bytes;
  const PdfPane({super.key, required this.bytes});
  @override
  State<PdfPane> createState() => _PdfPaneState();
}

class _PdfPaneState extends State<PdfPane> {
  PdfDocument? doc;
  String? problem;
  int pages = 0;
  double aspect = 1.414; // height / width of the first page
  int current = 1;
  double _extent = 600;
  final ScrollController scroll = ScrollController();
  final Map<int, Future<Uint8List?>> _imgs = {};
  Future<void> _queue = Future<void>.value();

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      final d = await PdfDocument.openData(widget.bytes);
      final p = await d.getPage(1);
      final a = p.height / p.width;
      await p.close();
      if (!mounted) {
        await d.close();
        return;
      }
      setState(() {
        doc = d;
        pages = d.pagesCount;
        aspect = a;
      });
    } catch (e) {
      if (mounted) setState(() => problem = '$e');
    }
  }

  @override
  void dispose() {
    scroll.dispose();
    doc?.close();
    super.dispose();
  }

  // Pages are drawn one at a time (the phone's PDF engine can only open one page at once).
  Future<Uint8List?> _render(int n, double pxWidth) {
    return _imgs.putIfAbsent(n, () {
      final done = Completer<Uint8List?>();
      _queue = _queue.then((_) async {
        try {
          final d = doc;
          if (d == null) {
            done.complete(null);
            return;
          }
          final page = await d.getPage(n);
          try {
            final img = await page.render(
              width: pxWidth,
              height: pxWidth * page.height / page.width,
              format: PdfPageImageFormat.jpeg,
              backgroundColor: '#FFFFFF',
              quality: 85,
            );
            done.complete(img?.bytes);
          } finally {
            await page.close();
          }
        } catch (e) {
          if (!done.isCompleted) done.complete(null);
        }
      });
      return done.future;
    });
  }

  Future<void> jump() async {
    final box = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Go to page'),
        content: TextField(controller: box, autofocus: true, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Page (1 to $pages)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Go')),
        ],
      ),
    );
    final n = int.tryParse(box.text.trim());
    box.dispose();
    if (ok == true && n != null && n >= 1 && n <= pages && scroll.hasClients) {
      final target = (n - 1) * _extent;
      scroll.jumpTo(target.clamp(0.0, scroll.position.maxScrollExtent).toDouble());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (problem != null) return Center(child: Text('Could not open this PDF.', style: TextStyle(color: muted)));
    if (doc == null) return const Center(child: CircularProgressIndicator());
    final dpr = MediaQuery.of(context).devicePixelRatio;
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      _extent = w * aspect + 6;
      final px = (w * dpr).clamp(600.0, 1800.0).toDouble();
      return Stack(children: [
        InteractiveViewer(
          minScale: 1,
          maxScale: 5,
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              final p = ((n.metrics.pixels + n.metrics.viewportDimension / 2) / _extent).floor() + 1;
              final c = p.clamp(1, pages).toInt();
              if (c != current) setState(() => current = c);
              return false;
            },
            child: ListView.builder(
              controller: scroll,
              itemExtent: _extent,
              itemCount: pages,
              itemBuilder: (c, i) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: FutureBuilder<Uint8List?>(
                  future: _render(i + 1, px),
                  builder: (c2, s) {
                    final b = s.data;
                    if (b == null) {
                      return Container(
                        color: surface,
                        alignment: Alignment.center,
                        child: s.connectionState == ConnectionState.done
                            ? Icon(Icons.broken_image_outlined, color: muted)
                            : const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
                      );
                    }
                    return Image.memory(b, fit: BoxFit.contain, gaplessPlayback: true);
                  },
                ),
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 14,
          left: 0,
          right: 0,
          child: Center(
            child: GestureDetector(
              onTap: jump,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(color: Colors.black.withOpacity(0.72), borderRadius: BorderRadius.circular(20)),
                child: Text('$current / $pages', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
              ),
            ),
          ),
        ),
      ]);
    });
  }
}
