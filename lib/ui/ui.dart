import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:dmp/core/api.dart';
import 'package:dmp/core/i18n.dart';
import 'package:dmp/main.dart';
import 'package:dmp/screens/notifications.dart';
import 'package:dmp/admin/manage_hub.dart';
import 'package:dmp/screens/settings_screen.dart';

TextStyle heading(double size) => GoogleFonts.marcellus(fontSize: size, color: titleInk, fontWeight: FontWeight.w400);

void toast(BuildContext context, String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

Widget card({required Widget child, Color? color, EdgeInsets padding = const EdgeInsets.all(16), double radius = 16}) {
  return Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(color: color ?? surface, borderRadius: BorderRadius.circular(radius)),
    child: child,
  );
}

// Rounded tab button, as in the prototype.
class Pill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const Pill(this.label, this.selected, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 44,
        padding: EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? navy : surface,
          border: Border.all(color: border),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: selected ? Colors.white : ink)),
      ),
    );
  }
}

class RoundBtn extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;
  const RoundBtn({super.key, required this.child, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: surface, border: Border.all(color: border), borderRadius: BorderRadius.circular(22)),
        child: child,
      ),
    );
  }
}

class LangButton extends StatelessWidget {
  const LangButton({super.key});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        lang.value = lang.value == 'en' ? 'hi' : 'en';
        Api.saveProfile({'language': lang.value}).catchError((_) => <String, dynamic>{});
      },
      child: Container(
        height: 44,
        padding: EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: surface, border: Border.all(color: border), borderRadius: BorderRadius.circular(22)),
        child: Text('EN | हिं', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
      ),
    );
  }
}

class BellButton extends StatefulWidget {
  const BellButton({super.key});
  @override
  State<BellButton> createState() => _BellButtonState();
}

class _BellButtonState extends State<BellButton> {
  int unread = 0;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    try {
      final r = await Api.notifications();
      if (mounted) setState(() => unread = (r['unread'] ?? 0) as int);
    } catch (e) {
      // the dot just stays hidden
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(clipBehavior: Clip.none, children: [
      RoundBtn(
        onTap: () async {
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => NotificationsScreen()));
          refresh();
        },
        child: Icon(Icons.notifications_none, size: 22, color: ink),
      ),
      if (unread > 0)
        Positioned(
          top: 8,
          right: 9,
          child: Container(width: 9, height: 9, decoration: BoxDecoration(color: Color(0xFFC0392B), borderRadius: BorderRadius.circular(5))),
        ),
    ]);
  }
}

// App settings, shown next to the language switch and the bell.
class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key});
  @override
  Widget build(BuildContext context) {
    return RoundBtn(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
      child: Icon(Icons.settings_outlined, size: 22, color: ink),
    );
  }
}

// Title row with the language switch and the bell, shown at the top of the main tabs.
class TabHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final double size;
  const TabHeader(this.title, {super.key, this.subtitle, this.size = 21});
  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(title, maxLines: 1, style: heading(size))),
          if (subtitle != null) Text(subtitle!, style: TextStyle(fontSize: 14, color: muted)),
        ]),
      ),
      LangButton(),
      SizedBox(width: 8),
      BellButton(),
      SizedBox(width: 8),
      ManageButton(),
      SettingsButton(),
    ]);
  }
}

class BackRow extends StatelessWidget {
  final String label;
  const BackRow(this.label, {super.key});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).pop(),
      child: Container(
        height: 40,
        alignment: Alignment.centerLeft,
        child: Text('‹ $label', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: titleInk)),
      ),
    );
  }
}

// A page with the prototype's look: soft ground, back link, serif title.
class DmpPage extends StatelessWidget {
  final String back;
  final String title;
  final List<Widget> children;
  final Widget? bottom;
  const DmpPage({super.key, required this.back, required this.title, required this.children, this.bottom});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(padding: EdgeInsets.fromLTRB(20, 6, 20, 20), children: [
              BackRow(back),
              Text(title, style: heading(24)),
              SizedBox(height: 10),
              ...children,
            ]),
          ),
          if (bottom != null) bottom!,
        ]),
      ),
    );
  }
}

// The meditating-figure icon for Sadhana (traced from the supplied free-to-use line drawing, arms on knees; stroke matches the Material tab icons).
class SadhanaIcon extends StatelessWidget {
  final double size;
  final Color? color;
  const SadhanaIcon({super.key, this.size = 24, this.color});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(size, size), painter: _SadhanaPainter(color ?? muted));
}

