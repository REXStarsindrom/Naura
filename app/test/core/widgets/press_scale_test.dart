import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naura_mobile/core/widgets/press_scale.dart';

const _key = Key('anak');

Widget _host({
  bool reduced = false,
  bool enabled = true,
  VoidCallback? onTap,
  double textScale = 1,
}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(
        disableAnimations: reduced,
        textScaler: TextScaler.linear(textScale),
      ),
      child: Scaffold(
        body: Center(
          child: PressScale(
            enabled: enabled,
            child: Material(
              key: _key,
              child: InkWell(
                onTap: onTap ?? () {},
                child: const SizedBox(width: 100, height: 100),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Lebar anak setelah semua transformasi (skala ikut terhitung, ukuran layout tidak).
double _paintedWidth(WidgetTester t) =>
    t.getBottomRight(find.byKey(_key)).dx - t.getTopLeft(find.byKey(_key)).dx;

void main() {
  testWidgets(
    'mengecil ke pressedScale saat ditekan dan kembali penuh saat dilepas',
    (t) async {
      await t.pumpWidget(_host());
      expect(_paintedWidth(t), 100);

      final g = await t.startGesture(t.getCenter(find.byKey(_key)));
      await t.pump(const Duration(milliseconds: 60));
      await t.pump(const Duration(milliseconds: 400));
      expect(_paintedWidth(t), closeTo(97, 0.01));

      await g.up();
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(_paintedWidth(t), closeTo(100, 0.01));
    },
  );

  testWidgets(
    'sentuhan singkat (menggulir) tidak membuat anak berkedip mengecil',
    (t) async {
      await t.pumpWidget(_host());

      final g = await t.startGesture(t.getCenter(find.byKey(_key)));
      for (var i = 0; i < 3; i++) {
        await t.pump(const Duration(milliseconds: 10));
        expect(_paintedWidth(t), 100);
      }
      await g.up();
      await t.pump(const Duration(milliseconds: 500));
      expect(_paintedWidth(t), 100);
    },
  );

  testWidgets('reduced motion: tidak ada skala sama sekali', (t) async {
    await t.pumpWidget(_host(reduced: true));

    final g = await t.startGesture(t.getCenter(find.byKey(_key)));
    await t.pump(const Duration(milliseconds: 60));
    await t.pump(const Duration(milliseconds: 400));
    expect(_paintedWidth(t), 100);
    await g.up();
  });

  testWidgets('enabled: false tidak mengecil', (t) async {
    await t.pumpWidget(_host(enabled: false));

    final g = await t.startGesture(t.getCenter(find.byKey(_key)));
    await t.pump(const Duration(milliseconds: 60));
    await t.pump(const Duration(milliseconds: 400));
    expect(_paintedWidth(t), 100);
    await g.up();
  });

  testWidgets('tap tetap sampai ke tombol di dalamnya, tepat sekali', (
    t,
  ) async {
    var taps = 0;
    await t.pumpWidget(_host(onTap: () => taps++));

    await t.tap(find.byKey(_key));
    await t.pump(const Duration(milliseconds: 500));

    expect(taps, 1);
  });

  testWidgets(
    'dilepas saat masih ditekan tidak meninggalkan timer atau galat',
    (t) async {
      await t.pumpWidget(_host());
      final g = await t.startGesture(t.getCenter(find.byKey(_key)));
      await t.pump(
        const Duration(milliseconds: 20),
      ); // timer 45 ms masih menunggu

      await t.pumpWidget(const SizedBox());
      await g.up();
      await t.pump(const Duration(milliseconds: 100));

      expect(t.takeException(), isNull);
    },
  );

  testWidgets('lebar 320 dan teks 2x: tidak overflow', (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    await t.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: PressScale(
              child: Material(
                key: _key,
                child: InkWell(
                  onTap: () {},
                  child: const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Ikut patungan beras bersama tetangga satu RT'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final g = await t.startGesture(t.getCenter(find.byKey(_key)));
    await t.pump(const Duration(milliseconds: 460));

    expect(t.takeException(), isNull);
    final r = t.getRect(find.byKey(_key));
    expect(r.right, lessThanOrEqualTo(320));
    await g.up();
    await t.pump(const Duration(milliseconds: 500));
  });
}
