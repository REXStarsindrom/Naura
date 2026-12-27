import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:naura_mobile/core/location/fakes.dart';
import 'package:naura_mobile/core/location/map_launcher.dart';

void main() {
  group('buildUris', () {
    test('geo: dengan pin berlabel, label di-encode', () {
      final uris = UrlMapLauncher.buildUris(-6.9395, 107.6063, 'Posko RT 05');
      expect(
        uris.first.toString(),
        'geo:-6.939500,107.606300?q=-6.939500,107.606300(Posko%20RT%2005)',
      );
      expect(uris.first.scheme, 'geo');
    });

    test(
      'cadangan: halaman OpenStreetMap dengan penanda di titik yang sama',
      () {
        final uris = UrlMapLauncher.buildUris(-6.9395, 107.6063, 'x');
        expect(uris.last.host, 'www.openstreetmap.org');
        expect(uris.last.queryParameters, {
          'mlat': '-6.939500',
          'mlon': '107.606300',
        });
        expect(uris.last.fragment, 'map=17/-6.939500/107.606300');
      },
    );

    test('kurung di label dibuang karena itu pembatas skema geo:', () {
      final u = UrlMapLauncher.buildUris(1, 2, 'Toko (Cabang) Satu').first;
      expect(
        u.toString(),
        'geo:1.000000,2.000000?q=1.000000,2.000000(Toko%20%20Cabang%20%20Satu)',
      );
    });

    test('label kosong: pin tanpa nama', () {
      expect(
        UrlMapLauncher.buildUris(1, 2, '  ').first.toString(),
        'geo:1.000000,2.000000?q=1.000000,2.000000',
      );
    });
  });

  group('openInMaps', () {
    test('geo: berhasil: dibuka sekali, tanpa cadangan', () async {
      final tried = <Uri>[];
      final launcher = UrlMapLauncher(
        open: (u) async {
          tried.add(u);
          return true;
        },
      );
      expect(await launcher.openInMaps(-6.9, 107.6, 'Rumah'), isTrue);
      expect(tried.map((u) => u.scheme), ['geo']);
    });

    test(
      'tidak ada aplikasi untuk geo: (PlatformException): jatuh ke https',
      () async {
        final tried = <Uri>[];
        final launcher = UrlMapLauncher(
          open: (u) async {
            tried.add(u);
            if (u.scheme == 'geo') {
              throw PlatformException(code: 'ACTIVITY_NOT_FOUND');
            }
            return true;
          },
        );
        expect(await launcher.openInMaps(-6.9, 107.6, 'Rumah'), isTrue);
        expect(tried.map((u) => u.scheme), ['geo', 'https']);
      },
    );

    test('geo: dijawab false (iOS): jatuh ke https', () async {
      final tried = <Uri>[];
      final launcher = UrlMapLauncher(
        open: (u) async {
          tried.add(u);
          return u.scheme == 'https';
        },
      );
      expect(await launcher.openInMaps(-6.9, 107.6, 'Rumah'), isTrue);
      expect(tried, hasLength(2));
    });

    test('tidak ada yang bisa membuka: false, tidak melempar', () async {
      final launcher = UrlMapLauncher(
        open: (_) async => throw PlatformException(code: 'ACTIVITY_NOT_FOUND'),
      );
      expect(await launcher.openInMaps(-6.9, 107.6, 'Rumah'), isFalse);
      final other = UrlMapLauncher(open: (_) async => throw Exception('aneh'));
      expect(await other.openInMaps(-6.9, 107.6, 'Rumah'), isFalse);
    });

    for (final (lat, lng) in [
      (91.0, 0.0),
      (-91.0, 0.0),
      (0.0, 181.0),
      (0.0, -181.0),
      (double.nan, 0.0),
      (0.0, double.infinity),
    ]) {
      test(
        'koordinat tidak valid ($lat, $lng): false tanpa membuka apa pun',
        () async {
          var calls = 0;
          final launcher = UrlMapLauncher(
            open: (_) async {
              calls++;
              return true;
            },
          );
          expect(await launcher.openInMaps(lat, lng, 'x'), isFalse);
          expect(calls, 0);
        },
      );
    }

    test('batas koordinat sah (90, 180) diterima', () async {
      final launcher = UrlMapLauncher(open: (_) async => true);
      expect(await launcher.openInMaps(90, 180, 'x'), isTrue);
      expect(await launcher.openInMaps(-90, -180, 'x'), isTrue);
    });
  });

  group('lewat url_launcher sungguhan (channel dipalsukan)', () {
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final calls = <MethodCall>[];

    setUp(() {
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return true;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
    });

    TestWidgetsFlutterBinding.ensureInitialized();

    test(
      'geo: diteruskan apa adanya sebagai aplikasi eksternal, bukan webview',
      () async {
        expect(
          await const UrlMapLauncher().openInMaps(
            -6.9395,
            107.6063,
            'Posko RT 05',
          ),
          isTrue,
        );
        expect(calls, hasLength(1));
        expect(calls.single.method, 'launch');
        final args = calls.single.arguments as Map;
        expect(
          args['url'],
          'geo:-6.939500,107.606300?q=-6.939500,107.606300(Posko%20RT%2005)',
        );
        expect(args['useWebView'], isFalse);
        expect(args['useSafariVC'], isFalse);
      },
    );
  });

  test(
    'FakeMapLauncher mencatat panggilan dan mengikuti hasil yang diatur',
    () async {
      final fake = FakeMapLauncher(result: false);
      expect(await fake.openInMaps(1, 2, 'x'), isFalse);
      fake.result = true;
      expect(await fake.openInMaps(3, 4, 'y'), isTrue);
      expect(fake.opened, [
        (lat: 1.0, lng: 2.0, label: 'x'),
        (lat: 3.0, lng: 4.0, label: 'y'),
      ]);
    },
  );
}
