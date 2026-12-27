import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../approval_controller.dart';

/// Pintu ke daftar persetujuan. Hanya ada bila Ibu punya akses: admin, atau warga yang pernah
/// diberi usulan. Selain itu tidak menempati ruang sama sekali.
class ApprovalProfileRow extends ConsumerWidget {
  const ApprovalProfileRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(
      authControllerProvider.select((a) => a.value?.role == 'admin'),
    );
    final approvals = ref.watch(approvalsProvider);
    final count = ref.watch(pendingApprovalCountProvider);
    final hasAny = approvals.value?.isNotEmpty ?? false;
    if (!isAdmin && !hasAny) return const SizedBox.shrink();

    final subtitle = count != null
        ? (count == 0
              ? 'Tidak ada usulan yang menunggu'
              : '$count usulan menunggu keputusan Ibu')
        : approvals.hasError
        ? 'Belum bisa dimuat'
        : 'Memuat';

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        0,
      ),
      child: Semantics(
        button: true,
        label: 'Persetujuan, $subtitle',
        excludeSemantics: true,
        onTap: () => context.push('/persetujuan'),
        child: Material(
          color: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            side: BorderSide(
              color: (count ?? 0) > 0
                  ? AppColors.primaryBorder
                  : AppColors.border,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            onTap: () => context.push('/persetujuan'),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Persetujuan',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if ((count ?? 0) > 0) ...[
                      const SizedBox(width: AppSpacing.sm),
                      Container(
                        constraints: const BoxConstraints(minWidth: 28),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          '$count',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: AppColors.textOnPrimary,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: AppSpacing.xs),
                    const Icon(
                      Icons.chevron_right,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
