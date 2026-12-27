enum ApprovalStatus {
  /// Menunggu keputusan penerima.
  pending,

  /// Disetujui, tinggal menunggu job server menjalankannya.
  approved,
  rejected,

  /// Sudah dijalankan server.
  executed,

  /// Disetujui tetapi aksinya tidak bisa dijalankan (lihat [Approval.error]).
  failed;

  /// null = status yang belum dikenal app ini. Item seperti itu dilewati, bukan ditebak.
  static ApprovalStatus? parse(String? s) =>
      values.where((v) => v.name == s).firstOrNull;
}

/// Nilai [name] dikirim apa adanya ke server.
enum ApprovalDecision { approve, reject }

class Approval {
  const Approval({
    required this.id,
    required this.agent,
    required this.actionType,
    required this.title,
    required this.summary,
    required this.status,
    required this.createdAt,
    this.assigneeName,
    this.decidedAt,
    this.executedAt,
    this.error,
  });

  final int id;

  /// Siapa yang mengusulkan, mis. `asisten` atau `sistem`.
  final String agent;
  final String actionType;

  /// Judul dan ringkasan dalam bahasa manusia, ditulis server dari data terkini.
  final String title;
  final String summary;
  final ApprovalStatus status;
  final DateTime createdAt;

  /// null = tidak ditugaskan ke siapa pun (hanya admin yang memutuskan).
  final String? assigneeName;
  final DateTime? decidedAt;
  final DateTime? executedAt;

  /// Alasan gagal, aman ditampilkan. Hanya terisi bila [status] failed.
  final String? error;

  bool get isPending => status == ApprovalStatus.pending;

  String get agentLabel => switch (agent) {
    'asisten' => 'Asisten NAURA (AI)',
    'sistem' => 'Sistem',
    _ => agent,
  };
}

/// Sudah diputuskan (di app lain, di panel admin, atau oleh keputusan yang baru saja kita kirim).
class ApprovalAlreadyDecidedException implements Exception {
  const ApprovalAlreadyDecidedException([this.status]);

  /// Status terbaru di server, kalau server menyebutkannya.
  final ApprovalStatus? status;
}

/// Usulan ini bukan untuk pengguna ini.
class ApprovalForbiddenException implements Exception {
  const ApprovalForbiddenException();
}

abstract interface class ApprovalRepository {
  /// Warga: usulan yang ditugaskan kepadanya. Admin: semuanya. Yang menunggu paling atas.
  Future<List<Approval>> list();

  /// Melempar [ApprovalAlreadyDecidedException] (409) atau [ApprovalForbiddenException] (403).
  /// Menyetujui menjalankan aksinya di server; hasilnya ada di status yang dikembalikan.
  Future<Approval> decide(int id, ApprovalDecision decision);
}
