import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:geolocator/geolocator.dart';

import 'location_service.dart';

/// Implementasi nyata di atas `geolocator` 14.2.0.
class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService();

  static const _fixTimeout = Duration(seconds: 15);

  @override
  Future<LocationAccess> checkAccess() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return LocationAccess.serviceDisabled;
      }
      return _fromPermission(await Geolocator.checkPermission());
    } on Exception {
      return LocationAccess.unavailable;
    }
  }

  @override
  Future<LocationAccess> requestAccess() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return LocationAccess.serviceDisabled;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      return _fromPermission(permission);
    } on Exception {
      // PermissionRequestInProgress, PermissionDefinitionsNotFound, ActivityMissing, dan sejenisnya.
      return LocationAccess.unavailable;
    }
  }

  @override
  Future<DevicePosition?> currentPosition() async {
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: _fixTimeout,
        ),
      );
      return _toDevicePosition(p);
    } on Exception {
      // TimeoutException, LocationServiceDisabledException, PermissionDeniedException.
      return null;
    }
  }

  @override
  Stream<DevicePosition> positions({
    int distanceFilterMeters = 10,
    TrackingNotification? notification,
  }) {
    final settings = _settings(distanceFilterMeters, notification);
    return Geolocator.getPositionStream(locationSettings: settings).transform(
      StreamTransformer<Position, DevicePosition>.fromHandlers(
        handleData: (p, sink) => sink.add(_toDevicePosition(p)),
        handleError: (error, stack, sink) =>
            sink.addError(_streamError(error), stack),
      ),
    );
  }

  @override
  Future<bool> openAppSettings() => _safe(Geolocator.openAppSettings);

  @override
  Future<bool> openLocationSettings() => _safe(Geolocator.openLocationSettings);

  static Future<bool> _safe(Future<bool> Function() open) async {
    try {
      return await open();
    } on Exception {
      return false;
    }
  }

  static LocationSettings _settings(
    int distanceFilterMeters,
    TrackingNotification? notification,
  ) {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: distanceFilterMeters,
        foregroundNotificationConfig: notification == null
            ? null
            : ForegroundNotificationConfig(
                notificationTitle: notification.title,
                notificationText: notification.text,
                notificationChannelName: notification.channelName,
                setOngoing: true,
                enableWakeLock: notification.keepCpuAwake,
              ),
      );
    }
    return LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: distanceFilterMeters,
    );
  }

  static LocationAccess _fromPermission(LocationPermission p) => switch (p) {
    LocationPermission.whileInUse ||
    LocationPermission.always => LocationAccess.granted,
    LocationPermission.denied => LocationAccess.denied,
    LocationPermission.deniedForever => LocationAccess.deniedForever,
    LocationPermission.unableToDetermine => LocationAccess.unavailable,
  };

  static Object _streamError(Object error) => switch (error) {
    LocationServiceDisabledException() => const LocationStreamException(
      LocationAccess.serviceDisabled,
    ),
    PermissionDeniedException() => const LocationStreamException(
      LocationAccess.denied,
    ),
    _ => const LocationStreamException(LocationAccess.unavailable),
  };

  static DevicePosition _toDevicePosition(Position p) => DevicePosition(
    latitude: p.latitude,
    longitude: p.longitude,
    timestamp: p.timestamp,
    accuracyMeters: p.hasAccuracy ? p.accuracy : null,
    speedMps: p.hasSpeed ? p.speed : null,
    headingDegrees: p.hasHeading ? p.heading : null,
  );
}
