import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../core/format/rupiah.dart';
import 'play_when_active.dart';

/// Adegan 1: harga biasa dicoret, harga patungan berhitung turun, lalu selisihnya muncul.
/// Angka adalah contoh dari data awal aplikasi dan diberi label "contoh".
class PriceScene extends StatelessWidget {
  const PriceScene({super.key, required this.t});

  final double t;

  static const normal = 15500;
  static const group = 13000;

  @override
  Widget build(BuildContext context) {
    return PlayWhenActive(
      t: t,
      duration: const Duration(milliseconds: 2800),
      builder: (context, p) => LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          final cardW = min(w * 0.8, 330.0);
          final countT = seg(p, 0.22, 0.72, Curves.easeInOutCubic);
          final price = (normal + (group - normal) * countT).round();
          final strike = seg(p, 0.16, 0.34);
          final pill = seg(p, 0.74, 0.96, Curves.easeOutBack);

          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              // Dua lapis foto bergerak dengan kecepatan berbeda saat halaman digeser (kedalaman).
              _Tile(
                asset: 'beras',
                size: 92,
                align: const Alignment(-0.92, -0.92),
                tilt: -0.14,
                dx: t * w * 0.7,
                enter: seg(p, 0, 0.3),
              ),
              _Tile(
                asset: 'telur',
                size: 80,
                align: const Alignment(0.95, 0.9),
                tilt: 0.12,
                dx: t * w * 0.42,
                enter: seg(p, 0.08, 0.38),
              ),
              Transform.translate(
                offset: Offset(t * w * 0.12, 0),
                child: Container(
                  width: cardW,
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: AppColors.border),
                    boxShadow: AppShadows.card,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Contoh: beras per kg',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      // Coretan tergambar dari kiri ke kanan setelah harga normal muncul.
                      Stack(
                        children: [
                          Text(
                            formatRupiah(normal),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textMuted,
                            ),
                          ),
                          Positioned.fill(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: strike,
                                child: Container(
                                  height: 2.5,
                                  color: AppColors.danger,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                formatRupiah(price),
                                style: const TextStyle(
                                  fontSize: 46,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.primaryDark,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                          ),
                          const Text(
                            ' /kg',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Opacity(
                        opacity: pill.clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale: 0.7 + 0.3 * pill,
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.accentOrangeSoft,
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            child: Text(
                              'Hemat ${formatRupiah(normal - group)} per kg',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.accentOrange,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.asset,
    required this.size,
    required this.align,
    required this.tilt,
    required this.dx,
    required this.enter,
  });

  final String asset;
  final double size;
  final Alignment align;
  final double tilt;
  final double dx;
  final double enter;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: align,
      child: Opacity(
        opacity: enter.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(dx, (1 - enter) * 24),
          child: Transform.rotate(
            angle: tilt,
            child: Container(
              width: size,
              height: size,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.xl),
                border: Border.all(color: AppColors.border),
                boxShadow: AppShadows.card,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: Image.asset(
                  'assets/images/$asset.jpg',
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
