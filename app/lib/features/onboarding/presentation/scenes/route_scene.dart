import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import 'play_when_active.dart';

/// Adegan 3: rute dari penjual ke posko RT tergambar, titik oranye menempuhnya, pin posko jatuh di ujung.
class RouteScene extends StatelessWidget {
  const RouteScene({super.key, required this.t});

  final double t;

  @override
  Widget build(BuildContext context) {
    return PlayWhenActive(
      t: t,
      duration: const Duration(milliseconds: 3000),
      builder: (context, p) => LayoutBuilder(
        builder: (context, box) {
          final w = min(box.maxWidth * 0.9, 360.0);
          final h = min(box.maxHeight * 0.92, 300.0);
          final travel = seg(p, 0.12, 0.74, Curves.easeInOutCubic);
          final pin = seg(p, 0.72, 0.96, Curves.easeOutBack);
          final enter = seg(p, 0, 0.14);
          final geo = _RouteGeometry(Size(w, h));

          return Transform.translate(
            offset: Offset(t * box.maxWidth * 0.12, 0),
            child: Opacity(
              opacity: enter,
              child: Center(
                child: Container(
                  width: w,
                  height: h,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: AppColors.border),
                    boxShadow: AppShadows.card,
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _RoutePainter(
                            geo: geo,
                            travel: travel,
                            pin: pin,
                          ),
                        ),
                      ),
                      Positioned(
                        left: geo.start.dx - 36,
                        top: geo.start.dy + 14,
                        child: const _Label('Penjual'),
                      ),
                      Positioned(
                        left: geo.end.dx - 46,
                        top: geo.end.dy + 16,
                        child: Opacity(
                          opacity: pin.clamp(0.0, 1.0),
                          child: const _Label('Posko RT', strong: true),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text, {this.strong = false});

  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: strong ? 92 : 72,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        color: strong ? AppColors.primary : AppColors.primarySoft,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
          color: strong ? AppColors.textOnPrimary : AppColors.primaryDark,
        ),
      ),
    );
  }
}

class _RouteGeometry {
  _RouteGeometry(Size s)
    : start = Offset(s.width * 0.2, s.height * 0.72),
      end = Offset(s.width * 0.8, s.height * 0.3),
      path = Path() {
    path
      ..moveTo(start.dx, start.dy)
      ..cubicTo(
        s.width * 0.2,
        s.height * 0.28,
        s.width * 0.55,
        s.height * 0.98,
        end.dx,
        end.dy,
      );
  }

  final Offset start;
  final Offset end;
  final Path path;
}

class _RoutePainter extends CustomPainter {
  _RoutePainter({required this.geo, required this.travel, required this.pin});

  final _RouteGeometry geo;
  final double travel;
  final double pin;

  @override
  void paint(Canvas canvas, Size size) {
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 7
      ..color = AppColors.primaryBorder;
    final done = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 7
      ..color = AppColors.primary;

    canvas.drawPath(geo.path, base);

    final metric = geo.path.computeMetrics().first;
    canvas.drawPath(metric.extractPath(0, metric.length * travel), done);

    // Titik awal: lingkaran putih bertepi hijau.
    canvas.drawCircle(geo.start, 9, Paint()..color = AppColors.surface);
    canvas.drawCircle(
      geo.start,
      9,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = AppColors.primary,
    );

    // Titik yang bergerak.
    final pos = metric.getTangentForOffset(metric.length * travel)!.position;
    canvas.drawCircle(pos, 11, Paint()..color = AppColors.surface);
    canvas.drawCircle(pos, 7.5, Paint()..color = AppColors.accentOrange);

    // Pin posko jatuh dari atas ke ujung rute.
    if (pin > 0) {
      final lift = (1 - pin) * 34;
      final c = Offset(geo.end.dx, geo.end.dy - 22 - lift);
      final pinPath = Path()
        ..addOval(Rect.fromCircle(center: c, radius: 15))
        ..moveTo(c.dx - 11, c.dy + 10)
        ..lineTo(c.dx, c.dy + 25)
        ..lineTo(c.dx + 11, c.dy + 10)
        ..close();
      canvas.drawPath(pinPath, Paint()..color = AppColors.primary);
      canvas.drawCircle(c, 6, Paint()..color = AppColors.surface);
    }
  }

  @override
  bool shouldRepaint(_RoutePainter old) =>
      old.travel != travel || old.pin != pin;
}
