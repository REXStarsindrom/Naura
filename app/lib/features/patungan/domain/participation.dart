import 'patungan.dart';
import 'payment_options.dart';

class MyParticipation {
  const MyParticipation({
    required this.id,
    required this.qty,
    required this.amount,
    required this.status,
    required this.createdAt,
    required this.patungan,
    this.paymentMethod = PaymentMethod.wallet,
  });

  final int id;
  final int qty;
  final int amount;

  /// held = dana dompet ditahan menunggu patungan, pending_cod = menunggu dibayar tunai saat ambil,
  /// refunded = dana dompet dikembalikan, cancelled = pesanan tunai batal (tidak ada uang yang dikembalikan).
  final String status;
  final DateTime createdAt;
  final Patungan patungan;
  final PaymentMethod paymentMethod;

  /// Batal: tidak lagi dihitung sebagai patungan yang diikuti dan tidak ada yang perlu diambil.
  bool get isVoid => status == 'refunded' || status == 'cancelled';
}

class JoinResult {
  const JoinResult({
    required this.participationId,
    required this.qty,
    required this.amount,
    required this.patungan,
    required this.balance,
    this.paymentMethod = PaymentMethod.wallet,
  });

  final int participationId;
  final int qty;
  final int amount;
  final Patungan patungan;

  /// Saldo dompet setelah ikut. Untuk tunai tidak berubah.
  final int balance;

  /// Metode yang dicatat server (bisa berbeda dari yang dipilih kalau ini jawaban ulang kunci lama).
  final PaymentMethod paymentMethod;
}
