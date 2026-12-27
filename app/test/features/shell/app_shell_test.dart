import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';

// Urutan tab di AppShell.
const pesanan = 0;
const dompet = 1;
const patungan = 2;
const asisten = 3;

/// Opacity yang benar-benar tergambar untuk tab ke-[i] (bukan sekadar targetnya).
double drawnOpacity(WidgetTester tester, int i) {
  final fade = find.descendant(
    of: find.byKey(ValueKey('tab-$i')),
    matching: find.byType(FadeTransition),
  );
  return tester.widget<FadeTransition>(fade.first).opacity.value;
}

void main() {
  testWidgets('lima tab berurutan, Patungan tepat di tengah layar', (
    tester,
  ) async {
    await pumpNaura(tester, Harness());

    final xs = [
      for (final l in ['Pesanan', 'Dompet', 'Patungan', 'Asisten', 'Profil'])
        tester.getCenter(find.text(l).last).dx,
    ];
    expect(xs, orderedEquals([...xs]..sort()), reason: 'urutan tab');
    expect(xs[2], closeTo(390 / 2, 0.5), reason: 'Patungan di tengah');
    expect(drawnOpacity(tester, patungan), 1, reason: 'mulai di Patungan');
  });

  testWidgets(
    'pindah ke tab yang lebih kiri: tab asal benar-benar hilang dari layar',
    (tester) async {
      await pumpNaura(tester, Harness());

      await tester.tap(find.text('Dompet').last);
      await tester.pumpAndSettle();
      expect(drawnOpacity(tester, dompet), 1);
      expect(drawnOpacity(tester, patungan), 0);

      // Dompet tergambar di bawah Patungan: kalau fade-out-nya membeku, ia menutupi beranda.
      await tester.tap(find.text('Patungan').last);
      await tester.pumpAndSettle();
      expect(drawnOpacity(tester, patungan), 1);
      expect(
        drawnOpacity(tester, dompet),
        0,
        reason: 'Dompet masih tergambar di atas Patungan',
      );

      await tester.tap(find.text('Pesanan').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Patungan').last);
      await tester.pumpAndSettle();
      expect(
        drawnOpacity(tester, pesanan),
        0,
        reason: 'Pesanan masih tergambar di atas Patungan',
      );
    },
  );

  testWidgets(
    'tab yang tidak aktif tidak menggerakkan animasinya (ticker mati)',
    (tester) async {
      await pumpNaura(tester, Harness());
      await tester.tap(find.text('Dompet').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Patungan').last);
      await tester.pumpAndSettle();

      final inactive = find
          .descendant(
            of: find.byKey(const ValueKey('tab-$dompet')),
            matching: find.byType(Scaffold),
          )
          .first;
      expect(TickerMode.valuesOf(tester.element(inactive)).enabled, isFalse);
    },
  );

  testWidgets('lingkaran peluncur mengikuti tab aktif dan masuk ke Patungan', (
    tester,
  ) async {
    await pumpNaura(tester, Harness());
    final bubble = find.byKey(const ValueKey('nav-bubble'));
    double scale() => tester
        .widget<ScaleTransition>(
          find
              .descendant(of: bubble, matching: find.byType(ScaleTransition))
              .first,
        )
        .scale
        .value;

    expect(
      scale(),
      0,
      reason: 'Patungan aktif: lingkaran ada di dalam tombolnya',
    );

    await tester.tap(find.text('Dompet').last);
    await tester.pumpAndSettle();
    expect(scale(), 1);
    expect(
      tester.getCenter(bubble).dx,
      closeTo(78 + 39, 0.5),
    ); // slot ke-2 dari 5 @ 390

    await tester.tap(find.text('Profil').last);
    await tester.pumpAndSettle();
    expect(tester.getCenter(bubble).dx, closeTo(78 * 4 + 39, 0.5));

    await tester.tap(find.text('Patungan').last);
    await tester.pumpAndSettle();
    expect(scale(), 0);
  });

  testWidgets(
    'tab Asisten berisi chat nyata (bukan "Segera hadir") dan tab Patungan bisa dibuka lagi',
    (tester) async {
      await pumpNaura(tester, Harness());

      await tester.tap(find.text('Asisten').last);
      await tester.pumpAndSettle();
      expect(drawnOpacity(tester, asisten), 1);
      expect(drawnOpacity(tester, patungan), 0);
      expect(find.text('Segera hadir'), findsNothing);
      expect(find.text('Asisten NAURA'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);

      await tester.tap(find.text('Patungan').last);
      await tester.pumpAndSettle();
      expect(drawnOpacity(tester, patungan), 1);
      expect(drawnOpacity(tester, asisten), 0);
    },
  );
}
