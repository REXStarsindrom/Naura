import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naura_mobile/core/network/api_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fakes.dart';

Future<void> enterPhoneAndSend(WidgetTester tester, String phone) async {
  await tester.enterText(find.byType(TextField), phone);
  await tester.tap(find.text('Kirim kode verifikasi'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'pemasangan baru: onboarding dulu, Lewati membawa ke login dan tidak muncul lagi',
    (tester) async {
      final h = Harness(auth: FakeAuthRepository(), onboardingSeen: false);
      await pumpNaura(tester, h);

      expect(find.text('Harga turun karena belinya bareng'), findsOneWidget);
      expect(find.text('Masuk ke akun Ibu'), findsNothing);

      await tester.tap(find.text('Lewati'));
      await tester.pumpAndSettle();

      expect(find.text('Masuk ke akun Ibu'), findsOneWidget);
      expect(
        (await SharedPreferences.getInstance()).getBool('onboarding_seen'),
        isTrue,
      );
    },
  );

  testWidgets('sudah pernah melihat onboarding: langsung login', (
    tester,
  ) async {
    await pumpNaura(tester, Harness(auth: FakeAuthRepository()));

    expect(find.text('Masuk ke akun Ibu'), findsOneWidget);
    expect(find.text('Harga turun karena belinya bareng'), findsNothing);
  });

  testWidgets('nomor tidak valid ditolak di layar, tanpa menghubungi server', (
    tester,
  ) async {
    final auth = FakeAuthRepository();
    await pumpNaura(tester, Harness(auth: auth));

    await enterPhoneAndSend(tester, '12345');

    expect(find.textContaining('Nomor HP tidak valid'), findsOneWidget);
    expect(auth.requested, isEmpty);
  });

  testWidgets(
    'perjalanan akun baru: login, kode, profil, lalu daftar patungan RT-nya',
    (tester) async {
      final auth = FakeAuthRepository();
      final h = Harness(auth: auth);
      await pumpNaura(tester, h);

      await enterPhoneAndSend(tester, '0812-3456-7890');
      expect(auth.requested, ['+6281234567890']);
      expect(find.text('Masukkan kode'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '123456');
      await tester.pumpAndSettle();

      // Akun baru belum punya nama dan RT.
      expect(find.text('Satu langkah lagi'), findsOneWidget);
      expect(h.tokens.token, 'tok-123');
      final save = find.widgetWithText(
        FilledButton,
        'Simpan dan lihat patungan',
      );
      expect(tester.widget<FilledButton>(save).onPressed, isNull);

      await tester.enterText(find.byType(TextField), 'Bu Sari');
      final nameFocus = tester
          .widget<EditableText>(find.byType(EditableText))
          .focusNode;
      expect(nameFocus.hasFocus, isTrue);
      await tester.tap(find.text('RT 05 / RW 03'));
      await tester.pumpAndSettle();
      expect(
        nameFocus.hasFocus,
        isFalse,
        reason: 'keyboard menutupi tombol Simpan di HP',
      );
      expect(tester.widget<FilledButton>(save).onPressed, isNotNull);

      await tester.tap(save);
      await tester.pumpAndSettle();

      expect(find.text('Halo, Bu Sari'), findsOneWidget);
      expect(find.text('Gula Pasir'), findsOneWidget);
    },
  );

  testWidgets('kode salah: pesan muncul, tetap di halaman kode, tidak masuk', (
    tester,
  ) async {
    final h = Harness(auth: FakeAuthRepository());
    await pumpNaura(tester, h);
    await enterPhoneAndSend(tester, '812 3456 7890');

    await tester.enterText(find.byType(TextField), '000000');
    await tester.pumpAndSettle();

    expect(find.text('Kode salah. Periksa lagi.'), findsOneWidget);
    expect(find.text('Masukkan kode'), findsOneWidget);
    expect(h.tokens.token, isNull);
    // Kotak dikosongkan supaya bisa langsung mengetik ulang.
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
  });

  testWidgets('kirim ulang kode baru bisa setelah hitung mundur 30 detik', (
    tester,
  ) async {
    final auth = FakeAuthRepository();
    await pumpNaura(tester, Harness(auth: auth));
    await enterPhoneAndSend(tester, '812 3456 7890');

    final resend = find.widgetWithText(
      TextButton,
      'Kirim ulang kode dalam 30 detik',
    );
    expect(tester.widget<TextButton>(resend).onPressed, isNull);

    await tester.pump(const Duration(seconds: 31));
    final ready = find.widgetWithText(TextButton, 'Kirim ulang kode');
    expect(tester.widget<TextButton>(ready).onPressed, isNotNull);

    await tester.tap(ready);
    await tester.pumpAndSettle();
    expect(auth.requested.length, 2);
    expect(find.text('Kode baru sudah dikirim.'), findsOneWidget);
  });

  testWidgets('pengguna lama dengan token tersimpan langsung ke beranda', (
    tester,
  ) async {
    final auth = FakeAuthRepository(meUser: completeUser());
    await pumpNaura(
      tester,
      Harness(auth: auth, tokens: MemoryTokenStore('tok-lama')),
    );

    expect(find.text('Halo, Bu Sari'), findsOneWidget);
    expect(find.text('Masuk ke akun Ibu'), findsNothing);
    expect(auth.requested, isEmpty);
  });

  testWidgets(
    'token ditolak server saat dibuka: kembali ke login dan token dibuang',
    (tester) async {
      final auth = FakeAuthRepository(
        meError: const ApiException(401, {'message': 'Unauthenticated.'}),
      );
      final tokens = MemoryTokenStore('tok-kedaluwarsa');
      await pumpNaura(tester, Harness(auth: auth, tokens: tokens));

      expect(find.text('Masuk ke akun Ibu'), findsOneWidget);
      expect(tokens.token, isNull);
    },
  );

  testWidgets(
    'offline saat dibuka: tidak dikeluarkan, ada Coba lagi, berhasil setelah sinyal kembali',
    (tester) async {
      final auth = FakeAuthRepository(meError: TimeoutException('offline'));
      final tokens = MemoryTokenStore('tok-valid');
      await pumpNaura(tester, Harness(auth: auth, tokens: tokens));

      expect(find.text('Tidak bisa terhubung ke server.'), findsOneWidget);
      expect(tokens.token, 'tok-valid');

      auth
        ..meError = null
        ..meUser = completeUser();
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();

      expect(find.text('Halo, Bu Sari'), findsOneWidget);
    },
  );

  testWidgets(
    'keluar dari profil: konfirmasi, token dicabut, kembali ke login',
    (tester) async {
      final auth = FakeAuthRepository(meUser: completeUser());
      final tokens = MemoryTokenStore('tok-valid');
      await pumpNaura(tester, Harness(auth: auth, tokens: tokens));

      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      expect(find.text('+6281234567890'), findsOneWidget);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Keluar'));
      await tester.pumpAndSettle();
      expect(find.text('Keluar dari NAURA?'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'Keluar'));
      await tester.pumpAndSettle();

      expect(find.text('Masuk ke akun Ibu'), findsOneWidget);
      expect(tokens.token, isNull);
      expect(auth.loggedOut, isTrue);
    },
  );

  testWidgets('membatalkan keluar tidak mengubah apa pun', (tester) async {
    final tokens = MemoryTokenStore('tok-valid');
    await pumpNaura(tester, Harness(tokens: tokens));

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Keluar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    expect(tokens.token, 'tok-valid');
    expect(find.text('Profil'), findsWidgets);
  });
}
