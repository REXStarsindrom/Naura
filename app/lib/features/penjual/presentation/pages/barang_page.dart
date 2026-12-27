import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../core/format/rupiah.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../domain/product.dart';
import '../seller_controller.dart';
import '../widgets/product_photo.dart';

/// Katalog barang milik penjual: daftar, tambah, ubah (ketuk barangnya), aktif atau nonaktif.
class BarangPage extends ConsumerWidget {
  const BarangPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(sellerProductsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Barang saya')),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () async {
          ref.invalidate(sellerProductsProvider);
          await ref.read(sellerProductsProvider.future);
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            ...products.when(
              loading: () => const [
                SliverPadding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  sliver: SliverToBoxAdapter(
                    child: Shimmer(
                      child: Column(
                        children: [
                          _CardSkeleton(),
                          SizedBox(height: AppSpacing.md),
                          _CardSkeleton(),
                          SizedBox(height: AppSpacing.md),
                          _CardSkeleton(),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              error: (_, _) => [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: ErrorView(
                    onRetry: () => ref.invalidate(sellerProductsProvider),
                  ),
                ),
              ],
              data: (items) => items.isEmpty
                  ? [
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: EmptyView(
                          title: 'Belum ada barang',
                          body: 'Barang yang Ibu tambahkan di sini bisa dipilih warga saat membuka patungan.',
                          action: OutlinedButton(
                            onPressed: () =>
                                context.push('/penjual/barang/baru'),
                            child: const Text('Tambah barang'),
                          ),
                        ),
                      ),
                    ]
                  : [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.lg,
                          AppSpacing.lg,
                          0,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: PrimaryButton(
                            title: 'Tambah barang',
                            onPressed: () =>
                                context.push('/penjual/barang/baru'),
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        sliver: SliverList.separated(
                          itemCount: items.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.md),
                          itemBuilder: (_, i) => FadeSlideIn(
                            index: i,
                            child: _ProductCard(
                              key: ValueKey(items[i].id),
                              product: items[i],
                            ),
                          ),
                        ),
                      ),
                    ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductCard extends ConsumerStatefulWidget {
  const _ProductCard({super.key, required this.product});

  final Product product;

  @override
  ConsumerState<_ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends ConsumerState<_ProductCard> {
  bool _toggling = false;

  Future<void> _toggle(bool active) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _toggling = true);
    try {
      await ref
          .read(sellerProductsProvider.notifier)
          .setActive(widget.product, active);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Status barang belum berubah. Coba lagi.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _toggling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    return Semantics(
      container: true,
      label: p.name,
      // Material, bukan Container berwarna: InkWell dan SwitchListTile menggambar efek sentuh di Material
      // terdekat, dan Container berwarna menutupinya (Flutter melempar assertion di mode debug).
      child: Material(
        color: p.active ? AppColors.surface : AppColors.surfaceMuted,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: const BorderSide(color: AppColors.border),
        ),
        child: Column(
          children: [
            InkWell(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadius.lg),
              ),
              onTap: () => context.push('/penjual/barang/${p.id}'),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ProductPhoto(name: p.name, imageUrl: p.imageUrl),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Normal ${formatRupiah(p.normalPrice)} per ${p.unit}',
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(
                            'Patungan ${formatRupiah(p.groupPrice)} per ${p.unit}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.textMuted,
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1, color: AppColors.border),
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
              ),
              title: Text(
                p.active
                    ? 'Aktif, bisa dipilih warga'
                    : 'Nonaktif, disembunyikan dari warga',
                style: TextStyle(
                  fontSize: 14,
                  color: p.active
                      ? AppColors.textPrimary
                      : AppColors.textSecondary,
                ),
              ),
              value: p.active,
              onChanged: _toggling ? null : _toggle,
            ),
          ],
        ),
      ),
    );
  }
}

class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: const Row(
        children: [
          SkeletonBox(width: 56, height: 56, radius: AppRadius.md),
          SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 140, height: 16),
                SizedBox(height: 8),
                SkeletonBox(width: 100, height: 12),
                SizedBox(height: 6),
                SkeletonBox(width: 120, height: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
