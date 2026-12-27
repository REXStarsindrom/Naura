import '../../../core/network/api_client.dart';
import '../../../core/network/field_errors.dart';
import '../../penjual/data/product_json.dart';
import '../../penjual/domain/product.dart';
import '../domain/open_patungan.dart';
import '../domain/patungan.dart';
import 'api_patungan_repository.dart';

class ApiOpenPatunganRepository implements OpenPatunganRepository {
  const ApiOpenPatunganRepository(this._api);

  final ApiClient _api;

  @override
  Future<List<Product>> products() async {
    final json = await _api.get('$apiV1/products') as List;
    return [
      for (final p in json.cast<Map<String, dynamic>>()) productFromJson(p),
    ];
  }

  @override
  Future<Patungan> open(
    OpenPatunganInput input, {
    required String idempotencyKey,
  }) async {
    try {
      final json = await _api.post(
        '$apiV1/patungan',
        {
          'product_id': input.productId,
          'target_qty': input.targetQty,
          'group_price': input.groupPrice,
          // UTC dengan akhiran Z: server mengubahnya ke zona waktunya sendiri.
          'closes_at': input.closesAt.toUtc().toIso8601String(),
        },
        headers: {'Idempotency-Key': idempotencyKey},
      );
      return patunganFromJson(json as Map<String, dynamic>);
    } on ApiException catch (e) {
      throw FieldErrors.from(e) ?? e;
    }
  }
}
