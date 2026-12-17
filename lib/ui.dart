import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'api.dart';
import 'i18n.dart';
import 'main.dart';
import 'notifications.dart';

TextStyle heading(double size) => GoogleFonts.marcellus(fontSize: size, color: navy, fontWeight: FontWeight.w400);

void toast(BuildContext context, String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

Widget card({required Widget child, Color color = Colors.white, EdgeInsets padding = const EdgeInsets.all(16), double radius = 16}) {
  return Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius)),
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
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? navy : Colors.white,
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
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: border), borderRadius: BorderRadius.circular(22)),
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
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: border), borderRadius: BorderRadius.circular(22)),
        child: const Text('EN | हिं', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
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
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
          refresh();
        },
        child: const Icon(Icons.notifications_none, size: 22, color: ink),
      ),
      if (unread > 0)
        Positioned(
          top: 8,
          right: 9,
          child: Container(width: 9, height: 9, decoration: BoxDecoration(color: const Color(0xFFC0392B), borderRadius: BorderRadius.circular(5))),
        ),
    ]);
  }
}

// Title row with the language switch and the bell, shown at the top of the main tabs.
class TabHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final double size;
  const TabHeader(this.title, {super.key, this.subtitle, this.size = 26});
  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: heading(size)),
          if (subtitle != null) Text(subtitle!, style: const TextStyle(fontSize: 14, color: muted)),
        ]),
      ),
      const LangButton(),
      const SizedBox(width: 8),
      const BellButton(),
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
        child: Text('‹ $label', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: navy)),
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
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 6, 20, 20), children: [
              BackRow(back),
              Text(title, style: heading(24)),
              const SizedBox(height: 10),
              ...children,
            ]),
          ),
          if (bottom != null) bottom!,
        ]),
      ),
    );
  }
}

// The meditating-figure icon for Sadhana.
class SadhanaIcon extends StatelessWidget {
  final double size;
  final Color color;
  const SadhanaIcon({super.key, this.size = 24, this.color = const Color(0xFF4A4E62)});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(size, size), painter: _SadhanaPainter(color));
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
    canvas.drawCircle(const Offset(12, 4.4), 2.6, p);
    final body = Path()
      ..moveTo(8.2, 9.4)
      ..quadraticBezierTo(12, 8.0, 15.8, 9.4)
      ..lineTo(14.6, 15.2)
      ..lineTo(9.4, 15.2)
      ..close();
    canvas.drawPath(body, p);
    canvas.drawPath(Path()..moveTo(8.2, 9.6)..quadraticBezierTo(5.2, 12.2, 5.8, 15.8), p);
    canvas.drawPath(Path()..moveTo(15.8, 9.6)..quadraticBezierTo(18.8, 12.2, 18.2, 15.8), p);
    final legs = Path()
      ..moveTo(3.2, 19.2)
      ..quadraticBezierTo(3.2, 16.4, 6.2, 16.2)
      ..lineTo(17.8, 16.2)
      ..quadraticBezierTo(20.8, 16.4, 20.8, 19.2)
      ..quadraticBezierTo(20.8, 20.8, 18.6, 20.8)
      ..lineTo(5.4, 20.8)
      ..quadraticBezierTo(3.2, 20.8, 3.2, 19.2);
    canvas.drawPath(legs, p);
    canvas.drawPath(Path()..moveTo(7.4, 20.6)..quadraticBezierTo(12, 16.6, 16.6, 20.6), p);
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
    const c = Color(0xFF4A4E62);
    return Container(
      decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFE4E0D5)))),
      padding: const EdgeInsets.symmetric(vertical: 5),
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
                      items[i].icon(c),
                      const SizedBox(height: 2),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: FittedBox(fit: BoxFit.scaleDown, child: Text(items[i].label, maxLines: 1, style: const TextStyle(fontSize: 12, color: c))),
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
