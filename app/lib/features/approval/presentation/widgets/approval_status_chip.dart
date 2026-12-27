import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../domain/approval.dart';

/// Warna teks dipilih supaya kontras terhadap latarnya minimal 4,5 : 1 (WCAG AA).
class ApprovalStatusChip extends StatelessWidget {
  const ApprovalStatusChip(this.status, {super.key});

  final ApprovalStatus status;

  static String label(ApprovalStatus s) => switch (s) {
    ApprovalStatus.pending => 'Menunggu keputusan',
    ApprovalStatus.approved => 'Disetujui, sedang diproses',
    ApprovalStatus.rejected => 'Ditolak',
    ApprovalStatus.executed => 'Sudah dijalankan',
    ApprovalStatus.failed => 'Gagal dijalankan',
  };

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = switch (status) {
      ApprovalStatus.pending => (
        const Color(0xFF92400E),
        AppColors.warningSoft,
      ),
      ApprovalStatus.approved ||
      ApprovalStatus.executed => (AppColors.primaryDark, AppColors.successSoft),
      ApprovalStatus.rejected => (
        AppColors.textSecondary,
        AppColors.surfaceMuted,
      ),
      ApprovalStatus.failed => (const Color(0xFFA82A2A), AppColors.dangerSoft),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label(status),
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }
}
