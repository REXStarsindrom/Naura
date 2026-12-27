import 'participation.dart';

/// Angka ringkas untuk Profil, dihitung dari `me/participations` yang sudah dikirim server.
///
/// Peserta yang batal tidak dihitung: dompet yang dikembalikan (refunded) maupun pesanan tunai yang batal
/// (cancelled). [savings] adalah perkiraan: patungan yang masih berjalan bisa batal, dan kalau batal
/// pesertanya ikut gugur dari hitungan.
class ParticipationStats {
  const ParticipationStats({required this.joined, required this.savings});

  factory ParticipationStats.from(List<MyParticipation> all) {
    var joined = 0;
    var savings = 0;
    for (final p in all) {
      if (p.isVoid) continue;
      joined++;
      final perUnit = p.patungan.normalPrice - p.patungan.groupPrice;
      if (perUnit > 0) savings += p.qty * perUnit;
    }
    return ParticipationStats(joined: joined, savings: savings);
  }

  /// Patungan yang diikuti dan tidak batal.
  final int joined;

  /// Selisih harga normal dan harga patungan, dikali jumlah yang dibeli (Rupiah).
  final int savings;
}
