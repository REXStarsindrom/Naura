import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/api_payment_options_repository.dart';
import '../domain/payment_options.dart';

final paymentOptionsRepositoryProvider = Provider<PaymentOptionsRepository>(
  (ref) => ApiPaymentOptionsRepository(ref.watch(apiClientProvider)),
);

typedef PaymentOptionsKey = ({String id, int qty});

/// Dihitung ulang per jumlah: kecukupan saldo dan batas tunai bergantung pada total.
final paymentOptionsProvider = FutureProvider.autoDispose
    .family<PaymentOptions, PaymentOptionsKey>((ref, key) {
      ref.watch(currentUserIdProvider);
      return ref
          .watch(paymentOptionsRepositoryProvider)
          .options(key.id, key.qty);
    });
