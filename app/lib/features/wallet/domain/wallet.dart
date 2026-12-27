class WalletInfo {
  const WalletInfo({required this.balance, required this.canTopupSimulated});

  final int balance;

  /// true hanya di server pengembangan. Di produksi top-up lewat pembayaran sungguhan.
  final bool canTopupSimulated;
}

class WalletEntryItem {
  const WalletEntryItem({
    required this.id,
    required this.amount,
    required this.kind,
    required this.createdAt,
  });

  final int id;

  /// Positif = masuk, negatif = keluar.
  final int amount;
  final String kind;
  final DateTime createdAt;

  String get label => switch (kind) {
    'join' => 'Ikut patungan',
    'refund' => 'Pengembalian dana',
    'topup' => 'Isi saldo',
    'topup_simulated' => 'Isi saldo (simulasi)',
    _ => 'Transaksi',
  };
}

abstract interface class WalletRepository {
  Future<WalletInfo> info();
  Future<List<WalletEntryItem>> entries();
  Future<void> topupSimulated(int amount);
}
