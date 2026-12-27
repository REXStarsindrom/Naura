import 'package:flutter_test/flutter_test.dart';
import 'package:naura_mobile/core/format/countdown.dart';

void main() {
  final now = DateTime.utc(2026, 12, 27, 3);

  String at(Duration d) => closesInLabel(now.add(d), now);

  test('dibulatkan ke bawah, tidak menjanjikan lebih lama dari sisa waktu', () {
    expect(at(const Duration(days: 2, hours: 23)), 'Tutup 2 hari lagi');
    expect(at(const Duration(hours: 47)), 'Tutup 1 hari lagi');
    expect(at(const Duration(hours: 5, minutes: 59)), 'Tutup 5 jam lagi');
    expect(at(const Duration(minutes: 12, seconds: 59)), 'Tutup 12 menit lagi');
    expect(at(const Duration(seconds: 30)), 'Tutup sebentar lagi');
  });

  test('tepat saat dan sesudah deadline sudah ditutup', () {
    expect(at(Duration.zero), 'Sudah ditutup');
    expect(at(const Duration(minutes: -5)), 'Sudah ditutup');
  });
}
