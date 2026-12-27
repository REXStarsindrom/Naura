import 'dart:math';

/// Kunci unik per niat (ikut patungan, buka patungan, tambah barang): 32 karakter heksadesimal dari generator acak aman.
String newIdempotencyKey() {
  final r = Random.secure();
  return List.generate(
    16,
    (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}
