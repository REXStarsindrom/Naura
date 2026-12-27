import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_dimens.dart';
import '../format/product_image.dart';

/// Foto produk, atau huruf pertama nama kalau produknya belum punya foto.
/// [heroTag] membuat foto terbang mulus dari kartu ke halaman detail.
class ProductThumb extends StatelessWidget {
  const ProductThumb({
    super.key,
    required this.name,
    this.size = 76,
    this.heroTag,
  });

  final String name;
  final double size;
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final asset = productImageFor(name);
    Widget thumb = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: asset == null
          ? Center(
              child: Text(
                name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                style: TextStyle(
                  fontSize: size * 0.4,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            )
          : Transform.scale(
              scale: asset.zoom,
              alignment: Alignment.bottomCenter,
              child: Image.asset(
                asset.asset,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
                excludeFromSemantics: true,
              ),
            ),
    );
    if (heroTag != null) thumb = Hero(tag: heroTag!, child: thumb);
    return thumb;
  }
}
