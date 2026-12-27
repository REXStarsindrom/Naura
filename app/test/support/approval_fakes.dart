import 'dart:async';

import 'package:naura_mobile/features/approval/domain/approval.dart';

final _created = DateTime.utc(2026, 12, 27, 2);

Approval makeApproval({
  int id = 1,
  String title = 'Tutup patungan Gula Pasir',
  String summary =
      'Patungan Gula Pasir ditutup sekarang, sebelum batas waktunya. Terkumpul 8 dari 15 kg. '
      'Kuota belum penuh, jadi patungan dibatalkan dan dana peserta kembali ke dompet masing-masing.',
  ApprovalStatus status = ApprovalStatus.pending,
  String agent = 'asisten',
  String? assignee = 'Bu Sari',
  String? error,
}) => Approval(
  id: id,
  agent: agent,
  actionType: 'close_patungan',
  title: title,
  summary: summary,
  status: status,
  createdAt: _created,
  assigneeName: assignee,
  decidedAt: status == ApprovalStatus.pending ? null : _created,
  executedAt: status == ApprovalStatus.executed ? _created : null,
  error: error,
);

/// Persetujuan palsu yang meniru server: setuju mengubah status jadi executed (atau failed bila
/// [executionError] diisi), tolak jadi rejected, dan memutuskan yang sudah diputuskan = 409.
class FakeApprovalRepository implements ApprovalRepository {
  List<Approval> items = [];

  /// Menahan daftar sampai selesai, untuk menguji keadaan memuat.
  Completer<void>? listGate;
  Object? listError;
  var listCalls = 0;

  /// Menahan keputusan di tengah jalan.
  Completer<void>? decideGate;

  /// Setiap keputusan mengambil satu dari antrean ini lebih dulu: lempar kalau bukan null.
  final failures = <Object?>[];

  /// Kalau diisi, aksi yang disetujui gagal dijalankan dengan pesan ini.
  String? executionError;

  /// Kalau true, job server belum jalan: setuju berhenti di `approved`.
  bool jobPending = false;

  final decisions = <({int id, ApprovalDecision decision})>[];

  @override
  Future<List<Approval>> list() async {
    listCalls++;
    await listGate?.future;
    if (listError != null) throw listError!;
    return [
      ...items.where((a) => a.isPending),
      ...items.where((a) => !a.isPending),
    ];
  }

  @override
  Future<Approval> decide(int id, ApprovalDecision decision) async {
    decisions.add((id: id, decision: decision));
    await decideGate?.future;
    if (failures.isNotEmpty) {
      final f = failures.removeAt(0);
      if (f != null) throw f;
    }
    final current = items.firstWhere((a) => a.id == id);
    if (!current.isPending) {
      throw ApprovalAlreadyDecidedException(current.status);
    }
    final status = decision == ApprovalDecision.reject
        ? ApprovalStatus.rejected
        : jobPending
        ? ApprovalStatus.approved
        : executionError != null
        ? ApprovalStatus.failed
        : ApprovalStatus.executed;
    final updated = makeApproval(
      id: id,
      title: current.title,
      summary: current.summary,
      status: status,
      agent: current.agent,
      assignee: current.assigneeName,
      error: status == ApprovalStatus.failed ? executionError : null,
    );
    items = [for (final a in items) a.id == id ? updated : a];
    return updated;
  }
}
