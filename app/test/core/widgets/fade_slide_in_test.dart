import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naura_mobile/core/widgets/fade_slide_in.dart';

Widget _host(Widget child, {bool reduced = false, double textScale = 1}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(
        disableAnimations: reduced,
        textScaler: TextScaler.linear(textScale),
      ),
      child: Scaffold(
        body: Align(alignment: Alignment.topLeft, child: child),
      ),
    ),
  );
}

Widget _box(Key key, {int index = 0, double offset = 18}) => FadeSlideIn(
  index: index,
  offset: offset,
  child: SizedBox(key: key, width: 100, height: 40),
);

double _opacity(WidgetTester t, Key key) => t
    .widget<Opacity>(
      find.ancestor(of: find.byKey(key), matching: find.byType(Opacity)).first,
    )
    .opacity;

double _top(WidgetTester t, Key key) => t.getTopLeft(find.byKey(key)).dy;

void main() {
  const a = Key('a');

  testWidgets(
    'mulai transparan dan turun sejauh offset, berakhir utuh di tempatnya',
    (t) async {
      await t.pumpWidget(_host(_box(a, offset: 30)));
      final startTop = _top(t, a);
      expect(_opacity(t, a), 0);

      await t.pump(const Duration(milliseconds: 700));
      expect(_opacity(t, a), 1);
      expect(_top(t, a), closeTo(startTop - 30, 0.01));
    },
  );

  testWidgets('bergerak bertahap, bukan melompat', (t) async {
    await t.pumpWidget(_host(_box(a)));
    await t.pump(const Duration(milliseconds: 100));

    expect(_opacity(t, a), inExclusiveRange(0, 1));
  });

  testWidgets('reduced motion: langsung utuh di frame pertama', (t) async {
    await t.pumpWidget(_host(_box(a), reduced: true));

    expect(_opacity(t, a), 1);
    expect(_top(t, a), 0);
  });

  testWidgets('index membuat item masuk berurutan dan tertunda dibatasi', (
    t,
  ) async {
    const b = Key('b');
    const far = Key('far');
    await t.pumpWidget(
      _host(
        Column(children: [_box(a), _box(b, index: 3), _box(far, index: 100)]),
      ),
    );

    await t.pump(const Duration(milliseconds: 100));
    expect(_opacity(t, a), greaterThan(0.2));
    expect(_opacity(t, b), 0, reason: 'item ke-3 baru mulai setelah 165 ms');
    expect(_opacity(t, far), 0);

    // Penundaan dibatasi pada 8 item (440 ms), jadi item ke-100 pun selesai dalam waktu wajar.
    await t.pump(const Duration(milliseconds: 1100));
    expect(_opacity(t, b), 1);
    expect(_opacity(t, far), 1);
  });

  testWidgets('dilepas di tengah animasi tidak meninggalkan galat', (t) async {
    await t.pumpWidget(_host(_box(a)));
    await t.pump(const Duration(milliseconds: 200));

    await t.pumpWidget(_host(const SizedBox()));
    await t.pump(const Duration(seconds: 1));

    expect(t.takeException(), isNull);
  });

  testWidgets('lebar 320 dan teks 2x: tidak overflow', (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    await t.pumpWidget(
      _host(
        const FadeSlideIn(
          child: SizedBox(
            width: 320,
            child: Text(
              'Beras 5 kg patungan bersama tetangga satu RT, tutup malam ini',
              key: a,
            ),
          ),
        ),
        textScale: 2,
      ),
    );
    await t.pump(const Duration(milliseconds: 700));

    expect(t.takeException(), isNull);
    expect(t.getRect(find.byKey(a)).right, lessThanOrEqualTo(320));
  });
}
