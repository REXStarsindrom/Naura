import 'package:flutter_test/flutter_test.dart';
import 'package:naura_mobile/features/auth/domain/phone.dart';

void main() {
  test('berbagai cara mengetik nomor jadi satu format', () {
    for (final input in [
      '0812-3456-7890',
      '812 3456 7890',
      '+62 812 3456 7890',
      '6281234567890',
      '081234567890',
    ]) {
      expect(normalizePhone(input), '+6281234567890', reason: input);
    }
  });

  test('nomor yang bukan seluler Indonesia ditolak', () {
    for (final input in [
      '',
      'abc',
      '12345',
      '0212345678',
      '+1 202 555 0100',
      '0812',
      '0812345678901234',
    ]) {
      expect(normalizePhone(input), isNull, reason: input);
    }
  });
}
