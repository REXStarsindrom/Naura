import '../../patungan/domain/patungan.dart';

/// Barang milik penjual. [groupPrice] = harga patungan yang disarankan.
class Product {
  const Product({
    required this.id,
    required this.name,
    required this.unit,
    required this.normalPrice,
    required this.groupPrice,
    required this.active,
    required this.seller,
    this.imageUrl,
  });

  final int id;
  final String name;
  final String unit;
  final int normalPrice;
  final int groupPrice;
  final bool active;
  final String seller;

  /// URL bertanda tangan sementara (10 menit). null = belum ada foto.
  final String? imageUrl;
}

class ProductInput {
  const ProductInput({
    required this.name,
    required this.unit,
    required this.normalPrice,
    required this.groupPrice,
    this.active = true,
  });

  final String name;
  final String unit;
  final int normalPrice;
  final int groupPrice;
  final bool active;
}

/// Aturan yang sama dengan server (`ProductController::validated`). Server tetap menentukan.
abstract final class ProductRules {
  static const nameMin = 2;
  static const nameMax = 60;
  static const unitMax = 12;
  static const maxPrice = 1000000;

  /// Kunci kolom sama dengan JSON server. Kosong = valid.
  static Map<String, String> validate({
    required String name,
    required String unit,
    required int? normalPrice,
    required int? groupPrice,
  }) {
    final errors = <String, String>{};
    final n = name.trim();
    if (n.length < nameMin || n.length > nameMax) {
      errors['name'] = 'Nama barang $nameMin sampai $nameMax huruf.';
    }
    final u = unit.trim();
    if (u.isEmpty || u.length > unitMax) {
      errors['unit'] = 'Isi satuan, paling panjang $unitMax huruf. Contoh: kg.';
    }
    if (normalPrice == null || normalPrice < 1 || normalPrice > maxPrice) {
      errors['normal_price'] = 'Harga normal antara Rp1 dan Rp1.000.000.';
    }
    if (groupPrice == null || groupPrice < 1 || groupPrice > maxPrice) {
      errors['group_price'] = 'Harga patungan antara Rp1 dan Rp1.000.000.';
    } else if (normalPrice != null && groupPrice >= normalPrice) {
      errors['group_price'] =
          'Harga patungan harus lebih rendah dari harga normal.';
    }
    return errors;
  }
}

/// Partisipasi warga pada patungan dari barang penjual ini (pesanan masuk).
class SellerOrder {
  const SellerOrder({
    required this.id,
    required this.qty,
    required this.amount,
    required this.status,
    required this.createdAt,
    required this.buyer,
    required this.patunganId,
    required this.name,
    required this.unit,
    required this.patunganStatus,
    required this.closesAt,
    required this.collectedQty,
    required this.targetQty,
    required this.rt,
  });

  final int id;
  final int qty;
  final int amount;

  /// `held` (dana ditahan) atau `refunded`.
  final String status;
  final DateTime createdAt;
  final String buyer;
  final String patunganId;
  final String name;
  final String unit;
  final PatunganStatus patunganStatus;
  final DateTime closesAt;
  final int collectedQty;
  final int targetQty;
  final String rt;
}
