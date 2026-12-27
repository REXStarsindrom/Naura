import 'package:flutter_test/flutter_test.dart';
import 'package:naura_mobile/features/patungan/domain/participation.dart';
import 'package:naura_mobile/features/patungan/domain/participation_stats.dart';

import '../../support/fakes.dart';

MyParticipation order({
  required int qty,
  required int groupPrice,
  String status = 'held',
}) => MyParticipation(
  id: 1,
  qty: qty,
  amount: qty * groupPrice,
  status: status,
  createdAt: testNow,
  patungan: makePatungan(groupPrice: groupPrice), // harga normal tetap 17.500
);

void main() {
  test('daftar kosong: nol, bukan error', () {
    final s = ParticipationStats.from(const []);
    expect((s.joined, s.savings), (0, 0));
  });

  test('hemat = jumlah dikali selisih harga normal dan patungan, dijumlah semua pesanan', () {
    final s = ParticipationStats.from([
      order(qty: 2, groupPrice: 15500), // 2 x 2.000
      order(qty: 3, groupPrice: 14500), // 3 x 3.000
    ]);
    expect(s.joined, 2);
    expect(s.savings, 4000 + 9000);
  });

  test('pesanan yang dananya dikembalikan tidak dihitung', () {
    final s = ParticipationStats.from([
      order(qty: 2, groupPrice: 15500),
      order(qty: 5, groupPrice: 10000, status: 'refunded'),
    ]);
    expect((s.joined, s.savings), (1, 4000));
  });

  test('harga patungan di atas harga normal tidak membuat hemat negatif', () {
    final s = ParticipationStats.from([order(qty: 4, groupPrice: 18000)]);
    expect((s.joined, s.savings), (1, 0));
  });
}
