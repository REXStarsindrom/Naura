import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naura_mobile/features/patungan/domain/patungan.dart';
import 'package:naura_mobile/features/patungan/presentation/widgets/patungan_card.dart';

import '../../support/fakes.dart';

/// Hanya di tab Patungan (indeks 2): pengalih Patungan/Katalog juga berlabel "Patungan", seperti navbar.
Finder inHome(Finder f) =>
    find.descendant(of: find.byKey(const ValueKey('tab-2')), matching: f);

List<Patungan> sample() => [
  makePatungan(id: 'beras-1', name: 'Beras', groupPrice: 15500), // hemat 2.000
  makePatungan(id: 'telur-1', name: 'Telur', groupPrice: 14500), // hemat 3.000
  makePatungan(
    id: 'gula-1',
    name: 'Gula Pasir',
    groupPrice: 16500, // hemat 1.000
    status: PatunganStatus.fulfilled,
    collected: 15,
    target: 15,
  ),
];

Harness harness([List<Patungan>? items]) =>
    Harness(patungan: FakePatunganRepository(items ?? sample()));

Future<void> openCatalog(WidgetTester t) async {
  await t.tap(inHome(find.text('Katalog')));
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'Katalog: barang, harga, hemat, dan yang sedang berjalan duluan',
    (t) async {
      await pumpNaura(t, harness());
      await openCatalog(t);

      expect(inHome(find.text('Cari barang atau toko')), findsOneWidget);
      expect(
        inHome(find.textContaining('Harga dari patungan di RT Ibu')),
        findsOneWidget,
      );
      expect(inHome(find.text('Hemat Rp2.000 per kg')), findsOneWidget);
      expect(inHome(find.text('Hemat Rp3.000 per kg')), findsOneWidget);

      final order = [
        for (final n in ['Beras', 'Telur', 'Gula Pasir'])
          t.getTopLeft(inHome(find.text(n))).dy,
      ];
      expect(
        order,
        orderedEquals([...order]..sort()),
        reason: 'yang terbuka dulu, yang penuh terakhir',
      );

      expect(
        inHome(
          find.text(
            'Belum ada patungan terbuka. Harga dari patungan terakhir.',
          ),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'pencarian memfilter sungguhan, tombol hapus mengembalikan semua',
    (t) async {
      await pumpNaura(t, harness());
      await openCatalog(t);

      await t.enterText(inHome(find.byType(TextField)), 'tel');
      await t.pumpAndSettle();
      expect(inHome(find.text('Telur')), findsOneWidget);
      expect(inHome(find.text('Beras')), findsNothing);
      expect(inHome(find.text('Gula Pasir')), findsNothing);

      await t.tap(find.byTooltip('Hapus pencarian'));
      await t.pumpAndSettle();
      expect(inHome(find.text('Beras')), findsOneWidget);
      expect(inHome(find.text('Telur')), findsOneWidget);
      expect(inHome(find.text('Gula Pasir')), findsOneWidget);
    },
  );

  testWidgets('tidak ada yang cocok: pesan, dan Hapus pencarian berfungsi', (
    t,
  ) async {
    await pumpNaura(t, harness());
    await openCatalog(t);

    await t.enterText(inHome(find.byType(TextField)), 'durian');
    await t.pumpAndSettle();
    expect(inHome(find.text('Barang tidak ditemukan')), findsOneWidget);
    expect(inHome(find.textContaining('"durian"')), findsOneWidget);

    await t.tap(inHome(find.widgetWithText(OutlinedButton, 'Hapus pencarian')));
    await t.pumpAndSettle();
    expect(inHome(find.text('Barang tidak ditemukan')), findsNothing);
    expect(inHome(find.text('Beras')), findsOneWidget);
  });

  testWidgets('mengetuk barang yang bisa diikuti membuka detail batch itu', (
    t,
  ) async {
    await pumpNaura(t, harness());
    await openCatalog(t);

    await t.tap(inHome(find.text('Telur')));
    await t.pumpAndSettle();
    expect(
      find.widgetWithText(FilledButton, 'Ikut patungan 2 kg'),
      findsOneWidget,
    );
    expect(find.text('Telur'), findsWidgets);
  });

  testWidgets('barang tanpa patungan terbuka tidak berpura-pura bisa dibuka', (
    t,
  ) async {
    await pumpNaura(t, harness());
    await openCatalog(t);

    await t.tap(inHome(find.text('Gula Pasir')));
    await t.pumpAndSettle();
    expect(
      find.widgetWithText(FilledButton, 'Ikut patungan 2 kg'),
      findsNothing,
    );
    expect(
      inHome(find.text('Cari barang atau toko')),
      findsOneWidget,
      reason: 'masih di Katalog',
    );
    // Tidak ada kontrol di baris yang tidak bisa dibuka; baris yang bisa dibuka punya satu.
    expect(
      find.ancestor(
        of: inHome(find.text('Gula Pasir')),
        matching: find.byType(InkWell),
      ),
      findsNothing,
    );
    expect(
      find.ancestor(
        of: inHome(find.text('Telur')),
        matching: find.byType(InkWell),
      ),
      findsOneWidget,
    );
  });

  testWidgets('pengalih kembali ke daftar Patungan', (t) async {
    await pumpNaura(t, harness());
    await openCatalog(t);
    await t.tap(inHome(find.text('Patungan')));
    await t.pumpAndSettle();
    expect(inHome(find.text('Cari barang atau toko')), findsNothing);
    expect(inHome(find.byType(PatunganCard)), findsWidgets);
  });

  testWidgets('belum ada patungan di RT: pesan khusus katalog', (t) async {
    await pumpNaura(t, harness(const []));
    await openCatalog(t);
    expect(inHome(find.text('Belum ada barang di RT Ibu')), findsOneWidget);
  });

  testWidgets('memuat: kerangka, lalu katalog setelah data tiba', (t) async {
    final gate = Completer<void>();
    final h = harness();
    h.patungan.listGate = gate;
    await pumpNaura(t, h, settle: false);
    for (var i = 0; i < 40 && find.text('Katalog').evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    // Biarkan transisi dari splash selesai: ketukan di tengah transisi tidak sampai ke tombol.
    await t.pump(const Duration(seconds: 1));
    await t.tap(inHome(find.text('Katalog')));
    await t.pump(const Duration(milliseconds: 300));
    expect(inHome(find.byType(PatunganCardSkeleton)), findsWidgets);
    expect(inHome(find.text('Cari barang atau toko')), findsNothing);

    gate.complete();
    await t.pump();
    await t.pumpAndSettle();
    expect(inHome(find.byType(PatunganCardSkeleton)), findsNothing);
    expect(inHome(find.text('Cari barang atau toko')), findsOneWidget);
  });

  testWidgets('galat: pesan dan Coba lagi memuat ulang katalog', (t) async {
    final h = harness();
    h.patungan.listError = Exception('putus');
    await pumpNaura(t, h);
    await openCatalog(t);
    expect(
      inHome(find.text('Tidak bisa terhubung ke server.')),
      findsOneWidget,
    );

    h.patungan.listError = null;
    await t.tap(inHome(find.text('Coba lagi')));
    await t.pumpAndSettle();
    expect(inHome(find.text('Beras')), findsOneWidget);
  });

  testWidgets('layar 320: kuota dan sisa waktu tidak menempel', (t) async {
    await pumpNaura(
      t,
      harness([
        makePatungan(id: 'b-1', name: 'Beras', collected: 15, target: 25),
      ]),
      size: const Size(320, 640),
    );
    await openCatalog(t);

    final kuota = t.getRect(inHome(find.text('15 dari 25 kg')));
    final waktu = t.getRect(inHome(find.textContaining('Tutup')));
    final satuBaris = (kuota.center.dy - waktu.center.dy).abs() < 4;
    // Kalau sebaris, harus ada jarak; kalau tidak muat, turun ke baris berikutnya.
    expect(satuBaris ? waktu.left - kuota.right : 99, greaterThanOrEqualTo(8));
  });

  testWidgets('layar 320: nama panjang tidak meluber', (t) async {
    await pumpNaura(
      t,
      harness([
        makePatungan(
          id: 'x-1',
          name: 'Minyak Goreng Kemasan Pouch Dua Liter Premium',
        ),
        makePatungan(
          id: 'x-2',
          name: 'Gula',
          status: PatunganStatus.fulfilled,
          collected: 15,
          target: 15,
        ),
      ]),
      size: const Size(320, 640),
    );
    await openCatalog(t);
    expect(t.takeException(), isNull);

    final row = t.getRect(inHome(find.textContaining('Minyak Goreng')));
    expect(row.right, lessThanOrEqualTo(320));
    final label = t.renderObject<RenderParagraph>(
      inHome(
        find.text('Belum ada patungan terbuka. Harga dari patungan terakhir.'),
      ),
    );
    expect(label.didExceedMaxLines, isFalse);
  });
}
