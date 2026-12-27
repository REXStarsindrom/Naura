import '../../penjual/domain/product.dart';
import 'patungan.dart';

class OpenPatunganInput {
  const OpenPatunganInput({
    required this.productId,
    required this.targetQty,
    required this.groupPrice,
    required this.closesAt,
  });

  final int productId;
  final int targetQty;
  final int groupPrice;
  final DateTime closesAt;
}

/// Aturan yang sama dengan server (`OpenPatunganRequest`). Server tetap yang menentukan.
abstract final class OpenPatunganRules {
  static const targetMin = 2;
  static const targetMax = 500;
  static const closesMinHours = 1;
  static const closesMaxDays = 14;

  /// Kunci kolom sama dengan JSON server. Kosong = valid.
  static Map<String, String> validate({
    required Product? product,
    required int? targetQty,
    required int? groupPrice,
    required DateTime closesAt,
    required DateTime now,
  }) {
    final errors = <String, String>{};
    if (product == null) errors['product_id'] = 'Pilih barangnya dulu.';
    if (targetQty == null || targetQty < targetMin || targetQty > targetMax) {
      errors['target_qty'] = 'Target $targetMin sampai $targetMax.';
    }
    if (groupPrice == null || groupPrice < 1) {
      errors['group_price'] = 'Isi harga patungan.';
    } else if (groupPrice > ProductRules.maxPrice) {
      errors['group_price'] = 'Harga paling tinggi Rp1.000.000.';
    } else if (product != null && groupPrice >= product.normalPrice) {
      errors['group_price'] =
          'Harga patungan harus lebih rendah dari harga normal.';
    }
    if (closesAt.isBefore(now.add(const Duration(hours: closesMinHours))) ||
        closesAt.isAfter(now.add(const Duration(days: closesMaxDays)))) {
      errors['closes_at'] =
          'Penutupan paling cepat $closesMinHours jam dan paling lambat $closesMaxDays hari dari sekarang.';
    }
    return errors;
  }
}

abstract interface class OpenPatunganRepository {
  /// Barang aktif dari semua penjual.
  Future<List<Product>> products();

  /// Membuka patungan di RT pengguna. Melempar `FieldErrors` bila server menolak isian (422).
  /// [idempotencyKey] yang sama mengembalikan patungan yang sama, jadi aman dicoba lagi.
  Future<Patungan> open(
    OpenPatunganInput input, {
    required String idempotencyKey,
  });
}
