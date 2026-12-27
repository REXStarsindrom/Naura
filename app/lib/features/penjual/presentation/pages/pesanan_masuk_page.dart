import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../core/format/countdown.dart';
import '../../../../core/format/rupiah.dart';
import '../../../../core/format/tanggal.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../patungan/domain/patungan.dart';
import '../../../patungan/presentation/patungan_controller.dart';
import '../../domain/product.dart';
import '../seller_controller.dart';

/// Pesanan masuk: warga yang ikut patungan dari barang penjual ini.
class PesananMasukPage extends ConsumerWidget {
  const PesananMasukPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(sellerOrdersProvider);
    final now = ref.watch(clockProvider)();

    return Scaffold(
      appBar: AppBar(title: const Text('Pesanan masuk')),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () async {
          ref.invalidate(sellerOrdersProvider);
          await ref.read(sellerOrdersProvider.future);
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            ...orders.when(
              loading: () => const [
                SliverPadding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  sliver: SliverToBoxAdapter(
                    child: Shimmer(
                      child: Column(
                        children: [
                          _OrderSkeleton(),
                          SizedBox(height: AppSpacing.md),
                          _OrderSkeleton(),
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
                    onRetry: () => ref.invalidate(sellerOrdersProvider),
                  ),
                ),
              ],
              data: (list) => list.isEmpty
                  ? const [
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: EmptyView(
                          title: 'Belum ada pesanan masuk',
                          body: 'Pesanan muncul di sini setelah warga ikut patungan dari barang Ibu. Tarik ke bawah untuk memuat ulang.',
                        ),
                      ),
                    ]
                  : [
                      SliverPadding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        sliver: SliverList.separated(
                          itemCount: list.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.md),
                          itemBuilder: (_, i) => FadeSlideIn(
                            index: i,
                            child: _OrderCard(order: list[i], now: now),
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

({String label, Color fg, Color bg}) _statusOf(SellerOrder o) {
  if (o.status == 'refunded') {
    return (
      label: 'Dibatalkan, dana warga dikembalikan',
      fg: AppColors.textSecondary,
      bg: AppColors.surfaceMuted,
    );
  }
  return switch (o.patunganStatus) {
    PatunganStatus.fulfilled => (
      label: 'Kuota penuh, siapkan barangnya',
      fg: AppColors.success,
      bg: AppColors.successSoft,
    ),
    PatunganStatus.open => (
      label: 'Menunggu kuota penuh',
      fg: AppColors.accentOrange,
      bg: AppColors.accentOrangeSoft,
    ),
    _ => (
      label: 'Patungan sudah ditutup',
      fg: AppColors.textSecondary,
      bg: AppColors.surfaceMuted,
    ),
  };
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.now});

  final SellerOrder order;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final s = _statusOf(order);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${order.qty} ${order.unit} ${order.name}',
            style: const TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${order.buyer}, ${order.rt}',
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
          Text(
            '${formatRupiah(order.amount)}, ${formatTanggal(order.createdAt)}',
            style: const TextStyle(fontSize: 13.5, color: AppColors.textMuted),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: s.bg,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Text(
              s.label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: s.fg,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            order.patunganStatus == PatunganStatus.open
                ? '${order.collectedQty} dari ${order.targetQty} ${order.unit} terkumpul. ${closesInLabel(order.closesAt, now)}.'
                : '${order.collectedQty} dari ${order.targetQty} ${order.unit} terkumpul.',
            style: const TextStyle(
              fontSize: 13.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderSkeleton extends StatelessWidget {
  const _OrderSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonBox(width: 180, height: 16),
          SizedBox(height: 8),
          SkeletonBox(width: 140, height: 12),
          SizedBox(height: 6),
          SkeletonBox(width: 120, height: 12),
          SizedBox(height: 12),
          SkeletonBox(width: 160, height: 22),
        ],
      ),
    );
  }
}
