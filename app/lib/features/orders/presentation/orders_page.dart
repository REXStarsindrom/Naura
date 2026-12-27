import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../core/format/rupiah.dart';
import '../../../core/format/tanggal.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/fade_slide_in.dart';
import '../../../core/widgets/page_header.dart';
import '../../../core/widgets/product_thumb.dart';
import '../../../core/widgets/skeleton.dart';
import '../../patungan/domain/participation.dart';
import '../../patungan/domain/patungan.dart';
import '../../patungan/domain/payment_options.dart';
import '../../patungan/presentation/patungan_controller.dart';
import '../../patungan/presentation/widgets/patungan_card.dart';

class OrdersPage extends ConsumerWidget {
  const OrdersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(myParticipationsProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            ref.invalidate(myParticipationsProvider);
            await ref.read(myParticipationsProvider.future);
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              const SliverToBoxAdapter(child: PageHeader('Pesanan saya')),
              ...orders.when(
                loading: () => const [
                  SliverPadding(
                    padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                    sliver: SliverToBoxAdapter(
                      child: Shimmer(
                        child: Column(
                          children: [
                            PatunganCardSkeleton(),
                            SizedBox(height: AppSpacing.md),
                            PatunganCardSkeleton(),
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
                      onRetry: () => ref.invalidate(myParticipationsProvider),
                    ),
                  ),
                ],
                data: (list) => list.isEmpty
                    ? [
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: EmptyView(
                            title: 'Belum ada pesanan',
                            body: 'Pesanan muncul di sini setelah Ibu ikut sebuah patungan.',
                            action: OutlinedButton(
                              onPressed: () => context.go('/'),
                              child: const Text('Lihat patungan'),
                            ),
                          ),
                        ),
                      ]
                    : [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            0,
                            AppSpacing.lg,
                            AppSpacing.xxl,
                          ),
                          sliver: SliverList.separated(
                            itemCount: list.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: AppSpacing.md),
                            itemBuilder: (_, i) => FadeSlideIn(
                              index: i,
                              child: _OrderCard(order: list[i]),
                            ),
                          ),
                        ),
                      ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

({String label, Color fg, Color bg}) _statusOf(MyParticipation o) {
  if (o.status == 'refunded') {
    return (
      label: 'Dana dikembalikan',
      fg: AppColors.textSecondary,
      bg: AppColors.surfaceMuted,
    );
  }
  if (o.status == 'cancelled') {
    // Pesanan tunai yang batal: tidak pernah ada uang yang dipotong.
    return (
      label: 'Dibatalkan, tidak ada yang dibayar',
      fg: AppColors.textSecondary,
      bg: AppColors.surfaceMuted,
    );
  }
  final cod = o.paymentMethod == PaymentMethod.cod;
  if (o.patungan.status == PatunganStatus.fulfilled) {
    return (
      label: cod
          ? 'Kuota penuh, siap diambil, bayar tunai'
          : 'Kuota penuh, siap diambil',
      fg: AppColors.success,
      bg: AppColors.successSoft,
    );
  }
  return (
    label: cod
        ? 'Menunggu kuota penuh, bayar tunai saat ambil'
        : 'Menunggu kuota penuh',
    fg: AppColors.accentOrange,
    bg: AppColors.accentOrangeSoft,
  );
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order});

  final MyParticipation order;

  @override
  Widget build(BuildContext context) {
    final p = order.patungan;
    final s = _statusOf(order);
    final ready = !order.isVoid && p.status == PatunganStatus.fulfilled;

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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProductThumb(name: p.name, size: 56),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.name,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${order.qty} ${p.unit}, ${formatRupiah(order.amount)}',
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    Text(
                      formatTanggal(order.createdAt),
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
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
          if (ready) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Ambil di ${p.pickupPlace}, ${p.pickupTime}',
              style: const TextStyle(
                fontSize: 13.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
