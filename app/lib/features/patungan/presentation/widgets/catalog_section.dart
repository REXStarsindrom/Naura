import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../domain/catalog.dart';
import '../../domain/patungan.dart';
import 'catalog_row.dart';

/// Isi tab Katalog: pencarian dan daftar barang dari patungan di RT. Pencarian memfilter sungguhan
/// (nama barang atau penjual). Keadaan memuat dan galat ditangani pemanggil bersama daftar Patungan.
class CatalogSection extends StatefulWidget {
  const CatalogSection({
    super.key,
    required this.items,
    required this.now,
    required this.onOpen,
  });

  final List<Patungan> items;
  final DateTime now;
  final void Function(String patunganId) onOpen;

  @override
  State<CatalogSection> createState() => _CatalogSectionState();
}

class _CatalogSectionState extends State<CatalogSection> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _clear() => setState(_query.clear);

  @override
  Widget build(BuildContext context) {
    final entries = buildCatalog(widget.items, widget.now, query: _query.text);
    final searching = _query.text.trim().isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _query,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              labelText: 'Cari barang atau toko',
              filled: true,
              fillColor: AppColors.surface,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: searching
                  ? IconButton(
                      tooltip: 'Hapus pencarian',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: _clear,
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
                borderSide: const BorderSide(
                  color: AppColors.border,
                  width: 1.5,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
                borderSide: const BorderSide(
                  color: AppColors.border,
                  width: 1.5,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
                borderSide: const BorderSide(
                  color: AppColors.primary,
                  width: 2,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          const Text(
            'Harga dari patungan di RT Ibu. Harga coret adalah harga normalnya.',
            style: TextStyle(
              fontSize: 13,
              height: 1.3,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (widget.items.isEmpty)
            const EmptyView(
              title: 'Belum ada barang di RT Ibu',
              body: 'Barang muncul di sini setelah patungan dibuka. Tarik ke bawah untuk memuat ulang.',
            )
          else if (entries.isEmpty)
            EmptyView(
              title: 'Barang tidak ditemukan',
              body:
                  'Tidak ada barang atau toko yang cocok dengan "${_query.text.trim()}".',
              action: OutlinedButton(
                onPressed: _clear,
                child: const Text('Hapus pencarian'),
              ),
            )
          else
            for (var i = 0; i < entries.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: FadeSlideIn(
                  key: ValueKey(entries[i].name.trim().toLowerCase()),
                  index: i,
                  child: CatalogRow(
                    entry: entries[i],
                    now: widget.now,
                    onTap: entries[i].joinable == null
                        ? null
                        : () => widget.onOpen(entries[i].joinable!.id),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
