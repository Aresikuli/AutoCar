import 'dart:math';
import 'package:flutter/material.dart';

const mint = Color(0xff55f2bf),
    ice = Color(0xff81bfff),
    red = Color(0xffff5369),
    panel = Color(0xff151f2b);
Color tone(int d) =>
    d == 0
        ? Colors.blueGrey
        : d < 22
        ? red
        : d < 45
        ? Colors.amber
        : mint;

class Radar extends CustomPainter {
  Radar(this.data, this.phase);
  final List<int> data;
  final double phase;
  @override
  void paint(Canvas c, Size size) {
    final r = min(size.width / 2, size.height * .68) - 10;
    c.translate(size.width / 2, r + 6);
    final p =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1;
    for (int i = 1; i <= 4; i++) {
      p.color = const Color(0xff304353);
      c.drawCircle(Offset.zero, r * i / 4, p);
    }
    for (int i = 0; i < 72; i++) {
      c.rotate(pi / 36);
      c.drawLine(Offset(0, r - 2), Offset(0, r + (i % 6 == 0 ? 5 : 1)), p);
    }
    for (int i = 0; i < 3; i++) {
      c.save();
      c.rotate((i - 1) * pi / 2);
      final col = tone(data[i]);
      p
        ..style = PaintingStyle.fill
        ..color = col.withValues(alpha: .09);
      c.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: r),
        -pi / 2 - .31,
        .62,
        true,
        p,
      );
      if (data[i] > 0) {
        final dist = 24 + (r - 24) * min(1, data[i] / 150);
        p.color = col.withValues(alpha: .19);
        c.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: dist),
          -pi / 2 - .3,
          .6,
          true,
          p,
        );
        p
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = col;
        c.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: dist),
          -pi / 2 - .18,
          .36,
          false,
          p,
        );
        p
          ..style = PaintingStyle.fill
          ..strokeWidth = 1;
        c.drawCircle(Offset(0, -dist), 4, p);
      }
      c.restore();
    }
    p
      ..style = PaintingStyle.stroke
      ..color = mint.withValues(alpha: (1 - phase) * .55);
    c.drawCircle(Offset.zero, r * phase, p);
    p
      ..style = PaintingStyle.fill
      ..color = const Color(0xff233746);
    c.drawCircle(Offset.zero, 22, p);
    p.color = Colors.white;
    c.drawPath(
      Path()
        ..moveTo(0, -14)
        ..lineTo(11, 10)
        ..lineTo(0, 5)
        ..lineTo(-11, 10)
        ..close(),
      p,
    );
  }

  @override
  bool shouldRepaint(Radar old) => true;
}

class Scope extends StatelessWidget {
  const Scope(this.data, {super.key, this.phase = 0});
  final List<int> data;
  final double phase;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      ClipRect(
        child: CustomPaint(
          size: const Size(double.infinity, 184),
          painter: Radar(data, phase),
        ),
      ),
      Row(
        children: [
          for (int i = 0; i < 3; i++)
            Expanded(
              child: Column(
                children: [
                  Text(
                    ['SINISTRA', 'FRONTE', 'DESTRA'][i],
                    style: const TextStyle(
                      fontSize: 11,
                      letterSpacing: 1.6,
                      color: Colors.white60,
                    ),
                  ),
                  Text(
                    '${data[i] == 0 ? '—' : data[i]} cm',
                    style: TextStyle(
                      color: tone(data[i]),
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    ],
  );
}
