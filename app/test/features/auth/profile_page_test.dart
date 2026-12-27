import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naura_mobile/core/widgets/skeleton.dart';
import 'package:naura_mobile/features/patungan/domain/participation.dart';

import '../../support/fakes.dart';

// Urutan tab di AppShell.
const pesanan = 0;
const dompet = 1;
const profil = 4;

Finder inProfile(Finder f) =>
    find.descendant(of: find.byKey(const ValueKey('tab-$profil')), matching: f);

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

MyParticipation order(int qty, int groupPrice, {String status = 'held'}) =>
    MyParticipation(
      id: qty,
      qty: qty,
      amount: qty * groupPrice,
      status: status,
      createdAt: testNow,
      patungan: makePatungan(groupPrice: groupPrice), // normal 17.500
    );

Harness withOrders(List<MyParticipation> orders) => Harness(
  patungan: FakePatunganRepository([makePatungan()])..orders = orders,
);

Future<void> openProfile(WidgetTester t) async {
  await t.tap(find.text('Profil').last);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('Profil menampilkan identitas, angka nyata, dan info RT', (
    t,
  ) async {
    await pumpNaura(
      t,
      withOrders([
        order(2, 15500), // hemat 4.000
        order(3, 14500), // hemat 9.000
        order(5, 10000, status: 'refunded'), // tidak dihitung
      ]),
    );
    await openProfile(t);

    expect(inProfile(find.text('Bu Sari')), findsOneWidget);
    expect(inProfile(find.text('+6281234567890')), findsOneWidget);
    expect(inProfile(find.text('B')), findsOneWidget, reason: 'avatar inisial');
    expect(inProfile(find.text('2')), findsOneWidget, reason: 'diikuti');
    expect(inProfile(find.text('Rp13.000')), findsOneWidget, reason: 'hemat');
    expect(inProfile(find.text('Rp200.000')), findsOneWidget, reason: 'saldo');
    expect(
      inProfile(find.text('RT 05 / RW 03, Kel. Tegallega')),
      findsOneWidget,
    );
    expect(inProfile(find.text('Posko RT 05')), findsOneWidget);
    expect(
      inProfile(find.text('Peran')),
      findsNothing,
      reason: 'warga tidak perlu label',
    );
  });

  testWidgets('belum pernah ikut patungan: nol yang jujur, bukan kosong', (
    t,
  ) async {
    await pumpNaura(t, Harness());
    await openProfile(t);
    expect(inProfile(find.text('0')), findsOneWidget);
    expect(inProfile(find.text('Rp0')), findsOneWidget);
  });

  testWidgets('memuat: kerangka, lalu angka setelah data tiba', (t) async {
    final gate = Completer<void>();
    final h = withOrders([order(2, 15500)]);
    h.patungan.ordersGate = gate;
    await pumpNaura(t, h);
    await t.tap(find.text('Profil').last);
    // Kerangka memuat berkilau tanpa henti: dari sini maju per bingkai, bukan pumpAndSettle.
    await t.pump(const Duration(milliseconds: 600));

    expect(inProfile(find.byType(SkeletonBox)), findsWidgets);
    expect(inProfile(find.text('Patungan diikuti')), findsNothing);

    gate.complete();
    await t.pump();
    await t.pumpAndSettle();
    expect(inProfile(find.byType(SkeletonBox)), findsNothing);
    expect(inProfile(find.text('Patungan diikuti')), findsOneWidget);
  });

  testWidgets('galat: pesan dan Coba lagi yang benar-benar memuat ulang', (
    t,
  ) async {
    final h = withOrders([order(2, 15500)]);
    h.patungan.ordersError = Exception('putus');
    await pumpNaura(t, h);
    await openProfile(t);

    expect(
      inProfile(find.textContaining('Angka belum bisa dimuat')),
      findsOneWidget,
    );

    h.patungan.ordersError = null;
    await t.tap(inProfile(find.text('Coba lagi')));
    await t.pumpAndSettle();
    expect(
      inProfile(find.textContaining('Angka belum bisa dimuat')),
      findsNothing,
    );
    expect(inProfile(find.text('Rp4.000')), findsOneWidget);
  });

  testWidgets(
    'kotak Patungan diikuti ke Pesanan, Saldo ke Dompet, Hemat tidak ke mana-mana',
    (t) async {
      await pumpNaura(t, withOrders([order(2, 15500)]));
      await openProfile(t);

      await t.tap(inProfile(find.text('Perkiraan hemat')));
      await t.pumpAndSettle();
      expect(drawn(t, profil), 1);

      await t.tap(inProfile(find.text('Saldo')));
      await t.pumpAndSettle();
      expect(drawn(t, dompet), 1);
      expect(drawn(t, profil), 0);

      await openProfile(t);
      await t.tap(inProfile(find.text('Patungan diikuti')));
      await t.pumpAndSettle();
      expect(drawn(t, pesanan), 1);
      expect(drawn(t, profil), 0);
    },
  );

  testWidgets(
    'Ubah nama dan RT: terisi, Simpan mati sampai ada perubahan, lalu kembali dengan nama baru',
    (t) async {
      final h = Harness();
      await pumpNaura(t, h);
      await openProfile(t);
      await t.tap(find.text('Ubah nama dan RT'));
      await t.pumpAndSettle();

      expect(find.text('Ubah profil'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Bu Sari'), findsOneWidget);
      FilledButton save() =>
          t.widget(find.widgetWithText(FilledButton, 'Simpan perubahan'));
      expect(save().onPressed, isNull, reason: 'belum ada yang berubah');

      await t.enterText(find.byType(TextField), 'Bu Sari Lestari');
      await t.pump();
      expect(save().onPressed, isNotNull);

      await t.enterText(find.byType(TextField), 'B');
      await t.pump();
      expect(save().onPressed, isNull, reason: 'nama terlalu pendek');

      await t.enterText(find.byType(TextField), 'Bu Sari Lestari');
      await t.pump();
      await t.tap(find.widgetWithText(FilledButton, 'Simpan perubahan'));
      await t.pumpAndSettle();

      expect(find.text('Ubah profil'), findsNothing);
      expect(inProfile(find.text('Bu Sari Lestari')), findsOneWidget);
      expect(find.text('Profil tersimpan.'), findsOneWidget);
    },
  );

  testWidgets('ganti RT memuat ulang daftar patungan', (t) async {
    final h = Harness();
    await pumpNaura(t, h);
    final before = h.patungan.listCalls;

    await openProfile(t);
    await t.tap(find.text('Ubah nama dan RT'));
    await t.pumpAndSettle();
    await t.tap(find.text('RT 04 / RW 03'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Simpan perubahan'));
    await t.pumpAndSettle();

    expect(
      inProfile(find.text('RT 04 / RW 03, Kel. Tegallega')),
      findsOneWidget,
    );
    // Riverpod menjeda tab yang tidak terlihat: daftar dimuat ulang saat Ibu kembali ke Patungan.
    await t.tap(find.text('Patungan').last);
    await t.pumpAndSettle();
    expect(h.patungan.listCalls, greaterThan(before));
  });

  testWidgets('tombol kembali menutup form tanpa menyimpan', (t) async {
    final h = Harness();
    await pumpNaura(t, h);
    await openProfile(t);
    await t.tap(find.text('Ubah nama dan RT'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Nama Lain');
    await t.tap(find.byTooltip('Kembali'));
    await t.pumpAndSettle();

    expect(find.text('Ubah profil'), findsNothing);
    expect(inProfile(find.text('Bu Sari')), findsOneWidget);
  });

  testWidgets('layar 320: angka Rupiah besar tidak meluber', (t) async {
    await pumpNaura(
      t,
      withOrders([order(900, 10000)]), // hemat Rp6.750.000
      size: const Size(320, 640),
    );
    await openProfile(t);
    expect(t.takeException(), isNull);
    expect(inProfile(find.text('Rp6.750.000')), findsOneWidget);
    final r = t.getRect(inProfile(find.text('Rp6.750.000')));
    expect(r.right, lessThanOrEqualTo(320));

    // Label boleh membungkus per kata, tidak boleh patah di tengah kata ("Patunga / n diikuti").
    final label = t.renderObject<RenderParagraph>(
      inProfile(find.text('Patungan diikuti')),
    );
    final word = label.getBoxesForSelection(
      const TextSelection(baseOffset: 0, extentOffset: 8),
    );
    expect(
      word.map((b) => b.top).toSet(),
      hasLength(1),
      reason: 'kata "Patungan" patah di tengah',
    );
  });
}
