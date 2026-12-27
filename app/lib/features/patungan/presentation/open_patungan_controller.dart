import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../penjual/domain/product.dart';
import '../data/api_open_patungan_repository.dart';
import '../domain/open_patungan.dart';

final openPatunganRepositoryProvider = Provider<OpenPatunganRepository>(
  (ref) => ApiOpenPatunganRepository(ref.watch(apiClientProvider)),
);

/// Barang yang bisa dipilih warga. Dimuat ulang setiap formulir dibuka (autoDispose), supaya barang
/// yang baru dinonaktifkan penjual tidak tertinggal.
final productCatalogProvider = FutureProvider.autoDispose<List<Product>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(openPatunganRepositoryProvider).products();
});
