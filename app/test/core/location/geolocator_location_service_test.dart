import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:naura_mobile/core/location/geolocator_location_service.dart';
import 'package:naura_mobile/core/location/location_service.dart';

/// Pengganti platform geolocator: kelas ini `extends`, jadi lolos verifikasi token instance.
class FakeGeolocatorPlatform extends GeolocatorPlatform {
  bool serviceEnabled = true;
  LocationPermission permission = LocationPermission.denied;
  LocationPermission afterRequest = LocationPermission.whileInUse;
  Object? checkError;
  Object? requestError;
  Object? currentError;
  Position? current;
  bool settingsThrow = false;

  final calls = <String>[];
  LocationSettings? streamSettings;
  LocationSettings? currentSettings;
  final stream = StreamController<Position>();

  @override
  Future<bool> isLocationServiceEnabled() async {
    calls.add('service');
    if (checkError != null) throw checkError!;
    return serviceEnabled;
  }

  @override
  Future<LocationPermission> checkPermission() async {
    calls.add('check');
    if (checkError != null) throw checkError!;
    return permission;
  }

  @override
  Future<LocationPermission> requestPermission() async {
    calls.add('request');
    if (requestError != null) throw requestError!;
    return permission = afterRequest;
  }

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    currentSettings = locationSettings;
    if (currentError != null) throw currentError!;
    return current!;
  }

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) {
    streamSettings = locationSettings;
    return stream.stream;
  }

  @override
  Future<bool> openAppSettings() async {
    if (settingsThrow) throw const ActivityMissingException(null);
    calls.add('openApp');
    return true;
  }

  @override
  Future<bool> openLocationSettings() async {
    calls.add('openLocation');
    return false;
  }
}

Position pos({
  bool hasSpeed = true,
  bool hasAccuracy = true,
  bool hasHeading = true,
}) => Position(
  latitude: -6.9395,
  longitude: 107.6063,
  timestamp: DateTime.utc(2026, 12, 27, 3),
  accuracy: 12,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 90,
  headingAccuracy: 0,
  speed: 4.5,
  speedAccuracy: 0,
  hasAccuracy: hasAccuracy,
  hasSpeed: hasSpeed,
  hasHeading: hasHeading,
);