class _SadhanaPainter extends CustomPainter {
  final Color color;
  _SadhanaPainter(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawCircle(const Offset(12.09, 4.56), 2.83, p);
    canvas.drawPath(
        Path()
          ..moveTo(3.61, 15.90)
          ..cubicTo(3.77, 15.83, 4.23, 15.66, 4.54, 15.51)
          ..cubicTo(4.85, 15.36, 5.15, 15.20, 5.46, 15.00)
          ..cubicTo(5.77, 14.79, 6.09, 14.55, 6.39, 14.29)
          ..cubicTo(6.68, 14.02, 6.97, 13.69, 7.21, 13.39)
          ..cubicTo(7.46, 13.08, 7.65, 12.77, 7.84, 12.46)
          ..cubicTo(8.03, 12.15, 8.18, 11.85, 8.36, 11.54)
          ..cubicTo(8.53, 11.23, 8.69, 10.90, 8.90, 10.61)
          ..cubicTo(9.12, 10.33, 9.39, 9.90, 9.63, 9.82)
          ..cubicTo(9.87, 9.73, 10.18, 9.90, 10.33, 10.10)
          ..cubicTo(10.48, 10.30, 10.49, 10.70, 10.53, 11.01)
          ..cubicTo(10.58, 11.32, 10.58, 11.63, 10.61, 11.93)
          ..cubicTo(10.63, 12.24, 10.66, 12.55, 10.67, 12.86)
          ..cubicTo(10.68, 13.17, 10.68, 13.47, 10.68, 13.78)
          ..cubicTo(10.67, 14.09, 10.63, 14.40, 10.62, 14.71)
          ..cubicTo(10.61, 15.01, 10.60, 15.39, 10.60, 15.62)
          ..cubicTo(10.60, 15.85, 10.61, 16.02, 10.61, 16.09),
        p);
    canvas.drawPath(
        Path()
          ..moveTo(14.31, 9.62)
          ..cubicTo(14.46, 9.76, 14.94, 10.13, 15.21, 10.42)
          ..cubicTo(15.48, 10.70, 15.71, 11.03, 15.94, 11.34)
          ..cubicTo(16.17, 11.65, 16.38, 11.96, 16.60, 12.26)
          ..cubicTo(16.82, 12.57, 17.02, 12.88, 17.27, 13.19)
          ..cubicTo(17.52, 13.50, 17.79, 13.82, 18.08, 14.11)
          ..cubicTo(18.37, 14.40, 18.69, 14.70, 19.00, 14.93)
          ..cubicTo(19.31, 15.16, 19.67, 15.34, 19.92, 15.47)
          ..cubicTo(20.16, 15.60, 20.36, 15.66, 20.45, 15.70),
        p);
    canvas.drawPath(
        Path()
          ..moveTo(13.58, 18.67)
          ..cubicTo(13.74, 18.58, 14.20, 18.28, 14.51, 18.13)
          ..cubicTo(14.82, 17.97, 15.13, 17.84, 15.43, 17.73)
          ..cubicTo(15.74, 17.62, 16.05, 17.53, 16.36, 17.47)
          ..cubicTo(16.67, 17.41, 16.97, 17.37, 17.28, 17.37)
          ..cubicTo(17.59, 17.37, 17.91, 17.39, 18.21, 17.48)
          ..cubicTo(18.51, 17.57, 18.89, 17.70, 19.09, 17.92)
          ..cubicTo(19.29, 18.14, 19.43, 18.50, 19.42, 18.80)
          ..cubicTo(19.40, 19.10, 19.21, 19.43, 19.00, 19.73)
          ..cubicTo(18.79, 20.02, 18.44, 20.33, 18.14, 20.56)
          ..cubicTo(17.84, 20.79, 17.53, 20.96, 17.22, 21.12)
          ..cubicTo(16.91, 21.28, 16.60, 21.40, 16.29, 21.52)
          ..cubicTo(15.98, 21.63, 15.68, 21.72, 15.37, 21.80)
          ..cubicTo(15.06, 21.88, 14.75, 21.94, 14.44, 21.99)
          ..cubicTo(14.14, 22.05, 13.83, 22.09, 13.52, 22.12)
          ..cubicTo(13.21, 22.15, 12.90, 22.17, 12.59, 22.18)
          ..cubicTo(12.29, 22.19, 11.98, 22.19, 11.67, 22.18)
          ..cubicTo(11.36, 22.17, 11.05, 22.15, 10.75, 22.12)
          ..cubicTo(10.44, 22.09, 10.13, 22.05, 9.82, 22.00)
          ..cubicTo(9.51, 21.95, 9.20, 21.90, 8.90, 21.84)
          ..cubicTo(8.59, 21.77, 8.28, 21.69, 7.97, 21.59)
          ..cubicTo(7.66, 21.50, 7.36, 21.39, 7.05, 21.25)
          ..cubicTo(6.74, 21.11, 6.42, 20.97, 6.12, 20.77)
          ..cubicTo(5.82, 20.56, 5.47, 20.32, 5.25, 20.05)
          ..cubicTo(5.03, 19.77, 4.85, 19.44, 4.80, 19.13)
          ..cubicTo(4.75, 18.83, 4.80, 18.47, 4.97, 18.22)
          ..cubicTo(5.13, 17.96, 5.50, 17.73, 5.79, 17.59)
          ..cubicTo(6.08, 17.45, 6.41, 17.41, 6.72, 17.38)
          ..cubicTo(7.03, 17.36, 7.33, 17.38, 7.64, 17.43)
          ..cubicTo(7.95, 17.48, 8.26, 17.56, 8.57, 17.66)
          ..cubicTo(8.87, 17.76, 9.18, 17.88, 9.49, 18.04)
          ..cubicTo(9.80, 18.19, 10.11, 18.38, 10.42, 18.59)
          ..cubicTo(10.72, 18.81, 11.06, 19.10, 11.34, 19.34)
          ..cubicTo(11.61, 19.59, 11.94, 19.94, 12.07, 20.06),
        p);
  }

