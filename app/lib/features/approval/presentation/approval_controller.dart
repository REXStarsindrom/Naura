import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/api_approval_repository.dart';
import '../domain/approval.dart';

final approvalRepositoryProvider = Provider<ApprovalRepository>(
  (ref) => ApiApprovalRepository(ref.watch(apiClientProvider)),
);

/// Usulan untuk pengguna ini (admin: semua), menunggu dulu. Dimuat ulang saat berganti akun.
final approvalsProvider = FutureProvider<List<Approval>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(approvalRepositoryProvider).list();
});

/// Jumlah yang menunggu keputusan. null selama daftar belum (berhasil) dimuat.
final pendingApprovalCountProvider = Provider<int?>(
  (ref) => ref
      .watch(approvalsProvider)
      .whenOrNull(data: (list) => list.where((a) => a.isPending).length),
);

final approvalActionsProvider = Provider<ApprovalActions>(ApprovalActions.new);

class ApprovalActions {
  const ApprovalActions(this._ref);

  final Ref _ref;

  /// Mengirim keputusan lalu memuat ulang daftar, supaya yang tampil selalu keadaan server.
  /// Juga saat gagal: sudah diputuskan pihak lain (409) berarti daftar kita sudah usang.
  Future<Approval> decide(Approval approval, ApprovalDecision decision) async {
    try {
      return await _ref
          .read(approvalRepositoryProvider)
          .decide(approval.id, decision);
    } finally {
      _ref.invalidate(approvalsProvider);
    }
  }

  Future<void> refresh() async {
    _ref.invalidate(approvalsProvider);
    try {
      await _ref.read(approvalsProvider.future);
    } catch (_) {
      // Galat pemuatan tampil lewat state provider, bukan lewat tarik-untuk-muat.
    }
  }
}
