import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_dimens.dart';
import '../../../../core/widgets/product_thumb.dart';

/// Foto barang dari URL bertanda tangan; selama memuat, gagal, atau belum ada foto: huruf awal nama.
class ProductPhoto extends StatelessWidget {
  const ProductPhoto({
    super.key,
    required this.name,
    this.imageUrl,
    this.size = 56,
  });

  final String name;
  final String? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = ProductThumb(name: name, size: size);
    final url = imageUrl;
    if (url == null) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: SizedBox.square(
        dimension: size,
        child: Image.network(
          url,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
          loadingBuilder: (_, child, progress) =>
              progress == null ? child : fallback,
          errorBuilder: (_, _, _) => fallback,
        ),
      ),
    );
  }
}
