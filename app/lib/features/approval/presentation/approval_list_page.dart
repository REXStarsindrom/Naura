import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../core/format/tanggal.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/fade_slide_in.dart';
import '../../../core/widgets/skeleton.dart';
import '../domain/approval.dart';
import 'approval_controller.dart';
import 'widgets/approval_status_chip.dart';

class ApprovalListPage extends ConsumerWidget {
  const ApprovalListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final approvals = ref.watch(approvalsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Persetujuan')),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: ref.read(approvalActionsProvider).refresh,
        child: approvals.when(
          loading: () => const _Scroll(
            children: [
              Shimmer(
                child: Column(
                  children: [
                    SkeletonBox(height: 110, radius: AppRadius.lg),
                    SizedBox(height: AppSpacing.md),
                    SkeletonBox(height: 110, radius: AppRadius.lg),
                    SizedBox(height: AppSpacing.md),
                    SkeletonBox(height: 110, radius: AppRadius.lg),
                  ],
                ),
              ),
            ],
          ),
          error: (_, _) => _Scroll(
            children: [
              ErrorView(
                message: 'Usulan belum bisa dimuat. Periksa sinyal Ibu.',
                onRetry: () => ref.invalidate(approvalsProvider),
              ),
            ],
          ),
          data: (list) => list.isEmpty
              ? const _Scroll(
                  children: [
                    EmptyView(
                      title: 'Belum ada usulan',
                      body: 'Usulan yang perlu keputusan Ibu, misalnya dari asisten NAURA, akan muncul di sini.',
                    ),
                  ],
                )
              : _Sections(list: list),
        ),
      ),
    );
  }
}

/// Selalu bisa ditarik untuk memuat ulang, juga saat isinya cuma satu pesan.
class _Scroll extends StatelessWidget {
  const _Scroll({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.all(AppSpacing.lg),
    children: children,
  );
}

class _Sections extends StatelessWidget {
  const _Sections({required this.list});

  final List<Approval> list;

  @override
  Widget build(BuildContext context) {
    final waiting = [
      for (final a in list)
        if (a.isPending) a,
    ];
    final decided = [
      for (final a in list)
        if (!a.isPending) a,
    ];
    var i = 0;

    return _Scroll(
      children: [
        _SectionTitle(
          waiting.isEmpty
              ? 'Menunggu keputusan'
              : 'Menunggu keputusan (${waiting.length})',
        ),
        if (waiting.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: AppSpacing.lg),
            child: Text(
              'Tidak ada usulan yang menunggu keputusan Ibu.',
              style: TextStyle(fontSize: 14.5, color: AppColors.textSecondary),
            ),
          ),
        for (final a in waiting)
          FadeSlideIn(
            index: i++,
            child: _ApprovalCard(approval: a),
          ),
        if (decided.isNotEmpty) ...[
          const _SectionTitle('Sudah diputuskan'),
          for (final a in decided)
            FadeSlideIn(
              index: i++,
              child: _ApprovalCard(approval: a),
            ),
        ],
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.xs,
      AppSpacing.sm,
      AppSpacing.xs,
      AppSpacing.md,
    ),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: AppColors.textPrimary,
        ),
      ),
    ),
  );
}

class _ApprovalCard extends StatelessWidget {
  const _ApprovalCard({required this.approval});

  final Approval approval;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(
            color: approval.isPending
                ? AppColors.primaryBorder
                : AppColors.border,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          onTap: () => context.push('/persetujuan/${approval.id}'),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ApprovalStatusChip(approval.status),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  approval.title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  approval.summary,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '${approval.agentLabel}, ${formatTanggal(approval.createdAt)}',
                  style: const TextStyle(
                    fontSize: 12.5,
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
