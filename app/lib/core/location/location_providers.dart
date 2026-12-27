import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/preferences.dart';
import 'geolocator_location_service.dart';
import 'location_service.dart';
import 'map_launcher.dart';
import 'ping_queue.dart';

/// Di test diganti dengan `FakeLocationService` lewat `overrideWithValue`.
final locationServiceProvider = Provider<LocationService>(
  (_) => const GeolocatorLocationService(),
);

final mapLauncherProvider = Provider<MapLauncher>(
  (_) => const UrlMapLauncher(),
);

final pingQueueProvider = Provider<PingQueue>(
  (ref) => PingQueue(ref.watch(sharedPreferencesProvider)),
);