  @override
  bool shouldRepaint(covariant _SadhanaPainter old) => old.color != color;
}

class NavItem {
  final String label;
  final Widget Function(Color) icon;
  const NavItem(this.label, this.icon);
}

// Bottom menu: the selected item is a plain marigold square, as in the prototype.
class DmpNavBar extends StatelessWidget {
  final List<NavItem> items;
  final int index;
  final ValueChanged<int> onTap;
  const DmpNavBar({super.key, required this.items, required this.index, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: surface, border: Border(top: BorderSide(color: hairline))),
      padding: EdgeInsets.symmetric(vertical: 5),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 56,
          child: Row(children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(i),
                child: Center(
                  child: Container(
                    width: 70,
                    height: 56,
                    color: i == index ? marigold : Colors.transparent,
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      items[i].icon(i == index ? const Color(0xFF1B1D29) : muted),
                      SizedBox(height: 2),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 2),
                        child: FittedBox(fit: BoxFit.scaleDown, child: Text(items[i].label, maxLines: 1, style: TextStyle(fontSize: 12, color: i == index ? const Color(0xFF1B1D29) : muted))),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
        ]),
        ),
      ),
    );
  }
}

// A round profile picture (or the first letter of the name when there is no photo).
class Avatar extends StatelessWidget {
  final int userId;
  final String name;
  final bool hasPhoto;
  final double size;
  const Avatar({super.key, required this.userId, required this.name, required this.hasPhoto, this.size = 36});
  @override
  Widget build(BuildContext context) {
    final letter = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    return FutureBuilder<Uint8List?>(
      future: hasPhoto ? Api.photoBytes(userId) : null,
      builder: (c, s) {
        final b = s.data;
        return CircleAvatar(
          radius: size / 2,
          backgroundColor: navy,
          backgroundImage: b == null ? null : MemoryImage(b),
          child: b == null ? Text(letter, style: TextStyle(color: marigold, fontWeight: FontWeight.w700, fontSize: size * 0.42)) : null,
        );
      },
    );
  }
}

// Text in which any email address can be tapped to open the mail app.
class LinkText extends StatefulWidget {
  final String text;
  final TextStyle? style;
  const LinkText(this.text, {super.key, this.style});
  @override
  State<LinkText> createState() => _LinkTextState();
}

class _LinkTextState extends State<LinkText> {
  final List<TapGestureRecognizer> _taps = [];

  void _clear() {
    for (final r in _taps) {
      r.dispose();
    }
    _taps.clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _clear();
    final re = RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}');
    final spans = <InlineSpan>[];
    var last = 0;
    for (final m in re.allMatches(widget.text)) {
      if (m.start > last) spans.add(TextSpan(text: widget.text.substring(last, m.start)));
      final email = m[0]!;
      final tap = TapGestureRecognizer()..onTap = () => launchUrl(Uri(scheme: 'mailto', path: email));
      _taps.add(tap);
      spans.add(TextSpan(text: email, recognizer: tap, style: TextStyle(color: titleInk, decoration: TextDecoration.underline, fontWeight: FontWeight.w700)));
      last = m.end;
    }
    if (last < widget.text.length) spans.add(TextSpan(text: widget.text.substring(last)));
    final base = widget.style ?? DefaultTextStyle.of(context).style;
    return Text.rich(TextSpan(style: base, children: spans));
  }
}

// A friendly message when something could not be loaded, with a button to try again.
class ErrorCard extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  const ErrorCard(this.message, {super.key, this.onRetry});
  @override
  Widget build(BuildContext context) {
    return card(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.error_outline, color: Color(0xFFC0392B), size: 22),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: const TextStyle(fontSize: 14, height: 1.4))),
        ]),
        if (onRetry != null)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh, size: 18), label: const Text('Try again')),
          ),
      ]),
    );
  }
}
