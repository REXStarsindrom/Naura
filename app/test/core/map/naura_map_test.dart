import 'package:flutter/semantics.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naura_mobile/app/theme/app_theme.dart';
import 'package:naura_mobile/core/map/map_config.dart';
import 'package:naura_mobile/core/map/naura_map.dart';
import 'package:naura_mobile/core/map/naura_map_marker.dart';

import '../../support/peta_fakes.dart';

const posko = NauraMapMarker(
  id: 'posko',
  kind: NauraMarkerKind.posko,
  point: LatLng(-6.9395, 107.6063),
  label: 'Posko RT 05',
);
const rumah = NauraMapMarker(
  id: 'rumah',
  kind: NauraMarkerKind.rumah,
  point: LatLng(-6.9300, 107.6200),
  label: 'Rumah Ibu Sari',
);
NauraMapMarker driverAt(double lat, double lng) => NauraMapMarker(
  id: 'driver',
  kind: NauraMarkerKind.driver,
  point: LatLng(lat, lng),
  label: 'Pak Dedi',
);

final _pin = find.byType(NauraMarkerPin);
Finder pinOf(String id) => find.byKey(ValueKey('naura-marker-$id'));
Finder get _attribution => find.text('© OpenStreetMap');

Widget host(NauraMap map, {bool reduced = false, double textScale = 1}) =>
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: reduced,
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
      home: Scaffold(body: map),
    );

