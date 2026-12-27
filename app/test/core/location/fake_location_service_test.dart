import 'package:flutter_test/flutter_test.dart';
import 'package:naura_mobile/core/location/fakes.dart';
import 'package:naura_mobile/core/location/location_service.dart';

DevicePosition at(double lat) => DevicePosition(
  latitude: lat,
  longitude: 107.6,
  timestamp: DateTime.utc(2026, 12, 27, 3),
);

void main() {
  test('alur izin: ditolak lalu diizinkan di dialog', () async {
    final s = FakeLocationService(access: LocationAccess.denied);
    expect(await s.checkAccess(), LocationAccess.denied);
    expect(await s.requestAccess(), LocationAccess.granted);
    expect(await s.checkAccess(), LocationAccess.granted);
    expect(s.requestCalls, 1);
  });

  test('ditolak lalu ditolak lagi (atau permanen) di dialog', () async {
    final s = FakeLocationService(
      access: LocationAccess.denied,
      requestResult: LocationAccess.deniedForever,
    );
    expect(await s.requestAccess(), LocationAccess.deniedForever);
    expect(await s.requestAccess(), LocationAccess.deniedForever);
  });

  test('layanan mati tidak berubah oleh requestAccess', () async {
    final s = FakeLocationService(access: LocationAccess.serviceDisabled);
    expect(await s.requestAccess(), LocationAccess.serviceDisabled);
  });

  test('posisi sekali jalan hanya bila izin ada', () async {
    final s = FakeLocationService(position: at(-6.9));
    expect((await s.currentPosition())!.latitude, -6.9);
    s.access = LocationAccess.denied;
    expect(await s.currentPosition(), isNull);
  });

  test(
    'aliran posisi: emit sampai ke pendengar, tracking mengikuti langganan',
    () async {
      final s = FakeLocationService();
      expect(s.tracking, isFalse);
      final got = <double>[];
      final sub = s
          .positions(
            notification: const TrackingNotification(title: 't', text: 'x'),
          )
          .listen((p) => got.add(p.latitude));
      expect(s.tracking, isTrue);
      expect(s.notifications.single!.title, 't');
      s
        ..emit(at(1))
        ..emit(at(2));
      await Future<void>.delayed(Duration.zero);
      expect(got, [1, 2]);
      await sub.cancel();
      expect(s.tracking, isFalse);
    },
  );

  test('tanpa izin, aliran langsung berisi galat bertipe', () async {
    final s = FakeLocationService(access: LocationAccess.deniedForever);
    await expectLater(
      s.positions(),
      emitsError(
        isA<LocationStreamException>().having(
          (e) => e.reason,
          'reason',
          LocationAccess.deniedForever,
        ),
      ),
    );
  });

  test('emitError muncul sebagai LocationStreamException', () async {
    final s = FakeLocationService();
    final errors = <Object>[];
    final sub = s.positions().listen((_) {}, onError: errors.add);
    s.emitError(LocationAccess.serviceDisabled);
    await Future<void>.delayed(Duration.zero);
    expect(
      (errors.single as LocationStreamException).reason,
      LocationAccess.serviceDisabled,
    );
    await sub.cancel();
  });

  test('pembukaan pengaturan terhitung', () async {
    final s = FakeLocationService();
    await s.openAppSettings();
    await s.openLocationSettings();
    await s.openLocationSettings();
    expect((s.settingsOpened, s.locationSettingsOpened), (1, 2));
  });
}
