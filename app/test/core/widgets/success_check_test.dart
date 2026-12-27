import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naura_mobile/app/theme/app_colors.dart';
import 'package:naura_mobile/core/widgets/success_check.dart';

final _boundary = GlobalKey();

Widget _host({bool reduced = false, double size = 88, double textScale = 1}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(
        disableAnimations: reduced,
        textScaler: TextScaler.linear(textScale),
      ),
      child: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: _boundary,
            child: SuccessCheck(size: size),
          ),
        ),
      ),
    ),
  );
}

/// Jumlah piksel berwarna hijau tua (cincin dan centang), tidak termasuk isian hijau muda.
/// Naik terus selama cincin lalu centang tergambar, jadi menunjukkan seberapa jauh gambar sudah jadi.
Future<int> _strongPixels(WidgetTester t) async {
  final count = await t.runAsync(() async {
    final boundary =
        _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final data = (await image.toByteData())!;
    image.dispose();
    const c = AppColors.success;
    var n = 0;
    for (var i = 0; i < data.lengthInBytes; i += 4) {
      final dr = data.getUint8(i) - (c.r * 255).round();
      final dg = data.getUint8(i + 1) - (c.g * 255).round();
      final db = data.getUint8(i + 2) - (c.b * 255).round();
      if (data.getUint8(i + 3) > 200 &&
          math.sqrt(dr * dr + dg * dg + db * db) < 40) {
        n++;
      }
    }
    return n;
  });
  return count!;
}

void main() {
  testWidgets('menggambar bertahap: cincin dulu, lalu centang, sampai 900 ms', (
    t,
  ) async {
    await t.pumpWidget(_host());
    final start = await _strongPixels(t);

    await t.pump(const Duration(milliseconds: 300));
    final ring = await _strongPixels(t);

    await t.pump(const Duration(milliseconds: 300));
    final tick = await _strongPixels(t);

    await t.pump(const Duration(milliseconds: 400));
    final done = await _strongPixels(t);

    expect(start, lessThan(ring));
    expect(ring, lessThan(tick));
    expect(tick, lessThan(done));
    expect(done, greaterThan(200));
  });

  testWidgets(
    'reduced motion: frame pertama sudah sama dengan hasil akhir animasi',
    (t) async {
      await t.pumpWidget(_host());
      await t.pump(const Duration(milliseconds: 1000));
      final animated = await _strongPixels(t);

      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(_host(reduced: true));

      expect(await _strongPixels(t), animated);
    },
  );

  testWidgets('ukuran mengikuti parameter dan label semantik "Berhasil" ada', (
    t,
  ) async {
    final semantics = t.ensureSemantics();
    await t.pumpWidget(_host(size: 120));

    expect(t.getSize(find.byType(SuccessCheck)), const Size.square(120));
    expect(find.bySemanticsLabel('Berhasil'), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    semantics.dispose();
  });

  testWidgets('dilepas di tengah animasi tidak meninggalkan galat', (t) async {
    await t.pumpWidget(_host());
    await t.pump(const Duration(milliseconds: 300));

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));

    expect(t.takeException(), isNull);
  });

  testWidgets('lebar 320 dan teks 2x di samping teks: tidak overflow', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    await t.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: const Scaffold(
            body: Column(
              children: [
                SuccessCheck(),
                Text('Patungan beras berhasil diikuti, saldo sudah dipotong'),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pump(const Duration(seconds: 1));

    expect(t.takeException(), isNull);
    expect(t.getRect(find.byType(SuccessCheck)).right, lessThanOrEqualTo(320));
  });
}
