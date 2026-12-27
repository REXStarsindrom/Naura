import '../../../core/media/image_picker_service.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/field_errors.dart';
import '../../patungan/domain/patungan.dart';
import '../domain/product.dart';
import '../domain/seller_repository.dart';
import 'product_json.dart';

class ApiSellerRepository implements SellerRepository {
  const ApiSellerRepository(this._api);

  final ApiClient _api;

  static const _base = '$apiV1/seller/products';

  @override
  Future<List<Product>> products() async {
    final json = await _api.get(_base) as List;
    return [
      for (final p in json.cast<Map<String, dynamic>>()) productFromJson(p),
    ];
  }

  @override
  Future<Product> create(
    ProductInput input, {
    required String idempotencyKey,
  }) => _write(
    () => _api.post(
      _base,
      _body(input),
      headers: {'Idempotency-Key': idempotencyKey},
    ),
  );

  @override
  Future<Product> update(int id, ProductInput input) =>
      _write(() => _api.patch('$_base/$id', _body(input)));

  @override
  Future<Product> setActive(int id, bool active) =>
      _write(() => _api.patch('$_base/$id', {'active': active}));

  @override
  Future<Product> uploadPhoto(int id, PickedPhoto photo) => _write(
    () => _api.postFile(
      '$_base/$id/photo',
      field: 'photo',
      bytes: photo.bytes,
      filename: photo.name,
    ),
  );

  @override
  Future<List<SellerOrder>> orders() async {
    final json = await _api.get('$apiV1/seller/orders') as List;
    return [
      for (final o in json.cast<Map<String, dynamic>>()) _orderFromJson(o),
    ];
  }

  Map<String, Object> _body(ProductInput i) => {
    'name': i.name.trim(),
    'unit': i.unit.trim(),
    'normal_price': i.normalPrice,
    'group_price': i.groupPrice,
    'active': i.active,
  };

  Future<Product> _write(Future<Object?> Function() call) async {
    try {
      return productFromJson(await call() as Map<String, dynamic>);
    } on ApiException catch (e) {
      throw FieldErrors.from(e) ?? e;
    }
  }
}

SellerOrder _orderFromJson(Map<String, dynamic> j) {
  final p = j['patungan'] as Map<String, dynamic>;
  return SellerOrder(
    id: j['id'] as int,
    qty: j['qty'] as int,
    amount: j['amount'] as int,
    status: j['status'] as String,
    createdAt: DateTime.parse(j['created_at'] as String),
    buyer: j['buyer'] as String,
    patunganId: p['id'] as String,
    name: p['name'] as String,
    unit: p['unit'] as String,
    patunganStatus: PatunganStatus.parse(p['status'] as String),
    closesAt: DateTime.parse(p['closes_at'] as String),
    collectedQty: p['collected_qty'] as int,
    targetQty: p['target_qty'] as int,
    rt: p['rt'] as String,
  );
}
