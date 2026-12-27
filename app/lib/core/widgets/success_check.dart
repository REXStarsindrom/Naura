import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../motion/motion.dart';

/// Lingkaran yang tergambar lalu centang yang tergambar. Dipakai sekali setelah aksi berhasil.
class SuccessCheck extends StatefulWidget {
  const SuccessCheck({super.key, this.size = 88});

  final double size;

  @override
  State<SuccessCheck> createState() => _SuccessCheckState();
}

class _SuccessCheckState extends State<SuccessCheck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (Motion.reduced(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Berhasil',
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          size: Size.square(widget.size),
          painter: _CheckPainter(_c.value),
        ),
      ),
    );
  }
}

class _CheckPainter extends CustomPainter {
  _CheckPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.07;
    final fill = Paint()..color = AppColors.successSoft;
    final ring = Paint()
      ..color = AppColors.success
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    final tick = Paint()
      ..color = AppColors.success
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke * 1.15
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final center = size.center(Offset.zero);
    final radius = size.width / 2 - stroke;
    final ringT = Curves.easeOutCubic.transform((t / 0.6).clamp(0.0, 1.0));
    final tickT = Curves.easeOutCubic.transform(
      ((t - 0.55) / 0.45).clamp(0.0, 1.0),
    );

    canvas.drawCircle(center, radius * ringT, fill);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -1.5708,
      6.2832 * ringT,
      false,
      ring,
    );

    final w = size.width;
    final path = Path()
      ..moveTo(w * 0.29, w * 0.52)
      ..lineTo(w * 0.44, w * 0.66)
      ..lineTo(w * 0.72, w * 0.36);
    final metric = path.computeMetrics().first;
    canvas.drawPath(metric.extractPath(0, metric.length * tickT), tick);
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.t != t;
}
