import '../../../core/media/image_picker_service.dart';
import 'product.dart';

abstract interface class SellerRepository {
  /// Barang milik penjual yang sedang masuk, terbaru dulu (termasuk yang nonaktif).
  Future<List<Product>> products();

  /// Melempar `FieldErrors` bila server menolak isian (422).
  /// [idempotencyKey] yang sama mengembalikan barang yang sama, jadi aman dicoba lagi.
  Future<Product> create(ProductInput input, {required String idempotencyKey});

  Future<Product> update(int id, ProductInput input);

  Future<Product> setActive(int id, bool active);

  /// Mengganti foto barang. Mengembalikan barang dengan `imageUrl` baru.
  Future<Product> uploadPhoto(int id, PickedPhoto photo);

  Future<List<SellerOrder>> orders();
}
