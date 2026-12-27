import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naura_mobile/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';

/// Alur Ibu dari awal sampai ikut patungan, di HP sungguhan, melawan server Laravel yang hidup:
///
///   cd server && php artisan serve --port=8123      (OTP_FIXED_CODE=123456, data seeder ada)
///   cd server && php artisan demo:batch open beras --quota=5    (batch baru 0 dari 5, tiap kali sebelum tes)
///   adb reverse tcp:8123 tcp:8123
///   cd app && flutter drive --driver=test_driver/integration_test.dart \
///     --target=integration_test/app_test.dart -d ID_HP --dart-define=API_URL=http://127.0.0.1:8123
///
/// Mengubah data server (membuat pengguna, mengikuti patungan) dan menghapus data app di HP.
/// Tidak bergantung pada kuota seed: tes selalu memakai batch Beras "0 dari 5" yang baru dibuka.
// Urutan tab di AppShell. Ubah di sini kalau urutannya berubah.
const tabPesanan = 0;
const tabDompet = 1;
const tabPatungan = 2;
const tabProfil = 4;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  /// pumpAndSettle berhenti saat tidak ada frame, padahal jawaban jaringan belum tiba: tunggu temuannya.
  Future<void> waitFor(WidgetTester t, Finder f, {int seconds = 15}) async {
    final end = DateTime.now().add(Duration(seconds: seconds));
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 100));
      if (f.evaluate().isNotEmpty) {
        await t.pumpAndSettle(
          const Duration(milliseconds: 100),
          EnginePhase.sendSemanticsUpdate,
          const Duration(seconds: 10),
        );
        return;
      }
    }
    fail('tidak muncul dalam ${seconds}s: $f');
  }

  /// Opacity yang benar-benar tergambar untuk tab ke-i. Menangkap tab lama yang menempel di atas tab baru,
  /// yang tidak terlihat kalau tes hanya mencari teks di pohon widget.
  double drawn(WidgetTester t, int i) => t
      .widget<FadeTransition>(
        find
            .descendant(
              of: find.byKey(ValueKey('tab-$i')),
              matching: find.byType(FadeTransition),
            )
            .first,
      )
      .opacity
      .value;

  Future<void> shot(String name) async {
    await binding.takeScreenshot(name);
  }

  testWidgets(
    'Ibu baru: onboarding, login, profil, isi saldo, ikut patungan, lihat pesanan',
    (t) async {
      await (await SharedPreferences.getInstance()).clear();
      await const FlutterSecureStorage().deleteAll();

      app.main();
      await binding.convertFlutterSurfaceToImage();
      await waitFor(t, find.text('Harga turun karena belinya bareng'));

      // Onboarding: tiga halaman bergerak.
      await t.pump(const Duration(milliseconds: 1800));
      await shot('01_onboarding_harga');
      await t.tap(find.widgetWithText(FilledButton, 'Lanjut'));
      await waitFor(t, find.text('Kuota penuh, baru jalan'));
      await t.pump(const Duration(milliseconds: 900));
      await shot('02_onboarding_kuota_mengisi');
      await t.pump(const Duration(seconds: 3));
      await t.tap(find.widgetWithText(FilledButton, 'Lanjut'));
      await waitFor(t, find.text('Ambil di posko RT'));
      await t.pump(const Duration(milliseconds: 2500));
      await shot('03_onboarding_rute');
      await t.tap(find.widgetWithText(FilledButton, 'Masuk dengan nomor HP'));

      // Login dengan nomor baru (server membuat akun otomatis).
      await waitFor(t, find.text('Kirim kode verifikasi'));
      final phone = '812${Random().nextInt(90000000) + 10000000}';
      await t.enterText(find.byType(TextField), phone);
      await shot('04_login');
      await t.tap(find.text('Kirim kode verifikasi'));
      await waitFor(t, find.text('Masukkan kode'));
      await t.enterText(find.byType(TextField), '123456');

      // Akun baru: nama dan RT.
      await waitFor(t, find.text('Satu langkah lagi'));
      await t.enterText(find.byType(TextField), 'Bu Uji');
      await t.tap(find.text('RT 05 / RW 03'));
      await t.pumpAndSettle();
      await shot('05_profil_awal');
      await t.tap(
        find.widgetWithText(FilledButton, 'Simpan dan lihat patungan'),
      );

      // Beranda: daftar dari server.
      await waitFor(t, find.text('Halo, Bu Uji'));
      // Daftarnya lazy dan batch terbuka diurutkan dulu: gulir sampai batch baru terbangun.
      // Batch 0 dari 5 yang belum terpakai bisa lebih dari satu (tiap demo:batch open menambah satu): pakai yang pertama.
      final batch = find.text('0 dari 5 kg').first;
      await t.scrollUntilVisible(
        batch,
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('tab-$tabPatungan')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await t.pump(const Duration(milliseconds: 900));
      await shot('06_beranda');

      // Dompet: isi saldo simulasi.
      await t.tap(find.text('Dompet').last);
      await waitFor(t, find.text('Isi saldo (simulasi)'));
      await t.tap(find.widgetWithText(FilledButton, 'Isi saldo (simulasi)'));
      await t.pumpAndSettle();
      await shot('07_isi_saldo');
      final choice = find
          .textContaining('+ Rp')
          .last; // nominal terbesar cukup untuk Beras 2 kg
      await t.tap(choice);
      await waitFor(t, find.textContaining('Saldo bertambah'));
      await shot('08_dompet_terisi');

      // Ikut patungan Beras 2 kg.
      await t.tap(find.text('Patungan').last);
      await t.pumpAndSettle();
      expect(drawn(t, tabPatungan), 1);
      expect(
        drawn(t, tabDompet),
        0,
        reason: 'Dompet menempel di atas Patungan',
      );
      await t.tap(batch);
      await waitFor(t, find.text('Ikut patungan'));
      await t.pumpAndSettle();
      await shot('09_detail');
      final join = find.widgetWithText(FilledButton, 'Ikut patungan 2 kg');
      expect(join, findsOneWidget);
      await t.tap(join);
      await waitFor(t, find.text('Berhasil ikut patungan'));
      await t.pump(const Duration(milliseconds: 700));
      await shot('10_berhasil');

      // Dialog menutup sendiri. Header Beranda sudah tergulir keluar (tidak lagi di pohon widget),
      // jadi tunggu dialognya hilang lalu pastikan kuota di daftar ikut berubah.
      for (
        var i = 0;
        i < 80 && find.text('Berhasil ikut patungan').evaluate().isNotEmpty;
        i++
      ) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(
        find.text('Berhasil ikut patungan'),
        findsNothing,
        reason: 'dialog tidak menutup sendiri',
      );
      await waitFor(t, find.text('2 dari 5 kg'));

      // Pesanan menampilkan yang baru dibeli.
      await t.tap(find.text('Pesanan').last);
      await waitFor(t, find.text('Menunggu kuota penuh'));
      expect(drawn(t, tabPesanan), 1);
      expect(
        drawn(t, tabPatungan),
        0,
        reason: 'Patungan menempel di atas Pesanan',
      );
      await shot('11_pesanan');
      expect(find.text('Beras'), findsWidgets);

      // Profil: angka dari data nyata (1 patungan, 2 kg x selisih Rp2.500, saldo 100.000 - 26.000).
      Finder inProfil(Finder f) => find.descendant(
        of: find.byKey(const ValueKey('tab-$tabProfil')),
        matching: f,
      );
      await t.tap(find.text('Profil').last);
      await waitFor(t, find.text('Patungan diikuti'));
      expect(drawn(t, tabProfil), 1);
      expect(
        drawn(t, tabPesanan),
        0,
        reason: 'Pesanan menempel di atas Profil',
      );
      expect(inProfil(find.text('1')), findsOneWidget, reason: 'diikuti');
      expect(inProfil(find.text('Rp5.000')), findsOneWidget, reason: 'hemat');
      expect(inProfil(find.text('Rp74.000')), findsOneWidget, reason: 'saldo');
      await shot('12_profil');

      // Ubah nama: form harus menutup sendiri dan kembali ke Profil (bukan terjebak di form).
      await t.tap(find.text('Ubah nama dan RT'));
      await waitFor(t, find.text('Ubah profil'));
      await t.enterText(find.byType(TextField), 'Bu Uji Dua');
      await t.pump();
      await shot('13_ubah_profil');
      await t.tap(find.widgetWithText(FilledButton, 'Simpan perubahan'));
      await waitFor(t, find.text('Profil tersimpan.'));
      expect(find.text('Ubah profil'), findsNothing, reason: 'form terjebak');
      expect(inProfil(find.text('Bu Uji Dua')), findsOneWidget);
      expect(drawn(t, tabProfil), 1);
      await shot('14_profil_diubah');
    },
  );
}
