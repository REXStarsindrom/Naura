import 'package:flutter_test/flutter_test.dart';
import 'package:naura_mobile/core/format/rupiah.dart';

void main() {
  test('formatRupiah memakai titik ribuan tanpa spasi', () {
    expect(formatRupiah(26000), 'Rp26.000');
    expect(formatRupiah(325000), 'Rp325.000');
    expect(formatRupiah(0), 'Rp0');
  });
}
