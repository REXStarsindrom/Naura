import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naura_mobile/core/format/tanggal.dart';
import 'package:naura_mobile/core/network/api_client.dart';
import 'package:naura_mobile/core/network/field_errors.dart';
import 'package:naura_mobile/core/widgets/skeleton.dart';
import 'package:naura_mobile/features/patungan/presentation/pages/buka_patungan_page.dart';
import 'package:naura_mobile/features/patungan/presentation/pages/ikut_patungan_page.dart';
import 'package:naura_mobile/features/penjual/domain/product.dart';

import '../../support/fakes.dart';
import '../../support/penjual_fakes.dart';

final beras = makeProduct(id: 1); // normal 20.000, disarankan 17.000
final telur = makeProduct(
  id: 2,
  name: 'Telur Ayam',
  unit: 'butir',
  normal: 2500,
  group: 2200,
);

Harness warga({List<Product>? catalog}) {
  final h = Harness();
  h.penjual.open.catalog = catalog ?? [beras, telur];
  return h;
}

/// Tombol di Beranda. Dibatasi ke tab Beranda karena judul dan tombol form memakai kata yang sama.
Finder get pintu => find.descendant(
  of: find.byKey(const ValueKey('tab-2')),
  matching: find.text('Buka patungan'),
);

Finder get kirim => find.widgetWithText(FilledButton, 'Buka patungan');
Finder get target => find.byType(TextField).at(0);
Finder get harga => find.byType(TextField).at(1);

