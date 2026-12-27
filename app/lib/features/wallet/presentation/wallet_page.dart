import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../core/format/rupiah.dart';
import '../../../core/format/tanggal.dart';
import '../../../core/widgets/count_up_text.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/fade_slide_in.dart';
import '../../../core/widgets/page_header.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/skeleton.dart';
import '../domain/wallet.dart';
import 'wallet_controller.dart';

const _topupChoices = [20000, 50000, 100000];

class WalletPage extends ConsumerWidget {
  const WalletPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final info = ref.watch(walletInfoProvider);
    final entries = ref.watch(walletEntriesProvider);

    Future<void> refresh() async {
      ref.invalidate(walletInfoProvider);
      ref.invalidate(walletEntriesProvider);
      await ref.read(walletEntriesProvider.future);
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
            children: [
              const PageHeader('Dompet'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: info.when(
                  loading: () => const Shimmer(
                    child: SkeletonBox(height: 150, radius: AppRadius.xl),
                  ),
                  error: (_, _) => SizedBox(
                    height: 150,
                    child: ErrorView(
                      onRetry: () => ref.invalidate(walletInfoProvider),
                    ),
                  ),
                  data: (w) => FadeSlideIn(child: _BalanceCard(info: w)),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.xxl,
                  AppSpacing.xl,
                  AppSpacing.sm,
                ),
                child: Text(
                  'Riwayat',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
              entries.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                  child: Shimmer(
                    child: Column(
                      children: [
                        SkeletonBox(height: 44),
                        SizedBox(height: 10),
                        SkeletonBox(height: 44),
                        SizedBox(height: 10),
                        SkeletonBox(height: 44),
                      ],
                    ),
                  ),
                ),
                error: (_, _) => ErrorView(
                  onRetry: () => ref.invalidate(walletEntriesProvider),
                ),
                data: (list) => list.isEmpty
                    ? const EmptyView(
                        title: 'Belum ada transaksi',
                        body: 'Isi saldo dan ikut patungan, riwayatnya muncul di sini.',
                      )
                    : Column(
                        children: [
                          for (var i = 0; i < list.length; i++)
                            FadeSlideIn(
                              index: i,
                              child: _EntryRow(entry: list[i]),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BalanceCard extends ConsumerWidget {
  const _BalanceCard({required this.info});

  final WalletInfo info;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Saldo NAURA',
            style: TextStyle(fontSize: 14, color: Color(0xFFCDE7D8)),
          ),
          const SizedBox(height: 4),
          CountUpText(
            value: info.balance,
            format: formatRupiah,
            style: const TextStyle(
              fontSize: 38,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (info.canTopupSimulated)
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.primaryDark,
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: () => _chooseAmount(context, ref),
                child: const Text('Isi saldo (simulasi)'),
              ),
            )
          else
            const Text(
              'Isi saldo lewat pembayaran belum tersedia. Menyusul di versi berikutnya.',
              style: TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: Color(0xFFCDE7D8),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _chooseAmount(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final amount = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            0,
            AppSpacing.xl,
            AppSpacing.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Isi saldo (simulasi)',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 4),
              const Text(
                'Hanya di server pengembangan. Tidak ada uang sungguhan yang berpindah.',
                style: TextStyle(
                  fontSize: 13.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              for (final a in _topupChoices)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: PrimaryButton(
                    title: '+ ${formatRupiah(a)}',
                    onPressed: () => Navigator.of(context).pop(a),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (amount == null) return;
    try {
      await ref.read(walletActionsProvider).topupSimulated(amount);
      HapticFeedback.mediumImpact();
      messenger.showSnackBar(
        SnackBar(content: Text('Saldo bertambah ${formatRupiah(amount)}.')),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Gagal mengisi saldo. Coba lagi.')),
      );
    }
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.entry});

  final WalletEntryItem entry;

  @override
  Widget build(BuildContext context) {
    final incoming = entry.amount > 0;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: 9,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.label,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  formatTanggal(entry.createdAt),
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${incoming ? '+' : '-'}${formatRupiah(entry.amount.abs())}',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: incoming ? AppColors.success : AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
