import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../core/format/countdown.dart';
import '../../../../core/format/rupiah.dart';
import '../../../../core/widgets/press_scale.dart';
import '../../../../core/widgets/product_thumb.dart';
import '../../domain/catalog.dart';

/// Satu barang di Katalog. Bisa diketuk hanya kalau ada patungan yang bisa diikuti ([onTap] tidak null);
/// kalau tidak, barisnya hanya informasi harga terakhir dan tidak berpura-pura bisa dibuka.
class CatalogRow extends StatelessWidget {
  const CatalogRow({
    super.key,
    required this.entry,
    required this.now,
    this.onTap,
  });

  final CatalogEntry entry;
  final DateTime now;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = entry.shown;
    final open = entry.joinable;

    final content = Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProductThumb(
            name: p.name,
            size: 64,
            heroTag: open == null ? null : 'patungan-img-${open.id}',
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  p.seller,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${formatRupiah(p.groupPrice)}/${p.unit}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                      TextSpan(
                        text: '  ${formatRupiah(p.normalPrice)}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textMuted,
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                    ],
                  ),
                ),
                if (p.savingPerUnit > 0)
                  Text(
                    'Hemat ${formatRupiah(p.savingPerUnit)} per ${p.unit}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                const SizedBox(height: AppSpacing.sm),
                if (open != null)
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: AppSpacing.sm,
                      runSpacing: 2,
                      children: [
                        Text(
                          '${open.collectedQty} dari ${open.targetQty} ${open.unit}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          closesInLabel(open.closesAt, now),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  const Text(
                    'Belum ada patungan terbuka. Harga dari patungan terakhir.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.3,
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );

    final decoration = BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      border: Border.all(color: AppColors.border),
      // Bayangan hanya untuk baris yang bisa diketuk, sama seperti kartu patungan.
      boxShadow: onTap == null ? null : AppShadows.card,
    );

    if (onTap == null) {
      return Semantics(
        container: true,
        child: DecoratedBox(decoration: decoration, child: content),
      );
    }
    return PressScale(
      child: DecoratedBox(
        decoration: decoration,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            onTap: onTap,
            child: content,
          ),
        ),
      ),
    );
  }
}
