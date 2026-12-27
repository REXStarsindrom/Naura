import '../../../core/network/api_client.dart';
import '../domain/participation.dart';
import '../domain/patungan.dart';
import '../domain/patungan_repository.dart';
import '../domain/payment_options.dart';

class ApiPatunganRepository implements PatunganRepository {
  const ApiPatunganRepository(this._api);

  final ApiClient _api;

  @override
  Future<List<Patungan>> list() async {
    final json = await _api.get('$apiV1/patungan') as List;
    return [
      for (final item in json) patunganFromJson(item as Map<String, dynamic>),
    ];
  }

  @override
  Future<JoinResult> join(
    String id,
    int qty, {
    required String idempotencyKey,
    PaymentMethod paymentMethod = PaymentMethod.wallet,
  }) async {
    try {
      final json = await _api.post(
        '$apiV1/patungan/$id/join',
        {'qty': qty, 'payment_method': paymentMethod.name},
        headers: {'Idempotency-Key': idempotencyKey},
      ) as Map<String, dynamic>;
      final participation = json['participation'] as Map<String, dynamic>;
      return JoinResult(
        participationId: participation['id'] as int,
        qty: participation['qty'] as int,
        amount: participation['amount'] as int,
        patungan: patunganFromJson(json['patungan'] as Map<String, dynamic>),
        balance: json['balance'] as int,
        paymentMethod:
            PaymentMethod.parse(participation['payment_method'] as String?) ??
            PaymentMethod.wallet,
      );
    } on ApiException catch (e) {
      final body = e.body as Map?;
      throw switch (e.code) {
        'quota_exceeded' => QuotaExceededException(body!['remaining'] as int),
        'patungan_closed' => const PatunganClosedException(),
        'insufficient_balance' => InsufficientBalanceException(
          balance: body!['balance'] as int,
          needed: body['needed'] as int,
        ),
        'cod_unavailable' || 'cod_blocked' => CodNotAllowedException(e.code!),
        'cod_limit_count' || 'cod_limit_amount' => CodNotAllowedException(
          e.code!,
          usage: CodUsage.fromJson(body!.cast<String, dynamic>()),
        ),
        _ => e,
      };
    }
  }

  @override
  Future<List<MyParticipation>> myParticipations() async {
    final json = await _api.get('$apiV1/me/participations') as List;
    return [
      for (final p in json.cast<Map<String, dynamic>>())
        MyParticipation(
          id: p['id'] as int,
          qty: p['qty'] as int,
          amount: p['amount'] as int,
          status: p['status'] as String,
          createdAt: DateTime.parse(p['created_at'] as String),
          patungan: patunganFromJson(p['patungan'] as Map<String, dynamic>),
          paymentMethod:
              PaymentMethod.parse(p['payment_method'] as String?) ??
              PaymentMethod.wallet,
        ),
    ];
  }
}

Patungan patunganFromJson(Map<String, dynamic> j) => Patungan(
  id: j['id'] as String,
  name: j['name'] as String,
  seller: j['seller'] as String,
  unit: j['unit'] as String,
  normalPrice: j['normal_price'] as int,
  groupPrice: j['group_price'] as int,
  collectedQty: j['collected_qty'] as int,
  targetQty: j['target_qty'] as int,
  status: PatunganStatus.parse(j['status'] as String),
  closesAt: DateTime.parse(j['closes_at'] as String),
  pickupPlace: j['pickup_place'] as String,
  pickupTime: j['pickup_time'] as String,
);
