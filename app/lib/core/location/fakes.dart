import 'dart:async';

import 'location_service.dart';
import 'map_launcher.dart';

/// Lokasi palsu untuk test (dan pengembangan tanpa GPS): izin dan posisi diatur dari luar, posisi
/// dikirim lewat [emit]. Tidak menyentuh plugin.
class FakeLocationService implements LocationService {
  FakeLocationService({
    this.access = LocationAccess.granted,
    this.requestResult = LocationAccess.granted,
    this.position,
  });

  /// Keadaan akses sekarang. Hanya [LocationAccess.denied] yang bisa berubah lewat [requestAccess].
  LocationAccess access;

  /// Hasil dialog izin bila [access] masih [LocationAccess.denied].
  LocationAccess requestResult;

  /// Jawaban [currentPosition].
  DevicePosition? position;

  var requestCalls = 0;
  var settingsOpened = 0;
  var locationSettingsOpened = 0;
  final notifications = <TrackingNotification?>[];

  late final _controller = StreamController<DevicePosition>.broadcast(
    onListen: () => _listeners++,
    onCancel: () => _listeners--,
  );
  var _listeners = 0;

  /// Ada yang sedang mendengarkan [positions] (pelacakan sedang berjalan).
  bool get tracking => _listeners > 0;

  void emit(DevicePosition p) => _controller.add(p);

  void emitError(LocationAccess reason) =>
      _controller.addError(LocationStreamException(reason));

  @override
  Future<LocationAccess> checkAccess() async => access;

  @override
  Future<LocationAccess> requestAccess() async {
    requestCalls++;
    if (access == LocationAccess.denied) access = requestResult;
    return access;
  }

  @override
  Future<DevicePosition?> currentPosition() async =>
      access == LocationAccess.granted ? position : null;

  @override
  Stream<DevicePosition> positions({
    int distanceFilterMeters = 10,
    TrackingNotification? notification,
  }) {
    notifications.add(notification);
    if (access != LocationAccess.granted) {
      return Stream.error(LocationStreamException(access));
    }
    return _controller.stream;
  }

  @override
  Future<bool> openAppSettings() async {
    settingsOpened++;
    return true;
  }

  @override
  Future<bool> openLocationSettings() async {
    locationSettingsOpened++;
    return true;
  }
}

class FakeMapLauncher implements MapLauncher {
  FakeMapLauncher({this.result = true});

  /// Jawaban [openInMaps].
  bool result;
  final opened = <({double lat, double lng, String label})>[];

  @override
  Future<bool> openInMaps(double lat, double lng, String label) async {
    opened.add((lat: lat, lng: lng, label: label));
    return result;
  }
}
