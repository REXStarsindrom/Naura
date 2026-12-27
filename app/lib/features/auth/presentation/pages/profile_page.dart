import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../core/format/rupiah.dart';
import '../../../../core/motion/motion.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../../../core/widgets/page_header.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../patungan/domain/participation_stats.dart';
import '../../../patungan/presentation/patungan_controller.dart';
import '../../../wallet/presentation/wallet_controller.dart';
import '../../../approval/presentation/widgets/approval_profile_row.dart';
import '../auth_controller.dart';
import '../delete_account_dialog.dart';

const _roleLabel = {
  'warga': 'Warga',
  'mitra_antar': 'Mitra antar',
  'penjual': 'Penjual',
  'admin': 'Admin',
};

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;

    Future<void> confirmSignOut() async {
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Keluar dari NAURA?'),
          content: const Text('Ibu perlu kode SMS lagi untuk masuk.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              child: const Text('Keluar'),
            ),
          ],
        ),
      );
      if (yes == true) {
        await ref.read(authControllerProvider.notifier).signOut();
      }
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
          children: [
            const PageHeader('Profil'),
            if (user != null) ...[
              FadeSlideIn(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xl,
                  ),
                  child: Row(
                    children: [
                      // Inisial, bukan foto: belum ada foto profil dari pengguna.
                      ExcludeSemantics(
                        child: CircleAvatar(
                          radius: 32,
                          backgroundColor: AppColors.primarySoft,
                          child: Text(
                            user.name.isEmpty
                                ? '?'
                                : user.name.characters.first.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.lg),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              user.phone,
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              const FadeSlideIn(
                index: 1,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                  child: _Stats(),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              FadeSlideIn(
                index: 2,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: [
                        _Row(
                          'RT',
                          user.rt == null
                              ? '-'
                              : '${user.rt!.name}, Kel. ${user.rt!.kelurahan}',
                        ),
                        _Row('Posko', user.rt?.poskoName ?? '-'),
                        // "Warga" tidak perlu ditulis di tiap profil warga.
                        if (user.role != 'warga')
                          _Row('Peran', _roleLabel[user.role] ?? user.role),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            // Pintu ke Persetujuan; dengan sendirinya hilang bila Ibu tidak punya akses.
            const ApprovalProfileRow(),
            const SizedBox(height: AppSpacing.xl),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Column(
                children: [
                  // Titik masuk peran penjual (navbar per peran menyusul, U.13).
                  if (user?.role == 'penjual') ...[
                    for (final (label, path) in const [
                      ('Barang saya', '/penjual/barang'),
                      ('Pesanan masuk', '/penjual/pesanan'),
                    ]) ...[
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                        ),
                        onPressed: () => context.push(path),
                        child: Text(label),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                  ],
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: () => context.push('/profil/ubah'),
                    child: const Text('Ubah nama dan RT'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(
                        color: AppColors.dangerSoft,
                        width: 1.5,
                      ),
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: confirmSignOut,
                    child: const Text('Keluar'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: deleteAccountTextColor,
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: () => showDeleteAccountDialog(context),
                    child: const Text('Hapus akun'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tiga angka dari data nyata: pesanan dan dompet yang sama dengan tab Pesanan dan Dompet.
class _Stats extends ConsumerWidget {
  const _Stats();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(myParticipationsProvider);
    final wallet = ref.watch(walletInfoProvider);

    final failed =
        (orders.hasError && !orders.isLoading) ||
        (wallet.hasError && !wallet.isLoading);
    final stats = orders.hasValue
        ? ParticipationStats.from(orders.requireValue)
        : null;
    final balance = wallet.hasValue ? wallet.requireValue.balance : null;

    final Widget child;
    if (failed) {
      child = _StatsError(
        key: const ValueKey('error'),
        onRetry: () {
          ref.invalidate(myParticipationsProvider);
          ref.invalidate(walletInfoProvider);
        },
      );
    } else if (stats == null || balance == null) {
      child = const Shimmer(
        key: ValueKey('loading'),
        child: Row(
          children: [
            Expanded(child: SkeletonBox(height: 76, radius: AppRadius.md)),
            SizedBox(width: AppSpacing.sm),
            Expanded(child: SkeletonBox(height: 76, radius: AppRadius.md)),
            SizedBox(width: AppSpacing.sm),
            Expanded(child: SkeletonBox(height: 76, radius: AppRadius.md)),
          ],
        ),
      );
    } else {
      child = IntrinsicHeight(
        key: const ValueKey('data'),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _StatBox(
                label: 'Patungan diikuti',
                value: '${stats.joined}',
                onTap: () => context.go('/pesanan'),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _StatBox(
                label: 'Perkiraan hemat',
                value: formatRupiah(stats.savings),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _StatBox(
                label: 'Saldo',
                value: formatRupiah(balance),
                onTap: () => context.go('/dompet'),
              ),
            ),
          ],
        ),
      );
    }

    return AnimatedSwitcher(
      duration: Motion.scaled(context, Motion.base),
      switchInCurve: Motion.settle,
      child: child,
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({required this.label, required this.value, this.onTap});

  final String label;
  final String value;

  /// null = hanya angka, tidak bisa diketuk.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      label: '$label: $value',
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: const BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  label,
                  maxLines: 2,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.25,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatsError extends StatelessWidget {
  const _StatsError({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Angka belum bisa dimuat. Periksa sinyal Ibu.',
              style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 64,
            child: Text(
              label,
              style: const TextStyle(fontSize: 14, color: AppColors.textMuted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
