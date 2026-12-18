import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

import 'main.dart';

// Our own PDF reader: pinch to zoom, scroll through pages, and jump to a page.
class PdfPane extends StatefulWidget {
  final Uint8List bytes;
  const PdfPane({super.key, required this.bytes});
  @override
  State<PdfPane> createState() => _PdfPaneState();
}

class _PdfPaneState extends State<PdfPane> {
  late final PdfController controller = PdfController(document: PdfDocument.openData(widget.bytes));

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> jump() async {
    final box = TextEditingController();
    final total = controller.pagesCount ?? 1;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Go to page'),
        content: TextField(controller: box, autofocus: true, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Page (1 to $total)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Go')),
        ],
      ),
    );
    final n = int.tryParse(box.text.trim());
    box.dispose();
    if (ok == true && n != null && n >= 1 && n <= total) controller.jumpToPage(n);
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Expanded(
        child: PdfView(
          controller: controller,
          scrollDirection: Axis.vertical,
          pageSnapping: false,
        ),
      ),
      Container(
        color: surface,
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(
            tooltip: 'Previous page',
            icon: const Icon(Icons.chevron_left),
            onPressed: () => controller.previousPage(duration: const Duration(milliseconds: 200), curve: Curves.easeOut),
          ),
          PdfPageNumber(
            controller: controller,
            builder: (context, loadingState, page, pagesCount) => GestureDetector(
              onTap: jump,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(18)),
                child: Text('$page / ${pagesCount ?? '-'}', style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Next page',
            icon: const Icon(Icons.chevron_right),
            onPressed: () => controller.nextPage(duration: const Duration(milliseconds: 200), curve: Curves.easeOut),
          ),
        ]),
      ),
    ]);
  }
}
