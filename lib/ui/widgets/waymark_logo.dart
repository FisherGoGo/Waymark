import 'package:material_ui/material_ui.dart';

import '../theme/waymark_theme.dart';

class WaymarkLogo extends StatelessWidget {
  const WaymarkLogo({super.key, this.size = 32});
  final double size;
  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _Marker(context.wm.textPrimary, context.wm.accent),
  );
}

class _Marker extends CustomPainter {
  const _Marker(this.ink, this.red);
  final Color ink, red;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 32);
    final stroke = Paint()
      ..color = ink
      ..strokeWidth = 4.4
      ..style = PaintingStyle.stroke;
    canvas.drawPath(
      Path()
        ..moveTo(2, 7)
        ..lineTo(9, 25)
        ..lineTo(16, 10)
        ..lineTo(23, 25)
        ..lineTo(27, 15),
      stroke,
    );
    canvas.drawCircle(const Offset(28, 6), 3.7, Paint()..color = red);
  }

  @override
  bool shouldRepaint(_Marker old) => old.ink != ink || old.red != red;
}
