import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fakes.dart';

/// Tinggi teks dalam satuan baris (1 = satu baris).
double lines(WidgetTester tester, Finder f, double fontSize) {
  final h = tester.renderObject<RenderParagraph>(f).size.height;
  return h / (fontSize * 1.25);
}

void main() {
  for (final (w, scale) in [(320.0, 1.0), (360.0, 1.3), (360.0, 1.6)]) {
    testWidgets(
      'teks kuota tidak patah jadi "kg" sendirian di lebar $w, huruf ${scale}x',
      (tester) async {
        tester.view.physicalSize = Size(w * 3, 900 * 3);
        tester.view.devicePixelRatio = 3;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);

        await pumpNaura(tester, Harness());
        expect(tester.takeException(), isNull);
        // gula 8 dari 15 kg
        expect(
          lines(tester, find.text('8 dari 15 kg'), 13 * scale),
          lessThan(1.5),
          reason: 'kartu: kuota harus satu baris',
        );

        await tester.tap(find.text('Gula Pasir'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          lines(tester, find.text('8 dari 15 kg terkumpul'), 15 * scale),
          lessThan(1.5),
          reason: 'detail: kuota harus satu baris',
        );
      },
    );
  }
}
