import 'package:flutter_test/flutter_test.dart';
import 'package:naura_mobile/features/patungan/domain/catalog.dart';
import 'package:naura_mobile/features/patungan/domain/patungan.dart';

import '../../support/fakes.dart';

void main() {
  test('daftar kosong: katalog kosong', () {
    expect(buildCatalog(const [], testNow), isEmpty);
  });

  test('batch dengan nama sama digabung jadi satu barang', () {
    final entries = buildCatalog([
      makePatungan(id: 'beras-1', name: 'Beras'),
      makePatungan(id: 'beras-2', name: 'beras '), // huruf dan spasi beda
      makePatungan(id: 'gula-1', name: 'Gula Pasir'),
    ], testNow);
    expect(entries.map((e) => e.name.trim().toLowerCase()), [
      'beras',
      'gula pasir',
    ]);
  });

  test('yang diikuti: batch terbuka dengan deadline paling dekat, bukan yang penuh atau kedaluwarsa', () {
    final e = buildCatalog([
      makePatungan(
        id: 'penuh',
        name: 'Beras',
        collected: 25,
        target: 25,
        closesIn: const Duration(hours: 1),
      ),
      makePatungan(
        id: 'lewat',
        name: 'Beras',
        closesIn: const Duration(hours: -2),
      ),
      makePatungan(
        id: 'jauh',
        name: 'Beras',
        closesIn: const Duration(days: 3),
      ),
      makePatungan(
        id: 'dekat',
        name: 'Beras',
        closesIn: const Duration(days: 1),
      ),
    ], testNow).single;
    expect(e.joinable?.id, 'dekat');
    expect(e.shown.id, 'dekat');
  });

  test('tanpa batch yang bisa diikuti: tetap tampil dengan harga terakhir, joinable null', () {
    final e = buildCatalog([
      makePatungan(
        id: 'beras-1',
        name: 'Beras',
        status: PatunganStatus.fulfilled,
        collected: 25,
        target: 25,
        groupPrice: 13000,
      ),
    ], testNow).single;
    expect(e.joinable, isNull);
    expect(e.shown.groupPrice, 13000);
  });

  test('urutan: yang bisa diikuti dulu, lalu abjad', () {
    final names = buildCatalog([
      makePatungan(
        id: 'a',
        name: 'Telur',
        status: PatunganStatus.fulfilled,
        collected: 15,
        target: 15,
      ),
      makePatungan(id: 'b', name: 'Minyak Goreng'),
      makePatungan(id: 'c', name: 'Beras'),
      makePatungan(
        id: 'd',
        name: 'Gula Pasir',
        status: PatunganStatus.fulfilled,
        collected: 15,
        target: 15,
      ),
    ], testNow).map((e) => e.name);
    expect(names, ['Beras', 'Minyak Goreng', 'Gula Pasir', 'Telur']);
  });

  test(
    'pencarian memfilter nama dan penjual, tanpa membedakan huruf besar kecil',
    () {
      final all = [
        makePatungan(id: 'a', name: 'Beras'),
        makePatungan(id: 'b', name: 'Telur'),
        makePatungan(id: 'c', name: 'Minyak Goreng'),
      ];
      expect(buildCatalog(all, testNow, query: 'tel').map((e) => e.name), [
        'Telur',
      ]);
      expect(
        buildCatalog(all, testNow, query: '  GORENG ').map((e) => e.name),
        ['Minyak Goreng'],
      );
      // makePatungan memakai penjual 'Toko Grosir Berkah' untuk semuanya
      expect(buildCatalog(all, testNow, query: 'grosir'), hasLength(3));
      expect(buildCatalog(all, testNow, query: 'durian'), isEmpty);
      expect(
        buildCatalog(all, testNow, query: '   '),
        hasLength(3),
        reason: 'spasi saja = tanpa filter',
      );
    },
  );
}
