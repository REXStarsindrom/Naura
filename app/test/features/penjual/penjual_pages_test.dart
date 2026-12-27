import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naura_mobile/core/media/image_picker_service.dart';
import 'package:naura_mobile/core/network/api_client.dart';
import 'package:naura_mobile/core/network/field_errors.dart';
import 'package:naura_mobile/core/widgets/skeleton.dart';
import 'package:naura_mobile/features/patungan/domain/patungan.dart';
import 'package:naura_mobile/features/penjual/domain/product.dart';

import '../../support/fakes.dart';
import '../../support/penjual_fakes.dart';

const tabProfil = 4;

Finder inProfile(Finder f) => find.descendant(
  of: find.byKey(const ValueKey('tab-$tabProfil')),
  matching: f,
);

Harness penjual({List<SellerOrder>? orders, List<Product>? products}) {
  final h = harnessFor(penjualUser());
  h.penjual.seller.items = products ?? [];
  h.penjual.seller.orderRows = orders ?? [];
  return h;
}

Future<void> openFromProfile(WidgetTester t, String label) async {
  await t.tap(find.text('Profil').last);
  await t.pumpAndSettle();
  final f = inProfile(find.text(label));
  await t.scrollUntilVisible(
    f,
    200,
    scrollable: inProfile(find.byType(Scrollable)).first,
  );
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Finder get fields => find.byType(TextField);

/// Mengisi form barang: nama, satuan, harga normal, harga patungan.
Future<void> fill(
  WidgetTester t, {
  String name = 'Gula Pasir',
  String unit = 'kg',
  String normal = '18000',
  String group = '16000',
}) async {
  await t.enterText(fields.at(0), name);
  await t.enterText(fields.at(1), unit);
  await t.enterText(fields.at(2), normal);
  await t.enterText(fields.at(3), group);
  await t.pump();
}

Future<void> tapVisible(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Finder get simpan => find.widgetWithText(FilledButton, 'Simpan barang');

/// Judul AppBar, bukan teks bebas: Profil juga punya tombol "Barang saya", jadi `find.text` tetap
/// ketemu walau daftarnya sudah tertutup.
Finder get diDaftarBarang => find.widgetWithText(AppBar, 'Barang saya');

void main() {
  group('pintu di Profil', () {
    testWidgets('penjual melihat Barang saya dan Pesanan masuk', (t) async {
      await pumpNaura(t, penjual());
      await t.tap(find.text('Profil').last);
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        inProfile(find.text('Pesanan masuk')),
        200,
        scrollable: inProfile(find.byType(Scrollable)).first,
      );
      expect(inProfile(find.text('Barang saya')), findsOneWidget);
      expect(inProfile(find.text('Pesanan masuk')), findsOneWidget);
    });

    testWidgets('warga tidak melihatnya', (t) async {
      await pumpNaura(t, Harness());
      await t.tap(find.text('Profil').last);
      await t.pumpAndSettle();
      expect(inProfile(find.text('Barang saya')), findsNothing);
      expect(inProfile(find.text('Pesanan masuk')), findsNothing);
    });
  });

  group('Barang saya', () {
    testWidgets(
      'daftar: harga, status aktif, dan barang nonaktif tampil jujur',
      (t) async {
        final h = penjual(
          products: [
            makeProduct(id: 1, name: 'Beras Pandan Wangi'),
            makeProduct(id: 2, name: 'Telur Ayam', active: false),
          ],
        );
        await pumpNaura(t, h);
        await openFromProfile(t, 'Barang saya');

        expect(find.text('Beras Pandan Wangi'), findsOneWidget);
        expect(find.text('Normal Rp20.000 per kg'), findsNWidgets(2));
        expect(find.text('Patungan Rp17.000 per kg'), findsNWidgets(2));
        expect(find.text('Aktif, bisa dipilih warga'), findsOneWidget);
        expect(find.text('Nonaktif, disembunyikan dari warga'), findsOneWidget);
      },
    );

    testWidgets('kosong: pesan dan tombol Tambah barang yang membuka form', (
      t,
    ) async {
      await pumpNaura(t, penjual());
      await openFromProfile(t, 'Barang saya');
      expect(find.text('Belum ada barang'), findsOneWidget);

      await t.tap(find.widgetWithText(OutlinedButton, 'Tambah barang'));
      await t.pumpAndSettle();
      expect(simpan, findsOneWidget);
    });

    testWidgets('memuat: kerangka, lalu daftar', (t) async {
      final h = penjual(products: [makeProduct()]);
      final gate = Completer<void>();
      h.penjual.seller.listGate = gate;
      await pumpNaura(t, h);
      await t.tap(find.text('Profil').last);
      await t.pump(const Duration(milliseconds: 600));
      await t.scrollUntilVisible(
        inProfile(find.text('Barang saya')),
        200,
        scrollable: inProfile(find.byType(Scrollable)).first,
      );
      await t.tap(inProfile(find.text('Barang saya')));
      await t.pump(const Duration(milliseconds: 600));
      expect(find.byType(Shimmer), findsWidgets);
      expect(find.text('Beras Pandan Wangi'), findsNothing);

      gate.complete();
      await t.pumpAndSettle();
      expect(find.byType(Shimmer), findsNothing);
      expect(find.text('Beras Pandan Wangi'), findsOneWidget);
    });

    testWidgets('galat: Coba lagi memuat ulang', (t) async {
      final h = penjual(products: [makeProduct()]);
      h.penjual.seller.listError = Exception('putus');
      await pumpNaura(t, h);
      await openFromProfile(t, 'Barang saya');
      expect(find.text('Tidak bisa terhubung ke server.'), findsOneWidget);

      h.penjual.seller.listError = null;
      await t.tap(find.text('Coba lagi'));
      await t.pumpAndSettle();
      expect(find.text('Beras Pandan Wangi'), findsOneWidget);
    });

    testWidgets('sakelar menonaktifkan barang lewat server', (t) async {
      final h = penjual(products: [makeProduct(id: 5)]);
      await pumpNaura(t, h);
      await openFromProfile(t, 'Barang saya');

      await t.tap(find.byType(SwitchListTile));
      await t.pumpAndSettle();
      expect(h.penjual.seller.activeCalls, [(id: 5, active: false)]);
      expect(find.text('Nonaktif, disembunyikan dari warga'), findsOneWidget);
    });

    testWidgets('sakelar gagal: pesan, dan status tidak berubah', (t) async {
      final h = penjual(products: [makeProduct(id: 5)]);
      h.penjual.seller.writeError = Exception('putus');
      await pumpNaura(t, h);
      await openFromProfile(t, 'Barang saya');

      await t.tap(find.byType(SwitchListTile));
      await t.pumpAndSettle();
      expect(
        find.text('Status barang belum berubah. Coba lagi.'),
        findsOneWidget,
      );
      expect(find.text('Aktif, bisa dipilih warga'), findsOneWidget);
    });
  });

  group('form barang', () {
    Future<Harness> openNew(WidgetTester t, {Harness? h}) async {
      final harness = h ?? penjual();
      await pumpNaura(t, harness);
      await openFromProfile(t, 'Barang saya');
      await tapVisible(t, find.text('Tambah barang'));
      return harness;
    }

    testWidgets('menyimpan kolom kosong: galat di tiap kolom, tidak terkirim', (
      t,
    ) async {
      final h = await openNew(t);
      await tapVisible(t, simpan);

      expect(find.text('Nama barang 2 sampai 60 huruf.'), findsOneWidget);
      expect(
        find.text('Isi satuan, paling panjang 12 huruf. Contoh: kg.'),
        findsOneWidget,
      );
      expect(
        find.text('Harga normal antara Rp1 dan Rp1.000.000.'),
        findsOneWidget,
      );
      expect(h.penjual.seller.created, isEmpty);
    });

    testWidgets('harga patungan tidak boleh sama atau di atas harga normal', (
      t,
    ) async {
      final h = await openNew(t);
      await fill(t, normal: '16000', group: '16000');
      await tapVisible(t, simpan);
      expect(
        find.text('Harga patungan harus lebih rendah dari harga normal.'),
        findsOneWidget,
      );
      expect(h.penjual.seller.created, isEmpty);
    });

    testWidgets('isian benar: tersimpan, kembali ke daftar, barang di atas', (
      t,
    ) async {
      final h = await openNew(
        t,
        h: penjual(products: [makeProduct(id: 1, name: 'Beras Pandan Wangi')]),
      );
      await fill(t);
      await tapVisible(t, simpan);

      final c = h.penjual.seller.created.single;
      expect(
        (c.name, c.unit, c.normalPrice, c.groupPrice, c.active),
        ('Gula Pasir', 'kg', 18000, 16000, true),
      );
      expect(find.text('Barang tersimpan.'), findsOneWidget);
      expect(diDaftarBarang, findsOneWidget, reason: 'kembali ke daftar');
      final baru = t.getTopLeft(find.text('Gula Pasir')).dy;
      final lama = t.getTopLeft(find.text('Beras Pandan Wangi')).dy;
      expect(baru, lessThan(lama), reason: 'yang terbaru di atas');
    });

    testWidgets(
      'galat 422 dari server tampil di bawah kolomnya, hilang saat diketik',
      (t) async {
        final h = await openNew(t);
        h.penjual.seller.writeError = FieldErrors.from(
          const ApiException(422, {
            'errors': {
              'name': ['Nama barang sudah ada.'],
            },
          }),
        );
        await fill(t);
        await tapVisible(t, simpan);
        expect(find.text('Nama barang sudah ada.'), findsOneWidget);
        expect(simpan, findsOneWidget, reason: 'tetap di form');

        await t.enterText(fields.at(0), 'Gula Pasir Halus');
        await t.pump();
        expect(find.text('Nama barang sudah ada.'), findsNothing);
      },
    );

    testWidgets('403 dan galat jaringan: pesan masing-masing, form tetap', (
      t,
    ) async {
      final h = await openNew(t);
      await fill(t);

      h.penjual.seller.writeError = const ApiException(403, {});
      await tapVisible(t, simpan);
      expect(
        find.text('Akun ini tidak bisa mengelola barang penjual.'),
        findsOneWidget,
      );

      // Snackbar diantre satu per satu: tunggu yang pertama hilang sebelum memeriksa yang kedua.
      await t.pump(const Duration(seconds: 6));
      await t.pumpAndSettle();
      h.penjual.seller.writeError = Exception('putus');
      await tapVisible(t, simpan);
      expect(
        find.text('Belum tersimpan. Periksa sinyal lalu coba lagi.'),
        findsOneWidget,
      );
      expect(simpan, findsOneWidget);
    });

    testWidgets('selagi menyimpan: tombol mati, hanya satu kali terkirim', (
      t,
    ) async {
      final h = await openNew(t);
      final gate = Completer<void>();
      h.penjual.seller.writeGate = gate;
      await fill(t);
      await t.ensureVisible(simpan);
      await t.pumpAndSettle();
      await t.tap(simpan);
      await t.pump(); // tanpa pumpAndSettle: indikator menyimpan berputar selama gerbang tertutup
      expect(t.widget<FilledButton>(simpan).onPressed, isNull);
      await t.tap(simpan, warnIfMissed: false);
      await t.pump();
      expect(h.penjual.seller.created.length, 1);

      gate.complete();
      await t.pumpAndSettle();
      expect(h.penjual.seller.created.length, 1);
    });

    testWidgets(
      'kembali selagi menyimpan: hasilnya tetap dikabarkan, daftar tidak ikut tertutup',
      (t) async {
        final h = await openNew(t);
        final gate = Completer<void>();
        h.penjual.seller.writeGate = gate;
        await fill(t);
        await t.ensureVisible(simpan);
        await t.pumpAndSettle();
        await t.tap(simpan);
        await t.pump();
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(find.text('Belum ada barang'), findsOneWidget);

        gate.complete();
        await t.pumpAndSettle();
        expect(diDaftarBarang, findsOneWidget, reason: 'tetap di daftar');
        expect(find.byType(SwitchListTile), findsOneWidget);
        expect(find.text('Barang tersimpan.'), findsOneWidget);
      },
    );

    testWidgets(
      'coba lagi memakai kunci yang sama, isian yang diubah memakai kunci baru',
      (t) async {
        final h = await openNew(t);
        h.penjual.seller.writeError = Exception('putus');
        await fill(t);
        await tapVisible(t, simpan);
        // Kursor pindah tanpa mengubah isi: niatnya tetap sama.
        t.widget<TextField>(fields.at(0)).controller!.selection =
            const TextSelection.collapsed(offset: 0);
        await tapVisible(t, simpan);
        await t.enterText(fields.at(3), '15000');
        await tapVisible(t, simpan);

        final [pertama, ulang, hargaBaru] = h.penjual.seller.keys;
        expect(ulang, pertama);
        expect(hargaBaru, isNot(pertama));
      },
    );

    testWidgets('kembali selagi menyimpan lalu gagal: tetap dikabarkan', (
      t,
    ) async {
      final h = await openNew(t);
      final gate = Completer<void>();
      h.penjual.seller.writeGate = gate;
      h.penjual.seller.writeError = Exception('putus');
      await fill(t);
      await t.ensureVisible(simpan);
      await t.pumpAndSettle();
      await t.tap(simpan);
      await t.pump();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();

      gate.complete();
      await t.pumpAndSettle();
      expect(
        find.text('Belum tersimpan. Periksa sinyal lalu coba lagi.'),
        findsOneWidget,
      );
    });

    testWidgets('foto: dipilih dari galeri, ikut terunggah saat disimpan', (
      t,
    ) async {
      final handle = t.ensureSemantics();
      final h = await openNew(t);
      expect(find.text('Pilih foto'), findsOneWidget);

      await t.tap(find.text('Pilih foto'));
      await t.pumpAndSettle();
      await t.tap(find.text('Pilih dari galeri'));
      await t.pumpAndSettle();
      expect(h.penjual.picker.calls, [PhotoSource.gallery]);
      expect(find.text('Ganti foto'), findsOneWidget);
      expect(find.bySemanticsLabel('Foto baru sudah dipilih'), findsOneWidget);

      await fill(t);
      await tapVisible(t, simpan);
      expect(h.penjual.seller.uploads.single.photo.name, 'foto.jpg');
      handle.dispose();
    });

    testWidgets('pemilih dibatalkan atau gagal: tidak ada foto, pesan jujur', (
      t,
    ) async {
      final h = await openNew(t);
      h.penjual.picker.result = null;
      await t.tap(find.text('Pilih foto'));
      await t.pumpAndSettle();
      await t.tap(find.text('Ambil dengan kamera'));
      await t.pumpAndSettle();
      expect(
        find.text('Pilih foto'),
        findsOneWidget,
        reason: 'batal: tidak berubah',
      );

      h.penjual.picker.error = Exception('izin ditolak');
      await t.tap(find.text('Pilih foto'));
      await t.pumpAndSettle();
      await t.tap(find.text('Pilih dari galeri'));
      await t.pumpAndSettle();
      expect(
        find.textContaining('Kamera atau galeri tidak bisa dibuka'),
        findsOneWidget,
      );
    });

    testWidgets('foto gagal terunggah: barang tersimpan sekali, pesan jelas', (
      t,
    ) async {
      final h = await openNew(t);
      h.penjual.seller.photoError = Exception('putus');
      await t.tap(find.text('Pilih foto'));
      await t.pumpAndSettle();
      await t.tap(find.text('Pilih dari galeri'));
      await t.pumpAndSettle();
      await fill(t);
      await tapVisible(t, simpan);

      expect(h.penjual.seller.created.length, 1);
      expect(find.textContaining('fotonya belum terunggah'), findsOneWidget);
      expect(diDaftarBarang, findsOneWidget);
    });

    testWidgets('ubah barang: terisi, Simpan mati sampai ada perubahan', (
      t,
    ) async {
      final h = penjual(products: [makeProduct(id: 3)]);
      await pumpNaura(t, h);
      await openFromProfile(t, 'Barang saya');
      await t.tap(find.text('Beras Pandan Wangi'));
      await t.pumpAndSettle();

      expect(find.text('Ubah barang'), findsOneWidget);
      expect(
        find.widgetWithText(TextField, 'Beras Pandan Wangi'),
        findsOneWidget,
      );
      final simpanUbah = find.widgetWithText(FilledButton, 'Simpan perubahan');
      expect(t.widget<FilledButton>(simpanUbah).onPressed, isNull);

      await t.enterText(fields.at(3), '16500');
      await t.pump();
      expect(t.widget<FilledButton>(simpanUbah).onPressed, isNotNull);
      await tapVisible(t, simpanUbah);
      expect(h.penjual.seller.updated.single.id, 3);
      expect(h.penjual.seller.updated.single.input.groupPrice, 16500);
      expect(find.text('Patungan Rp16.500 per kg'), findsOneWidget);
    });

    testWidgets('layar 320 dan teks 2x: tidak meluber, Simpan terjangkau', (
      t,
    ) async {
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpNaura(t, penjual(), size: const Size(320, 640));
      await openFromProfile(t, 'Barang saya');
      await t.tap(find.widgetWithText(OutlinedButton, 'Tambah barang'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);

      await t.scrollUntilVisible(
        simpan,
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await t.pumpAndSettle();
      expect(t.getRect(simpan).right, lessThanOrEqualTo(320));
      expect(t.getSize(simpan).height, greaterThanOrEqualTo(44));
      expect(t.takeException(), isNull);
    });
  });

  group('Pesanan masuk', () {
    testWidgets('tiap pesanan: pembeli, nilai, dan status yang jujur', (
      t,
    ) async {
      final h = penjual(
        orders: [
          makeSellerOrder(id: 1, buyer: 'Bu Sari'),
          makeSellerOrder(
            id: 2,
            buyer: 'Bu Dewi',
            patunganStatus: PatunganStatus.fulfilled,
            collected: 15,
          ),
          makeSellerOrder(id: 3, buyer: 'Bu Lina', status: 'refunded'),
        ],
      );
      await pumpNaura(t, h);
      await openFromProfile(t, 'Pesanan masuk');

      expect(find.text('Bu Sari, RT 05 / RW 03'), findsOneWidget);
      expect(find.text('Menunggu kuota penuh'), findsOneWidget);
      expect(find.text('Kuota penuh, siapkan barangnya'), findsOneWidget);
      expect(find.text('Dibatalkan, dana warga dikembalikan'), findsOneWidget);
      expect(find.textContaining('Rp51.000'), findsWidgets);
    });

    testWidgets('kosong dan galat', (t) async {
      final h = penjual();
      h.penjual.seller.ordersError = Exception('putus');
      await pumpNaura(t, h);
      await openFromProfile(t, 'Pesanan masuk');
      expect(find.text('Tidak bisa terhubung ke server.'), findsOneWidget);

      h.penjual.seller.ordersError = null;
      await t.tap(find.text('Coba lagi'));
      await t.pumpAndSettle();
      expect(find.text('Belum ada pesanan masuk'), findsOneWidget);
    });
  });
}