Future<void> tapVisible(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<Harness> openForm(WidgetTester t, [Harness? harness]) async {
  final h = harness ?? warga();
  await pumpNaura(t, h);
  await t.tap(pintu);
  await t.pumpAndSettle();
  return h;
}

Future<void> isi(WidgetTester t, {String jumlah = '20'}) async {
  await tapVisible(t, find.text('Beras Pandan Wangi'));
  await t.enterText(target, jumlah);
  await t.pump();
}

/// Mengetuk kirim selagi server belum menjawab. Tanpa pumpAndSettle: indikatornya berputar terus.
Future<Completer<void>> kirimTertahan(WidgetTester t, Harness h) async {
  final gate = Completer<void>();
  h.penjual.open.openGate = gate;
  await t.ensureVisible(kirim);
  await t.pumpAndSettle();
  await t.tap(kirim);
  await t.pump();
  return gate;
}

void main() {
  group('pintu di Beranda', () {
    testWidgets('warga yang punya RT melihat tombolnya', (t) async {
      await openForm(t);
      expect(find.byType(BukaPatunganPage), findsOneWidget);
    });

    testWidgets('penjual tidak: server menolak peran itu', (t) async {
      await pumpNaura(t, harnessFor(penjualUser()));
      expect(pintu, findsNothing);
    });
  });

  group('daftar barang', () {
    testWidgets('memuat: kerangka, lalu pilihan barang', (t) async {
      final h = warga();
      final gate = h.penjual.open.catalogGate = Completer<void>();
      await pumpNaura(t, h);
      await t.tap(pintu);
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      expect(find.byType(Shimmer), findsOneWidget);

      gate.complete();
      await t.pumpAndSettle();
      expect(find.byType(Shimmer), findsNothing);
      expect(find.text('Telur Ayam'), findsOneWidget);
    });

    testWidgets('kosong: pesan, tanpa form yang tidak bisa diisi', (t) async {
      await openForm(t, warga(catalog: []));
      expect(find.text('Belum ada barang untuk dipatungankan'), findsOneWidget);
      expect(kirim, findsNothing);
    });

    testWidgets('galat: Coba lagi memuat ulang', (t) async {
      final h = warga()..penjual.open.catalogError = Exception('putus');
      await openForm(t, h);
      expect(find.text('Tidak bisa terhubung ke server.'), findsOneWidget);

      h.penjual.open.catalogError = null;
      await t.tap(find.text('Coba lagi'));
      await t.pumpAndSettle();
      expect(find.text('Beras Pandan Wangi'), findsOneWidget);
    });
  });

  group('isian', () {
    testWidgets('kosong: galat di tiap kolom, tidak ada yang terkirim', (
      t,
    ) async {
      final h = await openForm(t);
      expect(find.text('Pilih barangnya dulu.'), findsNothing);
      await tapVisible(t, kirim);

      expect(find.text('Pilih barangnya dulu.'), findsOneWidget);
      expect(find.text('Target 2 sampai 500.'), findsOneWidget);
      expect(find.text('Isi harga patungan.'), findsOneWidget);
      expect(h.penjual.open.opened, isEmpty);
    });

    testWidgets('memilih barang mengisi harga saran dan satuannya', (t) async {
      await openForm(t);
      String isiHarga() => t.widget<TextField>(harga).controller!.text;

      await tapVisible(t, find.text('Beras Pandan Wangi'));
      expect(isiHarga(), '17000');
      expect(find.text('Target jumlah (kg)'), findsOneWidget);

      await tapVisible(t, find.text('Telur Ayam'));
      expect(isiHarga(), '2200', reason: 'harga barang lama tidak tertinggal');
      expect(find.text('Target jumlah (butir)'), findsOneWidget);
    });

    testWidgets('harga sama dengan harga normal ditolak', (t) async {
      final h = await openForm(t);
      await isi(t);
      await t.enterText(harga, '20000');
      await tapVisible(t, kirim);
      expect(
        find.text('Harga patungan harus lebih rendah dari harga normal.'),
        findsOneWidget,
      );
      expect(h.penjual.open.opened, isEmpty);
    });

    for (final (jumlah, sah) in [
      ('1', false),
      ('2', true),
      ('500', true),
      ('501', false),
    ]) {
      testWidgets('target $jumlah ${sah ? 'diterima' : 'ditolak'}', (t) async {
        final h = await openForm(t);
        await isi(t, jumlah: jumlah);
        await tapVisible(t, kirim);
        expect(h.penjual.open.opened.length, sah ? 1 : 0);
      });
    }
  });

  group('mengirim', () {
    testWidgets('isian benar: terkirim persis, kembali, dan ada di Beranda', (
      t,
    ) async {
      final h = await openForm(t);
      await isi(t);
      await t.enterText(harga, '16500');
      await tapVisible(t, find.text('1 hari'));
      final tutup = testNow.add(const Duration(days: 1));
      expect(find.text('Tutup ${formatTanggal(tutup)}.'), findsOneWidget);
      await tapVisible(t, kirim);

      final i = h.penjual.open.opened.single;
      expect(
        (i.productId, i.targetQty, i.groupPrice, i.closesAt),
        (1, 20, 16500, tutup),
      );
      expect(find.byType(BukaPatunganPage), findsNothing);
      expect(
        find.text(
          'Patungan Beras Pandan Wangi dibuka. Tetangga di RT Ibu sudah bisa ikut.',
        ),
        findsOneWidget,
      );
      expect(find.text('Beras Pandan Wangi'), findsOneWidget);
    });

    testWidgets('selagi mengirim: tombol mati, hanya satu kali terkirim', (
      t,
    ) async {
      final h = await openForm(t);
      await isi(t);
      final gate = await kirimTertahan(t, h);
      expect(t.widget<FilledButton>(kirim).onPressed, isNull);
      await t.tap(kirim, warnIfMissed: false);
      await t.pump();

      gate.complete();
      await t.pumpAndSettle();
      expect(h.penjual.open.opened.length, 1);
    });

    testWidgets(
      'barang keburu dinonaktifkan (422): pesan server, hilang saat ganti barang',
      (t) async {
        final h = await openForm(t);
        const pesan = 'Barang ini sudah tidak tersedia. Pilih barang lain.';
        h.penjual.open.openError = FieldErrors.from(
          const ApiException(422, {
            'errors': {
              'product_id': [pesan],
            },
          }),
        );
        await isi(t);
        await tapVisible(t, kirim);
        expect(find.byType(BukaPatunganPage), findsOneWidget);
        expect(find.text(pesan), findsOneWidget);

        await tapVisible(t, find.text('Telur Ayam'));
        expect(find.text(pesan), findsNothing);
      },
    );

    for (final (nama, galat, pesan) in [
      (
        '403',
        const ApiException(403, {}) as Object,
        'Akun Ibu belum bisa membuka patungan. Pastikan RT sudah dipilih di Profil.',
      ),
      (
        '429',
        const ApiException(429, {}),
        'Terlalu sering mencoba. Tunggu sebentar.',
      ),
      (
        'jaringan putus',
        Exception('putus'),
        'Patungan belum terbuka. Periksa sinyal lalu coba lagi.',
      ),
    ]) {
      testWidgets('$nama: pesannya sendiri, isian tidak hilang', (t) async {
        final h = await openForm(t);
        h.penjual.open.openError = galat;
        await isi(t);
        await tapVisible(t, kirim);
        expect(find.text(pesan), findsOneWidget);
        expect(t.widget<TextField>(target).controller!.text, '20');
        expect(t.widget<FilledButton>(kirim).onPressed, isNotNull);
      });
    }
  });

  testWidgets(
    'coba lagi memakai kunci yang sama, isian yang diubah memakai kunci baru',
    (t) async {
      final h = await openForm(t);
      h.penjual.open.openError = Exception('putus');
      await isi(t);
      await tapVisible(t, kirim);
      // Kursor pindah tanpa mengubah isi: niatnya tetap sama.
      t.widget<TextField>(target).controller!.selection =
          const TextSelection.collapsed(offset: 0);
      await tapVisible(t, kirim);
      await tapVisible(t, find.text('1 hari'));
      await tapVisible(t, kirim);
      await t.enterText(target, '30');
      await tapVisible(t, kirim);

      final [pertama, ulang, lamaBaru, targetBaru] = h.penjual.open.keys;
      expect(ulang, pertama);
      expect({pertama, lamaBaru, targetBaru}.length, 3);
    },
  );

  group('kembali selagi mengirim', () {
    testWidgets(
      'berhasil: dikabarkan, dan halaman yang dibuka tidak tertutup',
      (t) async {
        final h = await openForm(t);
        await isi(t);
        final gate = await kirimTertahan(t, h);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        await tapVisible(t, find.text('Gula Pasir'));
        expect(find.byType(IkutPatunganPage), findsOneWidget);

        gate.complete();
        await t.pumpAndSettle();
        expect(find.byType(IkutPatunganPage), findsOneWidget);
        expect(
          find.textContaining('Beras Pandan Wangi dibuka'),
          findsOneWidget,
        );

        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(
          find.text('Beras Pandan Wangi'),
          findsOneWidget,
          reason: 'daftar Beranda dimuat ulang',
        );
      },
    );

    for (final (nama, galat, pesan) in [
      (
        'jaringan putus',
        Exception('putus') as Object,
        'Patungan belum terbuka. Periksa sinyal lalu coba lagi.',
      ),
      (
        'isian ditolak',
        const FieldErrors({'group_price': 'x'}),
        'Patungan belum terbuka. Isi ulang formulirnya.',
      ),
    ]) {
      testWidgets('$nama: tetap dikabarkan', (t) async {
        final h = await openForm(t);
        h.penjual.open.openError = galat;
        await isi(t);
        final gate = await kirimTertahan(t, h);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        gate.complete();
        await t.pumpAndSettle();
        expect(find.text(pesan), findsOneWidget);
      });
    }
  });

  testWidgets('layar 320 dan teks 2x: tidak meluber, tombol terjangkau', (
    t,
  ) async {
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpNaura(t, warga(), size: const Size(320, 640));
    await tapVisible(t, pintu);
    await t.scrollUntilVisible(
      kirim,
      200,
      scrollable: find
          .descendant(
            of: find.byType(BukaPatunganPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(t.getRect(kirim).right, lessThanOrEqualTo(320));
    expect(t.getSize(kirim).height, greaterThanOrEqualTo(44));
  });
}
