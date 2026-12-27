import '../../../core/network/api_client.dart';
import '../domain/wallet.dart';

class ApiWalletRepository implements WalletRepository {
  const ApiWalletRepository(this._api);

  final ApiClient _api;

  @override
  Future<WalletInfo> info() async {
    final j = await _api.get('$apiV1/wallet') as Map;
    return WalletInfo(
      balance: j['balance'] as int,
      canTopupSimulated: j['can_topup_simulated'] as bool,
    );
  }

  @override
  Future<List<WalletEntryItem>> entries() async {
    final json = await _api.get('$apiV1/wallet/entries') as List;
    return [
      for (final e in json.cast<Map<String, dynamic>>())
        WalletEntryItem(
          id: e['id'] as int,
          amount: e['amount'] as int,
          kind: e['kind'] as String,
          createdAt: DateTime.parse(e['created_at'] as String),
        ),
    ];
  }

  @override
  Future<void> topupSimulated(int amount) async {
    await _api.post('$apiV1/wallet/topup', {'amount': amount});
  }
}
