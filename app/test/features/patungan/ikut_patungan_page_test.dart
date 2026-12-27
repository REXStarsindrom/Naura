import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naura_mobile/features/patungan/domain/patungan.dart';
import 'package:naura_mobile/features/patungan/domain/patungan_repository.dart';

import '../../support/fakes.dart';

Finder get joinButton => find.byType(FilledButton).last;

Future<void> openDetail(WidgetTester tester, String name) async {
  await tester.tap(find.text(name));
  await tester.pumpAndSettle();
}

Future<void> tapPlus(WidgetTester tester, [int times = 1]) async {
  for (var i = 0; i < times; i++) {
    await tester.tap(find.byTooltip('Tambah'));
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('jumlah berhenti di sisa kuota (gula 8 dari 15: maksimal 7 kg)', (
    tester,
  ) async {
    await pumpNaura(tester, Harness());
    await openDetail(tester, 'Gula Pasir');

    await tapPlus(tester, 12);

    expect(find.text('7 kg'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.add))
          .onPressed,
      isNull,
    );
  });

  testWidgets('total mengikuti jumlah', (tester) async {
    await pumpNaura(tester, Harness());
    await openDetail(tester, 'Gula Pasir');

    expect(find.text('Rp31.000'), findsOneWidget); // 2 x Rp15.500
    await tapPlus(tester);
    expect(find.text('Rp46.500'), findsOneWidget);
    await tester.tap(find.byTooltip('Kurangi'));
    await tester.pumpAndSettle();
    expect(find.text('Rp31.000'), findsOneWidget);
  });

  testWidgets('kuota penuh: tombol mati dan tidak ada pengatur jumlah', (
    tester,
  ) async {
    final h = Harness(
      patungan: FakePatunganRepository([
        makePatungan(collected: 15, target: 15),
      ]),
    );
    await pumpNaura(tester, h);
    await openDetail(tester, 'Gula Pasir');

    expect(find.byTooltip('Tambah'), findsNothing);
    expect(tester.widget<FilledButton>(joinButton).onPressed, isNull);
    expect(
      find.descendant(of: joinButton, matching: find.text('Kuota penuh')),
      findsOneWidget,
    );
  });

  testWidgets('lewat deadline: ditutup walau kuota belum penuh', (
    tester,
  ) async {
    final h = Harness(
      patungan: FakePatunganRepository([
        makePatungan(closesIn: const Duration(minutes: -1)),
      ]),
    );
    await pumpNaura(tester, h);
    await openDetail(tester, 'Gula Pasir');

    expect(tester.widget<FilledButton>(joinButton).onPressed, isNull);
    expect(find.text('Patungan sudah ditutup'), findsOneWidget);
    expect(find.byTooltip('Tambah'), findsNothing);
  });

  testWidgets('id yang tidak ada: pesan jelas dan jalan kembali', (
    tester,
  ) async {
    await pumpNaura(tester, Harness());
    GoRouter.of(tester.element(find.byType(Scaffold).first))
        .push('/patungan/tidak-ada');
    await tester.pumpAndSettle();

    expect(find.text('Patungan tidak ditemukan.'), findsOneWidget);
    await tester.tap(find.text('Lihat semua patungan'));
    await tester.pumpAndSettle();
    expect(find.text('Gula Pasir'), findsOneWidget);
  });

  testWidgets(
    'ketukan kedua saat permintaan masih berjalan tidak mengirim lagi',
    (tester) async {
      final h = Harness();
      h.patungan.gate = Completer<void>();
      await pumpNaura(tester, h);
      await openDetail(tester, 'Gula Pasir');

      await tester.tap(joinButton);
      await tester.pump(); // layar digambar ulang: tombol memuat
      expect(h.patungan.joins.length, 1);
      expect(
        tester.widget<FilledButton>(joinButton).onPressed,
        isNull,
        reason: 'tombol mati selama memuat',
      );

      await tester.tap(joinButton, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 100));
      expect(h.patungan.joins.length, 1);

      h.patungan.gate!.complete();
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(h.patungan.joins.length, 1);
    },
  );

  testWidgets(
    'berhasil: kuota dan saldo berubah, kembali ke daftar dengan angka baru',
    (tester) async {
      final h = Harness();
      await pumpNaura(tester, h);
      await openDetail(tester, 'Gula Pasir');

      await tester.tap(joinButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Berhasil ikut patungan'), findsOneWidget);
      expect(find.textContaining('2 kg Gula Pasir, Rp31.000'), findsOneWidget);

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(find.text('10 dari 15 kg'), findsOneWidget);
      expect(h.patungan.joins.single.qty, 2);
      expect(find.text('Rp169.000'), findsOneWidget); // saldo 200.000 - 31.000
    },
  );

  testWidgets(
    'gagal jaringan lalu coba lagi memakai kunci yang sama, mengubah jumlah memakai kunci baru',
    (tester) async {
      final h = Harness();
      h.patungan.failures.add(TimeoutException('putus'));
      await pumpNaura(tester, h);
      await openDetail(tester, 'Gula Pasir');

      await tester.tap(joinButton);
      await tester.pumpAndSettle();
      expect(find.text('Gagal terhubung. Coba lagi.'), findsOneWidget);

      await tester.tap(joinButton);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(h.patungan.joins.length, 2);
      expect(
        h.patungan.joins[1].key,
        h.patungan.joins[0].key,
        reason: 'percobaan ulang harus idempoten',
      );

      // Niat baru (jumlah berbeda) = kunci baru.
      await openDetail(tester, 'Gula Pasir');
      await tapPlus(tester);
      await tester.tap(joinButton);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(h.patungan.joins.length, 3);
      expect(h.patungan.joins[2].key, isNot(h.patungan.joins[0].key));
      expect(h.patungan.joins[2].key, hasLength(32));
    },
  );

  testWidgets(
    'kuota habis diserobot orang lain: pesan sisa dan layar menampilkan angka terbaru',
    (tester) async {
      final h = Harness();
      await pumpNaura(tester, h);
      await openDetail(tester, 'Gula Pasir');

      // Saat Ibu menimbang, tetangga mengambil 4 kg.
      h.patungan.items = [makePatungan(collected: 12)];
      h.patungan.failures.add(const QuotaExceededException(3));
      await tester.tap(joinButton);
      await tester.pumpAndSettle();

      expect(
        find.text('Kuota tinggal 3 kg. Atur ulang jumlahnya.'),
        findsOneWidget,
      );
      expect(find.text('12 dari 15 kg terkumpul'), findsOneWidget);
      expect(find.text('2 kg'), findsOneWidget);
      await tapPlus(tester, 5);
      expect(find.text('3 kg'), findsOneWidget, reason: 'sisa sekarang 3');
    },
  );

  testWidgets('patungan ditutup saat Ibu menimbang', (tester) async {
    final h = Harness();
    await pumpNaura(tester, h);
    await openDetail(tester, 'Gula Pasir');

    h.patungan.items = [
      makePatungan(status: PatunganStatus.fulfilled, collected: 15),
    ];
    h.patungan.failures.add(const PatunganClosedException());
    await tester.tap(joinButton);
    await tester.pumpAndSettle();

    expect(find.text('Patungan ini sudah ditutup.'), findsOneWidget);
    expect(tester.widget<FilledButton>(joinButton).onPressed, isNull);
  });

  testWidgets('saldo kurang: pesan dengan selisih dan jalan pintas ke dompet', (
    tester,
  ) async {
    final h = Harness(wallet: FakeWalletRepository(balance: 10000));
    await pumpNaura(tester, h);
    await openDetail(tester, 'Gula Pasir');

    // Sudah terlihat sebelum mencoba.
    expect(find.text('Saldo dompet Rp10.000'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Isi saldo'), findsOneWidget);

    h.patungan.failures.add(
      const InsufficientBalanceException(balance: 10000, needed: 31000),
    );
    await tester.tap(joinButton);
    await tester.pumpAndSettle();
    expect(find.text('Saldo kurang Rp21.000.'), findsOneWidget);

    await tester.tap(find.text('Isi saldo').last);
    await tester.pumpAndSettle();
    expect(find.text('Saldo NAURA'), findsOneWidget);
  });

  testWidgets(
    'snackbar dari layar sebelumnya tidak ikut ke detail dan menutupi tombol',
    (tester) async {
      await pumpNaura(tester, Harness());
      ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first))
          .showSnackBar(
            const SnackBar(
              content: Text('Saldo bertambah Rp20.000.'),
              duration: Duration(seconds: 30),
            ),
          );
      await tester.pump();
      expect(find.text('Saldo bertambah Rp20.000.'), findsOneWidget);

      await openDetail(tester, 'Gula Pasir');

      expect(find.text('Saldo bertambah Rp20.000.'), findsNothing);
    },
  );

  testWidgets('pindah tab membersihkan snackbar', (tester) async {
    await pumpNaura(tester, Harness());
    ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first))
        .showSnackBar(
          const SnackBar(
            content: Text('Pesan lama'),
            duration: Duration(seconds: 30),
          ),
        );
    await tester.pump();
    expect(find.text('Pesan lama'), findsOneWidget);

    await tester.tap(find.text('Dompet'));
    await tester.pumpAndSettle();

    expect(find.text('Pesan lama'), findsNothing);
  });
}
