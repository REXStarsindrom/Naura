import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../wallet/presentation/wallet_controller.dart';
import '../data/api_patungan_repository.dart';
import '../domain/participation.dart';
import '../domain/patungan.dart';
import '../domain/patungan_repository.dart';
import '../domain/payment_options.dart';

final patunganRepositoryProvider = Provider<PatunganRepository>(
  (ref) => ApiPatunganRepository(ref.watch(apiClientProvider)),
);

/// Dipasang di tempat yang bisa diganti test: jam tidak boleh dibaca langsung dari DateTime.now().
final clockProvider = Provider<DateTime Function()>((_) => DateTime.now);

final patunganListProvider =
    AsyncNotifierProvider<PatunganListController, List<Patungan>>(
      PatunganListController.new,
    );

class PatunganListController extends AsyncNotifier<List<Patungan>> {
  @override
  Future<List<Patungan>> build() {
    ref.watch(currentUserIdProvider);
    ref.watch(currentRtIdProvider);
    return ref.watch(patunganRepositoryProvider).list();
  }

  /// Ikut patungan. Kalau kuota berubah atau patungan sudah tutup, daftar dimuat ulang supaya
  /// layar menampilkan keadaan terbaru, lalu exception dilempar lagi untuk ditampilkan.
  Future<JoinResult> join(
    String id,
    int qty,
    String idempotencyKey, {
    PaymentMethod paymentMethod = PaymentMethod.wallet,
  }) async {
    try {
      final result = await ref
          .read(patunganRepositoryProvider)
          .join(
            id,
            qty,
            idempotencyKey: idempotencyKey,
            paymentMethod: paymentMethod,
          );
      state = AsyncData([
        for (final p in state.requireValue) p.id == id ? result.patungan : p,
      ]);
      ref.invalidate(myParticipationsProvider);
      ref.invalidate(walletInfoProvider);
      ref.invalidate(walletEntriesProvider);
      return result;
    } on QuotaExceededException {
      ref.invalidateSelf();
      rethrow;
    } on PatunganClosedException {
      ref.invalidateSelf();
      rethrow;
    }
  }
}

final myParticipationsProvider = FutureProvider<List<MyParticipation>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(patunganRepositoryProvider).myParticipations();
});
