import 'dart:async';

import 'package:naura_mobile/features/patungan/domain/payment_options.dart';

import 'fakes.dart';

/// payment-options palsu yang meniru aturan server: dompet tersedia kalau saldo cukup,
/// tunai tersedia kecuali [codReason] diisi (kode alasan dari server).
class FakePaymentOptionsRepository implements PaymentOptionsRepository {
  /// Dipasang oleh Harness supaya angkanya konsisten dengan dompet dan harga patungan.
  FakeWalletRepository? wallet;
  FakePatunganRepository? patungan;

  /// Null = tunai tersedia. Mis. 'cod_blocked', 'cod_limit_count', 'cod_limit_amount', 'cod_unavailable'.
  String? codReason;

  CodUsage codUsage = const CodUsage(
    maxOpen: 2,
    maxTotal: 300000,
    openCount: 0,
    openTotal: 0,
  );

  /// Permintaan yang masuk: (id, qty).
  final calls = <({String id, int qty})>[];
  Object? error;
  Completer<void>? gate;

  @override
  Future<PaymentOptions> options(String patunganId, int qty) async {
    calls.add((id: patunganId, qty: qty));
    await gate?.future;
    if (error != null) throw error!;
    final amount = patungan!.items
        .firstWhere((p) => p.id == patunganId)
        .totalFor(qty);
    final balance = wallet!.balance;
    return PaymentOptions(
      qty: qty,
      amount: amount,
      balance: balance,
      methods: [
        MethodOption(
          method: PaymentMethod.wallet,
          available: balance >= amount,
          reason: balance >= amount ? null : 'insufficient_balance',
        ),
        MethodOption(
          method: PaymentMethod.cod,
          available: codReason == null,
          reason: codReason,
        ),
      ],
      cod: codUsage,
    );
  }
}
