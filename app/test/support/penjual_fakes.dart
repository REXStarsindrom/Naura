import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:naura_mobile/core/media/image_picker_service.dart';
import 'package:naura_mobile/features/auth/domain/auth_user.dart';
import 'package:naura_mobile/features/patungan/domain/open_patungan.dart';
import 'package:naura_mobile/features/patungan/domain/patungan.dart';
import 'package:naura_mobile/features/patungan/presentation/open_patungan_controller.dart';
import 'package:naura_mobile/features/penjual/domain/product.dart';
import 'package:naura_mobile/features/penjual/domain/seller_repository.dart';
import 'package:naura_mobile/features/penjual/presentation/seller_controller.dart';

import 'fakes.dart';

/// PNG 1x1 yang sah, supaya pratinjau foto di test tidak jatuh ke galat dekode.
final onePixelPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

AuthUser penjualUser({String name = 'Toko Berkah'}) => AuthUser(
  id: 9,
  phone: '+6281200000009',
  name: name,
  role: 'penjual',
  rt: rt05,
  needsProfile: false,
);

/// Harness untuk pengguna yang sudah masuk dengan [user] (token tersimpan).
Harness harnessFor(AuthUser user, {FakePatunganRepository? patungan}) =>
    Harness(
      auth: FakeAuthRepository(meUser: user),
      tokens: MemoryTokenStore('tok-test'),
      patungan: patungan,
    );

Product makeProduct({
  int id = 1,
  String name = 'Beras Pandan Wangi',
  String unit = 'kg',
  int normal = 20000,
  int group = 17000,
  bool active = true,
  String seller = 'Toko Berkah',
  String? imageUrl,
}) => Product(
  id: id,
  name: name,
  unit: unit,
  normalPrice: normal,
  groupPrice: group,
  active: active,
  seller: seller,
  imageUrl: imageUrl,
);

SellerOrder makeSellerOrder({
  int id = 1,
  int qty = 3,
  int amount = 51000,
  String status = 'held',
  String buyer = 'Bu Sari',
  PatunganStatus patunganStatus = PatunganStatus.open,
  int collected = 8,
  int target = 15,
}) => SellerOrder(
  id: id,
  qty: qty,
  amount: amount,
  status: status,
  createdAt: testNow,
  buyer: buyer,
  patunganId: 'beras-ab12cd',
  name: 'Beras Pandan Wangi',
  unit: 'kg',
  patunganStatus: patunganStatus,
  closesAt: testNow.add(const Duration(days: 2)),
  collectedQty: collected,
  targetQty: target,
  rt: 'RT 05 / RW 03',
);

class FakeSellerRepository implements SellerRepository {
  FakeSellerRepository([List<Product>? items]) : items = items ?? [];

  /// Terbaru dulu, seperti server.
  List<Product> items;
  List<SellerOrder> orderRows = [];

  Object? listError;
  Completer<void>? listGate;
  Object? ordersError;
  Completer<void>? ordersGate;

  /// Dilempar oleh create, update, dan setActive.
  Object? writeError;
  Object? photoError;

  /// Menahan create dan update sampai selesai: menguji tombol saat menyimpan.
  Completer<void>? writeGate;

  final created = <ProductInput>[];

  /// Kunci idempotensi tiap [create], berurutan.
  final keys = <String>[];
  final updated = <({int id, ProductInput input})>[];
  final activeCalls = <({int id, bool active})>[];
  final uploads = <({int id, PickedPhoto photo})>[];
  var listCalls = 0;
  var _nextId = 100;

  @override
  Future<List<Product>> products() async {
    listCalls++;
    await listGate?.future;
    if (listError != null) throw listError!;
    return items;
  }

  @override
  Future<Product> create(
    ProductInput input, {
    required String idempotencyKey,
  }) async {
    created.add(input);
    keys.add(idempotencyKey);
    await writeGate?.future;
    if (writeError != null) throw writeError!;
    final p = makeProduct(
      id: _nextId++,
      name: input.name.trim(),
      unit: input.unit.trim(),
      normal: input.normalPrice,
      group: input.groupPrice,
      active: input.active,
    );
    items = [p, ...items];
    return p;
  }

