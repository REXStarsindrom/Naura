import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/api_wallet_repository.dart';
import '../domain/wallet.dart';

final walletRepositoryProvider = Provider<WalletRepository>(
  (ref) => ApiWalletRepository(ref.watch(apiClientProvider)),
);

final walletInfoProvider = FutureProvider<WalletInfo>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(walletRepositoryProvider).info();
});

final walletEntriesProvider = FutureProvider<List<WalletEntryItem>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(walletRepositoryProvider).entries();
});

final walletActionsProvider = Provider<WalletActions>(WalletActions.new);

class WalletActions {
  const WalletActions(this._ref);

  final Ref _ref;

  Future<void> topupSimulated(int amount) async {
    await _ref.read(walletRepositoryProvider).topupSimulated(amount);
    _ref.invalidate(walletInfoProvider);
    _ref.invalidate(walletEntriesProvider);
  }
}
