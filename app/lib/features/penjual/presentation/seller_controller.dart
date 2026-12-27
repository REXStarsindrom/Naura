import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/media/image_picker_service.dart';
import '../../../core/network/api_client.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/api_seller_repository.dart';
import '../domain/product.dart';
import '../domain/seller_repository.dart';

final sellerRepositoryProvider = Provider<SellerRepository>(
  (ref) => ApiSellerRepository(ref.watch(apiClientProvider)),
);

/// Barang tersimpan, tetapi unggah fotonya gagal. Pemanggil tidak boleh menyimpan ulang sebagai
/// barang baru (akan jadi dobel); cukup arahkan penjual memilih foto lagi dari daftar.
class PhotoUploadFailed implements Exception {
  const PhotoUploadFailed(this.product);

  final Product product;
}

final sellerProductsProvider =
    AsyncNotifierProvider<SellerProductsController, List<Product>>(
      SellerProductsController.new,
    );

class SellerProductsController extends AsyncNotifier<List<Product>> {
  @override
  Future<List<Product>> build() {
    ref.watch(currentUserIdProvider);
    return ref.watch(sellerRepositoryProvider).products();
  }

  SellerRepository get _repo => ref.read(sellerRepositoryProvider);

  /// Buat (existing == null) atau ubah barang, lalu unggah foto bila dipilih.
  /// [idempotencyKey] hanya dipakai saat membuat; mengubah barang dua kali hasilnya sama.
  Future<Product> save(
    ProductInput input, {
    required String idempotencyKey,
    Product? existing,
    PickedPhoto? photo,
  }) async {
    var saved = existing == null
        ? await _repo.create(input, idempotencyKey: idempotencyKey)
        : await _repo.update(existing.id, input);
    _put(saved);
    if (photo != null) {
      try {
        saved = await _repo.uploadPhoto(saved.id, photo);
        _put(saved);
      } catch (_) {
        throw PhotoUploadFailed(saved);
      }
    }
    return saved;
  }

  Future<void> setActive(Product product, bool active) async {
    _put(await _repo.setActive(product.id, active));
  }

  /// Ganti barang bila sudah ada, kalau tidak taruh di paling atas (server mengurutkan terbaru dulu).
  void _put(Product product) {
    final current = state.value;
    if (current == null) {
      ref.invalidateSelf();
      return;
    }
    final exists = current.any((p) => p.id == product.id);
    state = AsyncData(
      exists
          ? [for (final p in current) p.id == product.id ? product : p]
          : [product, ...current],
    );
  }
}

final sellerOrdersProvider = FutureProvider<List<SellerOrder>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(sellerRepositoryProvider).orders();
});