  @override
  Future<Product> update(int id, ProductInput input) async {
    updated.add((id: id, input: input));
    await writeGate?.future;
    if (writeError != null) throw writeError!;
    return _replace(
      id,
      (p) => makeProduct(
        id: id,
        name: input.name.trim(),
        unit: input.unit.trim(),
        normal: input.normalPrice,
        group: input.groupPrice,
        active: input.active,
        imageUrl: p.imageUrl,
      ),
    );
  }

  @override
  Future<Product> setActive(int id, bool active) async {
    activeCalls.add((id: id, active: active));
    if (writeError != null) throw writeError!;
    return _replace(
      id,
      (p) => makeProduct(
        id: id,
        name: p.name,
        unit: p.unit,
        normal: p.normalPrice,
        group: p.groupPrice,
        active: active,
        imageUrl: p.imageUrl,
      ),
    );
  }

  @override
  Future<Product> uploadPhoto(int id, PickedPhoto photo) async {
    uploads.add((id: id, photo: photo));
    if (photoError != null) throw photoError!;
    return _replace(
      id,
      (p) => makeProduct(
        id: id,
        name: p.name,
        unit: p.unit,
        normal: p.normalPrice,
        group: p.groupPrice,
        active: p.active,
        imageUrl: 'http://srv.test/private-files/products/$id.jpg?signature=x',
      ),
    );
  }

  @override
  Future<List<SellerOrder>> orders() async {
    await ordersGate?.future;
    if (ordersError != null) throw ordersError!;
    return orderRows;
  }

  Product _replace(int id, Product Function(Product) change) {
    final updated = change(items.firstWhere((p) => p.id == id));
    items = [for (final p in items) p.id == id ? updated : p];
    return updated;
  }
}

class FakeOpenPatunganRepository implements OpenPatunganRepository {
  FakeOpenPatunganRepository([List<Product>? catalog])
    : catalog = catalog ?? [];

  List<Product> catalog;

  /// Dipasang oleh [PenjualFakes.overrides]: patungan yang dibuka masuk ke daftar RT.
  FakePatunganRepository? patungan;

  Object? catalogError;
  Completer<void>? catalogGate;

  /// Dilempar oleh [open] (mis. FieldErrors, ApiException).
  Object? openError;
  Completer<void>? openGate;

  final opened = <OpenPatunganInput>[];

  /// Kunci idempotensi tiap [open], berurutan.
  final keys = <String>[];
  var catalogCalls = 0;

  @override
  Future<List<Product>> products() async {
    catalogCalls++;
    await catalogGate?.future;
    if (catalogError != null) throw catalogError!;
    return catalog;
  }

  @override
  Future<Patungan> open(
    OpenPatunganInput input, {
    required String idempotencyKey,
  }) async {
    opened.add(input);
    keys.add(idempotencyKey);
    await openGate?.future;
    if (openError != null) throw openError!;
    final product = catalog.firstWhere((p) => p.id == input.productId);
    final created = Patungan(
      id: 'baru-${opened.length}',
      name: product.name,
      seller: product.seller,
      unit: product.unit,
      normalPrice: product.normalPrice,
      groupPrice: input.groupPrice,
      collectedQty: 0,
      targetQty: input.targetQty,
      status: PatunganStatus.open,
      closesAt: input.closesAt,
      pickupPlace: 'Posko RT 05',
      pickupTime: 'Jadwal menyusul',
    );
    patungan?.items = [created, ...patungan!.items];
    return created;
  }
}

class FakeImagePickerService implements ImagePickerService {
  /// null = pengguna membatalkan.
  PickedPhoto? result = PickedPhoto(name: 'foto.jpg', bytes: onePixelPng);
  Object? error;
  final calls = <PhotoSource>[];

  @override
  Future<PickedPhoto?> pick(PhotoSource source) async {
    calls.add(source);
    if (error != null) throw error!;
    return result;
  }
}

/// Kumpulan fake irisan penjual dan buka patungan; dipasang Harness lewat [overrides].
class PenjualFakes {
  final seller = FakeSellerRepository();
  final open = FakeOpenPatunganRepository();
  final picker = FakeImagePickerService();

  List<Override> overrides(FakePatunganRepository patungan) {
    open.patungan ??= patungan;
    return [
      sellerRepositoryProvider.overrideWithValue(seller),
      openPatunganRepositoryProvider.overrideWithValue(open),
      imagePickerServiceProvider.overrideWithValue(picker),
    ];
  }
}
