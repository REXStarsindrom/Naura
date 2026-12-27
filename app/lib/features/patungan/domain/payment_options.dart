/// Cara membayar satu kali ikut patungan. Nama enum sama dengan nilai `payment_method` di server.
enum PaymentMethod {
  /// Dompet NAURA: saldo dipotong saat ikut.
  wallet,

  /// Bayar tunai saat ambil: tidak ada potongan saat ikut, tapi kuota tetap terambil.
  cod;

  static PaymentMethod? parse(String? value) =>
      values.where((m) => m.name == value).firstOrNull;
}

/// Pemakaian dan batas bayar tunai milik warga. Angkanya dari server, bukan dari app.
class CodUsage {
  const CodUsage({
    required this.maxOpen,
    required this.maxTotal,
    required this.openCount,
    required this.openTotal,
  });

  factory CodUsage.fromJson(Map<String, dynamic> j) => CodUsage(
    maxOpen: j['max_open'] as int,
    maxTotal: j['max_total'] as int,
    openCount: j['open_count'] as int,
    openTotal: j['open_total'] as int,
  );

  /// Maksimal pesanan tunai yang belum selesai.
  final int maxOpen;

  /// Maksimal total nilai tunai yang belum selesai (Rupiah).
  final int maxTotal;
  final int openCount;
  final int openTotal;
}

class MethodOption {
  const MethodOption({
    required this.method,
    required this.available,
    this.reason,
  });

  final PaymentMethod method;
  final bool available;

  /// Kode alasan dari server kalau tidak tersedia: insufficient_balance, cod_unavailable,
  /// cod_blocked, cod_limit_count, cod_limit_amount.
  final String? reason;
}

/// Jawaban `GET patungan/{id}/payment-options?qty=`: metode yang benar-benar bisa dipakai SEKARANG.
class PaymentOptions {
  const PaymentOptions({
    required this.qty,
    required this.amount,
    required this.balance,
    required this.methods,
    required this.cod,
  });

  factory PaymentOptions.fromJson(Map<String, dynamic> j) => PaymentOptions(
    qty: j['qty'] as int,
    amount: j['amount'] as int,
    balance: j['balance'] as int,
    methods: [
      for (final m in (j['methods'] as List).cast<Map<String, dynamic>>())
        // Metode yang belum dikenal app (mis. QRIS nanti) diabaikan, bukan ditampilkan setengah jalan.
        if (PaymentMethod.parse(m['method'] as String?) case final method?)
          MethodOption(
            method: method,
            available: m['available'] as bool,
            reason: m['reason'] as String?,
          ),
    ],
    cod: CodUsage.fromJson(j['cod'] as Map<String, dynamic>),
  );

  final int qty;
  final int amount;
  final int balance;
  final List<MethodOption> methods;
  final CodUsage cod;

  MethodOption? option(PaymentMethod m) =>
      methods.where((o) => o.method == m).firstOrNull;

  bool isAvailable(PaymentMethod m) => option(m)?.available ?? false;

  /// Dompet didahulukan, lalu tunai. Null kalau tidak ada yang bisa dipakai.
  PaymentMethod? get firstAvailable =>
      PaymentMethod.values.where(isAvailable).firstOrNull;
}

/// Server menolak bayar tunai (422). [code] = cod_unavailable, cod_blocked, cod_limit_count, cod_limit_amount.
/// [usage] hanya ada untuk dua kode batas.
class CodNotAllowedException implements Exception {
  const CodNotAllowedException(this.code, {this.usage});

  final String code;
  final CodUsage? usage;
}

abstract interface class PaymentOptionsRepository {
  Future<PaymentOptions> options(String patunganId, int qty);
}