Future<void> pumpMap(
  WidgetTester tester,
  NauraMap map, {
  Size size = const Size(390, 700),
  bool reduced = false,
  double textScale = 1,
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  // flutter_map mencetak setiap galat tile; yang disengaja dari FakeTileProvider tidak perlu muncul.
  final original = debugPrint;
  debugPrint = (message, {wrapWidth}) {
    if (message == 'Exception: tile gagal dimuat') return;
    original(message, wrapWidth: wrapWidth);
  };
  addTearDown(() => debugPrint = original);
  await tester.pumpWidget(host(map, reduced: reduced, textScale: textScale));
  // Kamera awal dipasang setelah frame pertama.
  await tester.pump();
  await tester.pump();
}

MapCamera cameraOf(WidgetTester tester) =>
    MapCamera.of(tester.element(find.byType(MarkerLayer)));

Rect rectOf(WidgetTester tester, Finder f) => tester.getRect(f);

void expectInside(Rect outer, Rect inner) => expect(
  outer.contains(inner.topLeft) && outer.contains(inner.bottomRight),
  isTrue,
  reason: '$inner tidak sepenuhnya di dalam $outer',
);

void main() {
  late FakeTileProvider tiles;
  setUp(() => tiles = FakeTileProvider());

  group('konfigurasi', () {
    test('tile bawaan adalah OSM standar tanpa subdomain, atribusi bawaan "© OpenStreetMap"', () {
      expect(mapTileUrl, 'https://tile.openstreetmap.org/{z}/{x}/{y}.png');
      expect(mapAttribution, '© OpenStreetMap');
      expect(mapUserAgentPackageName, 'com.naura.app');
    });

    testWidgets(
      'memuat tile dari URL konfigurasi dengan User-Agent paket NAURA',
      (tester) async {
        await pumpMap(
          tester,
          NauraMap(markers: const [posko], tileProvider: tiles),
        );
        expect(tiles.requested, isNotEmpty);
        expect(
          tiles.requested,
          everyElement(
            matches(
              RegExp(r'^https://tile\.openstreetmap\.org/\d+/\d+/\d+\.png$'),
            ),
          ),
        );
        expect(tiles.headers['User-Agent'], 'flutter_map (com.naura.app)');
      },
    );

    testWidgets('URL tile bisa diganti tanpa mengubah kode fitur', (
      tester,
    ) async {
      await pumpMap(
        tester,
        NauraMap(
          markers: const [posko],
          tileProvider: tiles,
          tileUrl: 'https://tiles.contoh.test/{z}/{x}/{y}.png',
        ),
      );
      expect(tiles.requested, isNotEmpty);
      expect(
        tiles.requested,
        everyElement(startsWith('https://tiles.contoh.test/')),
      );
    });
  });

  group('tata letak', () {
    testWidgets('atribusi terlihat dan tidak ditutupi kontrol maupun marker', (
      tester,
    ) async {
      await pumpMap(
        tester,
        NauraMap(markers: const [posko, rumah], tileProvider: tiles),
      );
      expect(_attribution, findsOneWidget);
      final attr = rectOf(tester, _attribution);
      final viewport = tester.view.physicalSize / tester.view.devicePixelRatio;
      expectInside(Offset.zero & viewport, attr);

      for (final tip in [
        'Tampilkan semua titik',
        'Perbesar peta',
        'Perkecil peta',
      ]) {
        final r = rectOf(tester, find.byTooltip(tip));
        expect(r.width, greaterThanOrEqualTo(44), reason: tip);
        expect(r.height, greaterThanOrEqualTo(44), reason: tip);
        expect(r.overlaps(attr), isFalse, reason: '$tip menutupi atribusi');
      }
      for (final m in [posko, rumah]) {
        expect(
          rectOf(tester, pinOf(m.id)).overlaps(attr),
          isFalse,
          reason: '${m.id} menutupi atribusi',
        );
      }
    });

    testWidgets(
      'fit bounds: semua marker masuk layar dan tidak di bawah kontrol',
      (tester) async {
        await pumpMap(
          tester,
          NauraMap(
            markers: [posko, rumah, driverAt(-6.95, 107.58)],
            route: const [LatLng(-6.9395, 107.6063), LatLng(-6.9300, 107.6200)],
            tileProvider: tiles,
          ),
        );
        final viewport =
            tester.view.physicalSize / tester.view.devicePixelRatio;
        final controls = Rect.fromPoints(
          rectOf(tester, find.byTooltip('Tampilkan semua titik')).topLeft,
          rectOf(tester, find.byTooltip('Perkecil peta')).bottomRight,
        );
        expect(_pin, findsNWidgets(3));
        for (final pin in _pin.evaluate()) {
          final r = tester.getRect(find.byElementPredicate((e) => e == pin));
          expectInside(Offset.zero & viewport, r);
          expect(r.overlaps(controls), isFalse);
        }
      },
    );

    testWidgets('satu titik: zoom dibatasi, bukan tak hingga', (tester) async {
      await pumpMap(
        tester,
        NauraMap(markers: const [posko], tileProvider: tiles),
      );
      expect(cameraOf(tester).zoom, 17);
    });

    testWidgets(
      'tanpa titik: pusat cadangan dan tanpa tombol "Tampilkan semua titik"',
      (tester) async {
        await pumpMap(
          tester,
          NauraMap(
            tileProvider: tiles,
            fallbackCenter: const LatLng(-6.2, 106.8),
          ),
        );
        expect(cameraOf(tester).center.latitude, closeTo(-6.2, 1e-6));
        expect(cameraOf(tester).zoom, 13);
        expect(find.byTooltip('Tampilkan semua titik'), findsNothing);
        expect(find.byTooltip('Perbesar peta'), findsOneWidget);
      },
    );

    testWidgets(
      'overlayPadding mengangkat kontrol dan atribusi di atas panel',
      (tester) async {
        await pumpMap(
          tester,
          NauraMap(
            markers: const [posko, rumah],
            tileProvider: tiles,
            overlayPadding: const EdgeInsets.only(bottom: 240),
          ),
        );
        final viewport =
            tester.view.physicalSize / tester.view.devicePixelRatio;
        expect(
          rectOf(tester, _attribution).bottom,
          lessThanOrEqualTo(viewport.height - 240),
        );
        expect(
          rectOf(tester, find.byTooltip('Perkecil peta')).bottom,
          lessThanOrEqualTo(viewport.height - 240),
        );
        // Marker juga ikut naik: tidak jatuh di bawah panel.
        for (final m in [posko, rumah]) {
          expect(
            rectOf(tester, pinOf(m.id)).bottom,
            lessThanOrEqualTo(viewport.height - 240),
          );
        }
      },
    );

    for (final (w, scale) in [(320.0, 1.0), (320.0, 2.0), (360.0, 1.6)]) {
      testWidgets(
        'tanpa overflow di lebar $w, huruf ${scale}x (tile gagal juga)',
        (tester) async {
          tiles.fail = true;
          await pumpMap(
            tester,
            NauraMap(markers: const [posko, rumah], tileProvider: tiles),
            size: Size(w, 640),
            textScale: scale,
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(find.text('Muat ulang peta'), findsOneWidget);
          final attr = rectOf(tester, _attribution);
          for (final tip in ['Perbesar peta', 'Perkecil peta']) {
            expect(rectOf(tester, find.byTooltip(tip)).overlaps(attr), isFalse);
          }
          expectInside(Offset.zero & Size(w, 640), attr);
        },
      );
    }
  });

  group('semantik', () {
    testWidgets('marker dan kontrol punya label untuk pembaca layar', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpMap(
        tester,
        NauraMap(
          markers: [posko, rumah, driverAt(-6.94, 107.61)],
          tileProvider: tiles,
          semanticLabel: 'Peta rute antar',
        ),
      );
      expect(find.bySemanticsLabel(RegExp('Peta rute antar')), findsWidgets);
      expect(find.bySemanticsLabel('Posko, Posko RT 05'), findsOneWidget);
      expect(find.bySemanticsLabel('Rumah, Rumah Ibu Sari'), findsOneWidget);
      expect(find.bySemanticsLabel('Mitra antar, Pak Dedi'), findsOneWidget);
      for (final tip in [
        'Perbesar peta',
        'Perkecil peta',
        'Tampilkan semua titik',
      ]) {
        final node = tester.getSemantics(find.byTooltip(tip));
        // Tooltip IconButton dibaca pembaca layar sebagai nama tombol.
        expect('${node.label} ${node.tooltip}', contains(tip));
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      }
      handle.dispose();
    });
  });

  group('tile gagal dimuat', () {
    testWidgets('layar tetap utuh, ada keterangan jujur, tombol memuat ulang', (
      tester,
    ) async {
      tiles.fail = true;
      await pumpMap(
        tester,
        NauraMap(markers: const [posko, rumah], tileProvider: tiles),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(
        find.textContaining('Gambar peta belum bisa dimuat'),
        findsOneWidget,
      );
      // Marker dan atribusi tetap ada.
      expect(_pin, findsNWidgets(2));
      expect(_attribution, findsOneWidget);

      // Memuat ulang meminta tile lagi. Penyedia palsu ini masih gagal dan galatnya tiba di frame yang
      // sama, jadi "keterangan sempat hilang" tak bisa diamati di sini (diamati di tahap pulih di
      // bawah); yang bisa dibuktikan: tile diminta ulang dan keterangan jujur muncul lagi.
      final before = tiles.requested.length;
      await tester.tap(find.text('Muat ulang peta'));
      await tester.pump();
      await tester.pump();
      expect(tiles.requested.length, greaterThan(before));
      expect(
        find.textContaining('Gambar peta belum bisa dimuat'),
        findsOneWidget,
      );

      // Jaringan pulih: setelah memuat ulang keterangan hilang dan tidak kembali.
      tiles.fail = false;
      await tester.tap(find.text('Muat ulang peta'));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(
        find.textContaining('Gambar peta belum bisa dimuat'),
        findsNothing,
      );
    });

    testWidgets('tile sehat: tidak ada keterangan galat', (tester) async {
      await pumpMap(
        tester,
        NauraMap(markers: const [posko], tileProvider: tiles),
      );
      await tester.pump();
      expect(
        find.textContaining('Gambar peta belum bisa dimuat'),
        findsNothing,
      );
    });
  });

  group('kamera', () {
    for (final reduced in [false, true]) {
      testWidgets('tombol zoom (animasi dimatikan: $reduced)', (tester) async {
        await pumpMap(
          tester,
          NauraMap(markers: const [posko], tileProvider: tiles),
          reduced: reduced,
        );
        final z0 = cameraOf(tester).zoom;
        await tester.tap(find.byTooltip('Perbesar peta'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        final mid = cameraOf(tester).zoom;
        if (reduced) {
          expect(mid, z0 + 1, reason: 'reduced motion: langsung ke akhir');
        } else {
          expect(mid, greaterThan(z0));
          expect(mid, lessThan(z0 + 1), reason: 'bergerak halus, bukan lompat');
        }
        await tester.pump(const Duration(seconds: 1));
        expect(cameraOf(tester).zoom, closeTo(z0 + 1, 1e-6));

        await tester.tap(find.byTooltip('Perkecil peta'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(cameraOf(tester).zoom, closeTo(z0, 1e-6));
      });
    }

    testWidgets('zoom dibatasi di rentang peta', (tester) async {
      await pumpMap(
        tester,
        NauraMap(markers: const [posko], tileProvider: tiles),
        reduced: true,
      );
      for (var i = 0; i < 6; i++) {
        await tester.tap(find.byTooltip('Perbesar peta'));
        await tester.pump();
      }
      expect(cameraOf(tester).zoom, 19);
      for (var i = 0; i < 20; i++) {
        await tester.tap(find.byTooltip('Perkecil peta'));
        await tester.pump();
      }
      expect(cameraOf(tester).zoom, 3);
    });

    testWidgets('"Tampilkan semua titik" mengembalikan kamera ke pas-semua', (
      tester,
    ) async {
      await pumpMap(
        tester,
        NauraMap(markers: const [posko, rumah], tileProvider: tiles),
        reduced: true,
      );
      final fitted = cameraOf(tester);
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byTooltip('Perbesar peta'));
        await tester.pump();
      }
      expect(cameraOf(tester).zoom, fitted.zoom + 3);
      await tester.tap(find.byTooltip('Tampilkan semua titik'));
      await tester.pump();
      expect(cameraOf(tester).zoom, closeTo(fitted.zoom, 1e-6));
      expect(
        cameraOf(tester).center.latitude,
        closeTo(fitted.center.latitude, 1e-6),
      );
    });

    testWidgets('peta tidak bisa diputar (utara selalu di atas)', (
      tester,
    ) async {
      await pumpMap(
        tester,
        NauraMap(markers: const [posko, rumah], tileProvider: tiles),
      );
      final c = tester.getCenter(find.byType(FlutterMap));
      final a = await tester.startGesture(c - const Offset(40, 0));
      final b = await tester.startGesture(c + const Offset(40, 0));
      await tester.pump();
      await a.moveBy(const Offset(0, -60));
      await b.moveBy(const Offset(0, 60));
      await tester.pump();
      await a.up();
      await b.up();
      await tester.pump();
      expect(cameraOf(tester).rotation, 0);
    });

    testWidgets(
      'menambah titik membuat kamera pas ulang; driver bergeser tidak',
      (tester) async {
        final tile = tiles;
        Widget map(List<NauraMapMarker> m) =>
            host(NauraMap(markers: m, tileProvider: tile), reduced: true);

        tester.view.physicalSize = const Size(390, 700) * 3;
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          map([posko, rumah, driverAt(-6.9340, 107.6130)]),
        );
        await tester.pump();
        await tester.pump();
        final first = cameraOf(tester);

        // Driver berjalan: kamera diam.
        await tester.pumpWidget(
          map([posko, rumah, driverAt(-6.9330, 107.6150)]),
        );
        await tester.pump();
        await tester.pump();
        expect(cameraOf(tester).zoom, first.zoom);
        expect(cameraOf(tester).center, first.center);

        // Titik baru jauh: kamera menjauh supaya semua tetap terlihat.
        const jauh = NauraMapMarker(
          id: 'jauh',
          kind: NauraMarkerKind.rumah,
          point: LatLng(-6.80, 107.80),
          label: 'Rumah jauh',
        );
        await tester.pumpWidget(
          map([posko, rumah, driverAt(-6.9330, 107.6150), jauh]),
        );
        await tester.pump();
        await tester.pump();
        await tester.pump();
        expect(cameraOf(tester).zoom, lessThan(first.zoom));
        final viewport =
            tester.view.physicalSize / tester.view.devicePixelRatio;
        expectInside(Offset.zero & viewport, rectOf(tester, pinOf('jauh')));
      },
    );
  });

  group('marker driver bergerak halus', () {
    Future<void> setDriver(
      WidgetTester tester,
      double lat,
      double lng, {
      required bool reduced,
    }) => tester.pumpWidget(
      host(
        NauraMap(markers: [posko, driverAt(lat, lng)], tileProvider: tiles),
        reduced: reduced,
      ),
    );

    testWidgets('meluncur dari posisi lama ke baru', (tester) async {
      tester.view.physicalSize = const Size(390, 700) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await setDriver(tester, -6.9380, 107.6070, reduced: false);
      await tester.pump();
      await tester.pump();
      final start = tester.getCenter(pinOf('driver'));

      await setDriver(tester, -6.9380, 107.6080, reduced: false);
      await tester.pump();
      expect(tester.getCenter(pinOf('driver')).dx, closeTo(start.dx, 1));

      await tester.pump(const Duration(milliseconds: 450));
      final mid = tester.getCenter(pinOf('driver'));
      await tester.pump(const Duration(seconds: 1));
      final end = tester.getCenter(pinOf('driver'));

      expect(end.dx, greaterThan(start.dx + 20), reason: 'pindah ke kanan');
      expect(mid.dx, greaterThan(start.dx));
      expect(mid.dx, lessThan(end.dx), reason: 'di tengah jalan, belum sampai');
    });

    testWidgets('rebuild dengan data sama tidak mengulang animasi', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 700) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await setDriver(tester, -6.9380, 107.6070, reduced: false);
      await tester.pump();
      await tester.pump();
      await setDriver(tester, -6.9380, 107.6080, reduced: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final target = _centerAfter(tester, -6.9380, 107.6080);
      // Induk membangun ulang berkali-kali dengan titik yang sama.
      for (var i = 0; i < 4; i++) {
        await setDriver(tester, -6.9380, 107.6080, reduced: false);
        await tester.pump(const Duration(milliseconds: 150));
      }
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getCenter(pinOf('driver')).dx, closeTo(target, 0.5));
    });

    testWidgets('animasi dimatikan: langsung ke posisi baru', (tester) async {
      tester.view.physicalSize = const Size(390, 700) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await setDriver(tester, -6.9380, 107.6070, reduced: true);
      await tester.pump();
      await tester.pump();
      final start = tester.getCenter(pinOf('driver'));
      await setDriver(tester, -6.9380, 107.6080, reduced: true);
      await tester.pump();
      final end = tester.getCenter(pinOf('driver'));
      expect(end.dx, greaterThan(start.dx + 20));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.getCenter(pinOf('driver')), end);
    });
  });
}

/// Posisi layar x marker di (lat, lng) pada kamera sekarang.
double _centerAfter(WidgetTester tester, double lat, double lng) {
  final cam = cameraOf(tester);
  final p = cam.latLngToScreenOffset(LatLng(lat, lng));
  final origin = tester.getTopLeft(find.byType(FlutterMap));
  return origin.dx + p.dx;
}
