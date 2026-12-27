import 'participation.dart';
import 'patungan.dart';
import 'payment_options.dart';

/// Server menolak karena sisa kuota tidak cukup. [remaining] adalah sisa terbaru.
class QuotaExceededException implements Exception {
  const QuotaExceededException(this.remaining);

  final int remaining;
}

/// Sudah lewat deadline, penuh, atau dibatalkan.
class PatunganClosedException implements Exception {
  const PatunganClosedException();
}

class InsufficientBalanceException implements Exception {
  const InsufficientBalanceException({
    required this.balance,
    required this.needed,
  });

  final int balance;
  final int needed;
}

abstract interface class PatunganRepository {
  Future<List<Patungan>> list();

  /// [idempotencyKey] sama berarti permintaan yang sama: aman diulang saat jaringan putus
  /// tanpa memotong dompet dua kali. Mengganti metode bayar berarti niat baru, jadi kunci baru.
  /// Bayar tunai yang ditolak melempar [CodNotAllowedException].
  Future<JoinResult> join(
    String id,
    int qty, {
    required String idempotencyKey,
    PaymentMethod paymentMethod = PaymentMethod.wallet,
  });

  Future<List<MyParticipation>> myParticipations();
}
