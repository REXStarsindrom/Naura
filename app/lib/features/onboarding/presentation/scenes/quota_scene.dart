import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import 'play_when_active.dart';

/// Adegan 2: satu segmen cincin = satu kilo. Terisi sampai 15, jeda, lalu penuh di 25.
/// Angka adalah contoh dari data awal aplikasi (beras 15 dari 25 kg).
class QuotaScene extends StatelessWidget {
  const QuotaScene({super.key, required this.t});

  final double t;

  static const target = 25;
  static const start = 15;

  static double fillAt(double p) {
    if (p < 0.4) return start * Curves.easeOutCubic.transform(p / 0.4);
    if (p < 0.55) return start.toDouble();
    if (p < 0.92) {
      return start +
          (target - start) * Curves.easeInOutCubic.transform((p - 0.55) / 0.37);
    }
    return target.toDouble();
  }

  @override
  Widget build(BuildContext context) {
    return PlayWhenActive(
      t: t,
      duration: const Duration(milliseconds: 4000),
      onComplete: () => HapticFeedback.mediumImpact(),
      builder: (context, p) => LayoutBuilder(
        builder: (context, box) {
          final size = min(
            min(box.maxWidth * 0.86, box.maxHeight * 0.92),
            330.0,
          );
          final value = fillAt(p);
          final lit = value.floor();
          final full = lit >= target;
          final enter = seg(p, 0, 0.12);
          final pill = seg(p, 0.92, 1, Curves.easeOutBack);

          return Transform.translate(
            offset: Offset(t * box.maxWidth * 0.14, 0),
            child: Opacity(
              opacity: enter,
              child: Transform.scale(
                scale: 0.92 + 0.08 * enter,
                child: Center(
                  child: SizedBox.square(
                    dimension: size,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CustomPaint(
                          size: Size.square(size),
                          painter: _RingPainter(
                            lit: lit,
                            total: target,
                            full: full,
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$lit',
                              style: TextStyle(
                                fontSize: size * 0.27,
                                fontWeight: FontWeight.w900,
                                height: 1,
                                color: full
                                    ? AppColors.success
                                    : AppColors.primaryDark,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'dari $target kg',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 32,
                              child: Opacity(
                                opacity: pill.clamp(0.0, 1.0),
                                child: Transform.scale(
                                  scale: 0.6 + 0.4 * pill,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.accentOrangeSoft,
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.pill,
                                      ),
                                    ),
                                    child: const Text(
                                      'Kuota penuh',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.accentOrange,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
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

class _RingPainter extends CustomPainter {
  _RingPainter({required this.lit, required this.total, required this.full});

  final int lit;
  final int total;
  final bool full;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.036;
    final radius = size.width / 2 - stroke;
    final step = 2 * pi / total;
    final gap = step * 0.58;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: radius,
    );

    for (var i = 0; i < total; i++) {
      final on = i < lit;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = on ? stroke * (i == lit - 1 ? 1.25 : 1) : stroke * 0.7
        ..color = on
            ? (full ? AppColors.success : AppColors.primary)
            : AppColors.primaryBorder;
      canvas.drawArc(
        rect,
        -pi / 2 + i * step + gap / 2,
        step - gap,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.lit != lit || old.full != full;
}
