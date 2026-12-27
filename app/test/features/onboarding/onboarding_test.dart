import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';

const _cta = 'Lanjut';

Future<void> openOnboarding(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  bool settle = true,
}) => pumpNaura(
  tester,
  Harness(auth: FakeAuthRepository(), onboardingSeen: false),
  size: size,
  settle: settle,
);

Future<void> next(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(FilledButton, _cta));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('tiga halaman berurutan, tombol terakhir menuju login', (
    tester,
  ) async {
    await openOnboarding(tester);

    expect(find.text('Harga turun karena belinya bareng'), findsOneWidget);
    await next(tester);
    expect(find.text('Kuota penuh, baru jalan'), findsOneWidget);
    await next(tester);
    expect(find.text('Ambil di posko RT'), findsOneWidget);

    // Halaman terakhir: tombol berganti, Lewati tidak bisa diketuk lagi.
    expect(
      find.widgetWithText(FilledButton, 'Masuk dengan nomor HP'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<IgnorePointer>(
            find
                .ancestor(
                  of: find.text('Lewati'),
                  matching: find.byType(IgnorePointer),
                )
                .first,
          )
          .ignoring,
      isTrue,
    );

    await tester.tap(find.text('Masuk dengan nomor HP'));
    await tester.pumpAndSettle();
    expect(find.text('Masuk ke akun Ibu'), findsOneWidget);
  });

  testWidgets(
    'geser dengan jari pindah halaman dan indikator menyebut halaman aktif',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await openOnboarding(tester);
      expect(find.bySemanticsLabel('Halaman 1 dari 3'), findsOneWidget);

      await tester.drag(find.byType(PageView), const Offset(-250, 0));
      await tester.pumpAndSettle();

      expect(find.text('Kuota penuh, baru jalan'), findsOneWidget);
      expect(find.bySemanticsLabel('Halaman 2 dari 3'), findsOneWidget);
      semantics.dispose();
    },
  );

  testWidgets(
    'adegan harga: angka berhitung turun dari 15.500 ke 13.000 lalu selisih muncul',
    (tester) async {
      await openOnboarding(tester, settle: false);
      await tester.pump(); // frame pertama
      await tester.pump(const Duration(milliseconds: 400));

      // Awal animasi: belum ada selisih, harga masih tinggi.
      expect(find.text('Rp13.000'), findsNothing);
      expect(
        find.text('Hemat Rp2.500 per kg'),
        findsOneWidget,
      ); // ada di pohon tapi masih transparan
      final early = tester.widget<Opacity>(
        find
            .ancestor(
              of: find.text('Hemat Rp2.500 per kg'),
              matching: find.byType(Opacity),
            )
            .first,
      );
      expect(early.opacity, 0);

      await tester.pump(const Duration(milliseconds: 1000));
      final mid = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data)
          .whereType<String>()
          .where((s) => s.startsWith('Rp1'))
          .toList();
      expect(
        mid,
        contains(isNot('Rp13.000')),
        reason: 'harus masih di tengah hitungan: $mid',
      );

      await tester.pumpAndSettle();
      expect(find.text('Rp13.000'), findsOneWidget);
      final end = tester.widget<Opacity>(
        find
            .ancestor(
              of: find.text('Hemat Rp2.500 per kg'),
              matching: find.byType(Opacity),
            )
            .first,
      );
      expect(end.opacity, 1);
    },
  );

  testWidgets(
    'adegan kuota: terisi naik sampai 15, berhenti sebentar, lalu penuh di 25',
    (tester) async {
      await openOnboarding(tester);
      await tester.tap(find.widgetWithText(FilledButton, _cta));

      final seen = <int>[];
      for (var i = 0; i < 70; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        final ring = tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data)
            .whereType<String>()
            .where((d) => RegExp(r'^\d{1,2}$').hasMatch(d));
        if (ring.isNotEmpty) seen.add(int.parse(ring.first));
      }

      expect(seen, [...seen]..sort(), reason: 'angka tidak pernah turun');
      expect(
        seen.where((v) => v == 15).length,
        greaterThanOrEqualTo(3),
        reason: 'jeda di 15: $seen',
      );
      expect(seen.last, 25);
      expect(find.text('Kuota penuh'), findsOneWidget);
      expect(
        tester
            .widget<Opacity>(
              find
                  .ancestor(
                    of: find.text('Kuota penuh'),
                    matching: find.byType(Opacity),
                  )
                  .first,
            )
            .opacity,
        1,
      );
    },
  );

  testWidgets('kembali ke halaman 1 memutar ulang animasinya dari awal', (
    tester,
  ) async {
    await openOnboarding(tester);
    expect(find.text('Rp13.000'), findsOneWidget);

    await next(tester);
    await next(tester);
    await tester.drag(find.byType(PageView), const Offset(250, 0));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(250, 0));
    await tester.pump(const Duration(milliseconds: 700));

    expect(
      find.text('Rp13.000'),
      findsNothing,
      reason: 'animasi harus memulai ulang, bukan langsung selesai',
    );
    await tester.pumpAndSettle();
    expect(find.text('Rp13.000'), findsOneWidget);
  });

  group('animasi dimatikan di pengaturan HP', () {
    testWidgets('semua adegan langsung di keadaan akhir tanpa menunggu', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );

      await openOnboarding(tester, settle: false);
      await tester.pump();
      await tester.pump();

      expect(find.text('Rp13.000'), findsOneWidget);
      expect(find.text('Hemat Rp2.500 per kg'), findsOneWidget);
      await tester.pumpAndSettle();
      await next(tester);
      expect(find.text('25'), findsOneWidget);
      expect(find.text('Kuota penuh'), findsOneWidget);
    });
  });

  for (final c in [
    (name: 'layar kecil 320x568', size: const Size(320, 568), scale: 1.0),
    (name: 'layar 360x640 huruf 1.5x', size: const Size(360, 640), scale: 1.5),
    (name: 'layar 360x640 huruf 2x', size: const Size(360, 640), scale: 2.0),
    (name: 'layar besar 430x932', size: const Size(430, 932), scale: 1.0),
  ]) {
    testWidgets('tidak overflow di ${c.name}, semua halaman', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = c.scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await openOnboarding(tester, size: c.size);
      expect(tester.takeException(), isNull);
      await next(tester);
      expect(tester.takeException(), isNull);
      await next(tester);
      expect(tester.takeException(), isNull);
      // Tombol utama tetap terlihat dan bisa diketuk pada layar sekecil apa pun.
      final button = find.widgetWithText(FilledButton, 'Masuk dengan nomor HP');
      expect(tester.getRect(button).bottom, lessThanOrEqualTo(c.size.height));
      expect(tester.getRect(button).height, greaterThanOrEqualTo(48));
    });
  }
}