void main() {
  late FakeGeolocatorPlatform platform;
  const service = GeolocatorLocationService();

  setUp(() {
    platform = FakeGeolocatorPlatform();
    GeolocatorPlatform.instance = platform;
  });

  group('checkAccess', () {
    final cases = {
      LocationPermission.whileInUse: LocationAccess.granted,
      LocationPermission.always: LocationAccess.granted,
      LocationPermission.denied: LocationAccess.denied,
      LocationPermission.deniedForever: LocationAccess.deniedForever,
      LocationPermission.unableToDetermine: LocationAccess.unavailable,
    };
    for (final e in cases.entries) {
      test('${e.key.name} -> ${e.value.name}', () async {
        platform.permission = e.key;
        expect(await service.checkAccess(), e.value);
      });
    }

    test(
      'layanan lokasi mati menang atas izin, tanpa menanyakan izin',
      () async {
        platform
          ..serviceEnabled = false
          ..permission = LocationPermission.whileInUse;
        expect(await service.checkAccess(), LocationAccess.serviceDisabled);
        expect(platform.calls, ['service']);
      },
    );

    test('galat platform menjadi unavailable, bukan melempar', () async {
      platform.checkError = const PermissionDefinitionsNotFoundException(null);
      expect(await service.checkAccess(), LocationAccess.unavailable);
    });

    test('tidak pernah memunculkan dialog', () async {
      await service.checkAccess();
      expect(platform.calls, isNot(contains('request')));
    });
  });

  group('requestAccess', () {
    test('ditolak lalu diizinkan: meminta sekali dan granted', () async {
      platform.permission = LocationPermission.denied;
      expect(await service.requestAccess(), LocationAccess.granted);
      expect(platform.calls, ['service', 'check', 'request']);
    });

    test('pengguna menolak di dialog: denied (boleh diminta lagi)', () async {
      platform.afterRequest = LocationPermission.denied;
      expect(await service.requestAccess(), LocationAccess.denied);
    });

    test(
      'pengguna menolak dengan "jangan tanya lagi" di dialog: deniedForever',
      () async {
        platform.afterRequest = LocationPermission.deniedForever;
        expect(await service.requestAccess(), LocationAccess.deniedForever);
      },
    );

    test('sudah ditolak permanen: tidak memanggil dialog lagi', () async {
      platform.permission = LocationPermission.deniedForever;
      expect(await service.requestAccess(), LocationAccess.deniedForever);
      expect(platform.calls, isNot(contains('request')));
    });

    test('sudah diizinkan: tidak memanggil dialog', () async {
      platform.permission = LocationPermission.whileInUse;
      expect(await service.requestAccess(), LocationAccess.granted);
      expect(platform.calls, isNot(contains('request')));
    });

    test('layanan lokasi mati: tidak memanggil dialog', () async {
      platform.serviceEnabled = false;
      expect(await service.requestAccess(), LocationAccess.serviceDisabled);
      expect(platform.calls, ['service']);
    });

    for (final e in <Exception>[
      const PermissionRequestInProgressException(null),
      const PermissionDefinitionsNotFoundException(null),
      const ActivityMissingException(null),
    ]) {
      test('${e.runtimeType} menjadi unavailable', () async {
        platform.requestError = e;
        expect(await service.requestAccess(), LocationAccess.unavailable);
      });
    }
  });

  group('currentPosition', () {
    test(
      'memetakan posisi, nilai yang tidak diukur menjadi null (bukan 0)',
      () async {
        platform.current = pos(hasSpeed: false, hasHeading: false);
        final p = (await service.currentPosition())!;
        expect(p.latitude, -6.9395);
        expect(p.longitude, 107.6063);
        expect(p.timestamp, DateTime.utc(2026, 12, 27, 3));
        expect(p.accuracyMeters, 12);
        expect(p.speedMps, isNull);
        expect(p.headingDegrees, isNull);
      },
    );

    test('nilai yang diukur ikut terbawa', () async {
      platform.current = pos();
      final p = (await service.currentPosition())!;
      expect(p.speedMps, 4.5);
      expect(p.headingDegrees, 90);
    });

    test('meminta akurasi tinggi dengan batas waktu', () async {
      platform.current = pos();
      await service.currentPosition();
      expect(platform.currentSettings!.accuracy, LocationAccuracy.high);
      expect(platform.currentSettings!.timeLimit, isNotNull);
    });

    for (final e in <Exception>[
      TimeoutException('lama'),
      const LocationServiceDisabledException(),
      const PermissionDeniedException(null),
    ]) {
      test('${e.runtimeType} menjadi null', () async {
        platform.currentError = e;
        expect(await service.currentPosition(), isNull);
      });
    }
  });

  group('positions', () {
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('Android dengan notifikasi: foreground service lengkap', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final sub = service
          .positions(
            distanceFilterMeters: 25,
            notification: const TrackingNotification(
              title: 'NAURA sedang mengantar',
              text: 'Posisi Ibu dibagikan ke warga yang pesanannya diantar.',
            ),
          )
          .listen((_) {});
      final s = platform.streamSettings! as AndroidSettings;
      final n = s.foregroundNotificationConfig!;
      expect(n.notificationTitle, 'NAURA sedang mengantar');
      expect(n.notificationText, startsWith('Posisi Ibu'));
      expect(n.notificationChannelName, 'Pelacakan pengantaran');
      expect(n.setOngoing, isTrue);
      expect(n.enableWakeLock, isTrue);
      expect(s.distanceFilter, 25);
      expect(s.accuracy, LocationAccuracy.high);
      await sub.cancel();
    });

    test('keepCpuAwake mematikan wake lock', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final sub = service
          .positions(
            notification: const TrackingNotification(
              title: 'a',
              text: 'b',
              keepCpuAwake: false,
            ),
          )
          .listen((_) {});
      final s = platform.streamSettings! as AndroidSettings;
      expect(s.foregroundNotificationConfig!.enableWakeLock, isFalse);
      await sub.cancel();
    });

    test('Android tanpa notifikasi: tanpa foreground service', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final sub = service.positions().listen((_) {});
      final s = platform.streamSettings! as AndroidSettings;
      expect(s.foregroundNotificationConfig, isNull);
      await sub.cancel();
    });

    test('iOS: pengaturan biasa, notifikasi diabaikan', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final sub = service
          .positions(
            distanceFilterMeters: 5,
            notification: const TrackingNotification(title: 'a', text: 'b'),
          )
          .listen((_) {});
      expect(platform.streamSettings, isNot(isA<AndroidSettings>()));
      expect(platform.streamSettings!.distanceFilter, 5);
      await sub.cancel();
    });

    test('posisi dipetakan; galat platform menjadi LocationStreamException bertipe', () async {
      final got = <Object>[];
      final sub = service.positions().listen(got.add, onError: got.add);
      platform.stream
        ..add(pos())
        ..addError(const LocationServiceDisabledException())
        ..addError(const PermissionDeniedException(null))
        ..addError(const PositionUpdateException('rusak'));
      await Future<void>.delayed(Duration.zero);
      expect(got[0], isA<DevicePosition>());
      expect((got[0] as DevicePosition).speedMps, 4.5);
      expect(got.skip(1).map((e) => (e as LocationStreamException).reason), [
        LocationAccess.serviceDisabled,
        LocationAccess.denied,
        LocationAccess.unavailable,
      ]);
      await sub.cancel();
    });
  });

  group('pengaturan', () {
    test('membuka pengaturan aplikasi dan lokasi', () async {
      expect(await service.openAppSettings(), isTrue);
      expect(await service.openLocationSettings(), isFalse);
      expect(platform.calls, ['openApp', 'openLocation']);
    });

    test('galat saat membuka pengaturan menjadi false', () async {
      platform.settingsThrow = true;
      expect(await service.openAppSettings(), isFalse);
    });
  });
}
