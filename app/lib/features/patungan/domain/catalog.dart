import 'patungan.dart';

/// Satu barang di Katalog. Semua batch yang namanya sama (mis. beberapa batch Beras) digabung jadi satu.
class CatalogEntry {
  const CatalogEntry({required this.shown, required this.joinable});

  /// Batch yang harganya ditampilkan: yang bisa diikuti kalau ada, kalau tidak batch pertama dari server.
  final Patungan shown;

  /// Batch yang bisa diikuti sekarang (terbuka, deadline belum lewat, belum penuh), atau null.
  final Patungan? joinable;

  String get name => shown.name;
}

/// Katalog dari patungan yang ada di RT. Tidak ada harga dari luar: hanya harga yang tercatat di patungan.
///
/// [query] mencocokkan nama barang atau nama penjual, tanpa membedakan huruf besar kecil.
/// Barang yang bisa diikuti sekarang diurutkan lebih dulu, lalu menurut abjad.
List<CatalogEntry> buildCatalog(
  List<Patungan> all,
  DateTime now, {
  String query = '',
}) {
  final groups = <String, List<Patungan>>{};
  for (final p in all) {
    groups.putIfAbsent(p.name.trim().toLowerCase(), () => []).add(p);
  }

  final q = query.trim().toLowerCase();
  final entries = <CatalogEntry>[];
  for (final group in groups.values) {
    if (q.isNotEmpty &&
        !group.any(
          (p) =>
              p.name.toLowerCase().contains(q) ||
              p.seller.toLowerCase().contains(q),
        )) {
      continue;
    }
    final joinable = group.where((p) => p.isOpenAt(now) && !p.isFull).toList()
      ..sort((a, b) => a.closesAt.compareTo(b.closesAt));
    entries.add(
      CatalogEntry(
        shown: joinable.isEmpty ? group.first : joinable.first,
        joinable: joinable.isEmpty ? null : joinable.first,
      ),
    );
  }

  entries.sort((a, b) {
    if ((a.joinable == null) != (b.joinable == null)) {
      return a.joinable == null ? 1 : -1;
    }
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
  return entries;
}
