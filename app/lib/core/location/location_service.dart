/// Hasil bertipe dari pemeriksaan atau permintaan akses lokasi. Layar memilih pesan dan tindakan
/// dari nilai ini (mis. [deniedForever] dan [serviceDisabled] butuh tombol ke pengaturan).
enum LocationAccess {
  granted,

  /// Ditolak, tapi dialog izin sistem masih boleh diminta lagi.
  denied,

  /// Ditolak dengan "jangan tanya lagi": hanya bisa diubah dari pengaturan aplikasi.
  deniedForever,

  /// Izin ada, tapi GPS atau layanan lokasi HP mati.
  serviceDisabled,

  /// Status tidak bisa ditentukan atau platform menolak (mis. tanpa Activity, izin sedang diminta).
  unavailable,
}

/// Satu titik posisi perangkat. Sengaja bukan `Position` milik geolocator supaya layar, antrean,
/// dan test tidak bergantung pada plugin.
class DevicePosition {
  const DevicePosition({
    required this.latitude,
    required this.longitude,
    required this.timestamp,
    this.accuracyMeters,
    this.speedMps,
    this.headingDegrees,
  });

  final double latitude;
  final double longitude;
  final DateTime timestamp;

  /// Null bila perangkat tidak melaporkan nilai itu (bukan 0).
  final double? accuracyMeters;
  final double? speedMps;
  final double? headingDegrees;
}

/// Isi notifikasi tetap di Android selama pelacakan berjalan (foreground service). Wajib ada
/// supaya pelacakan tetap hidup saat layar mati; di iOS diabaikan.
class TrackingNotification {
  const TrackingNotification({
    required this.title,
    required this.text,
    this.channelName = 'Pelacakan pengantaran',
    this.keepCpuAwake = true,
  });

  final String title;
  final String text;
  final String channelName;

  /// Wake lock parsial: CPU tetap menyala di layar mati supaya ping sempat terkirim. Boros baterai,
  /// jadi nyalakan hanya selama ada job aktif.
  final bool keepCpuAwake;
}

/// Galat di tengah aliran posisi, dengan sebab bertipe.
class LocationStreamException implements Exception {
  const LocationStreamException(this.reason);

  final LocationAccess reason;

  @override
  String toString() => 'LocationStreamException($reason)';
}

abstract interface class LocationService {
  /// Memeriksa tanpa memunculkan dialog apa pun.
  Future<LocationAccess> checkAccess();

  /// Meminta izin bila perlu. Dialog sistem hanya muncul saat [LocationAccess.denied]; layanan
  /// lokasi yang mati dan penolakan permanen dikembalikan apa adanya, tanpa dialog.
  Future<LocationAccess> requestAccess();

  /// Posisi sekarang sekali jalan, atau null bila tidak bisa didapat (izin, layanan mati, waktu habis).
  Future<DevicePosition?> currentPosition();

  /// Aliran posisi. Berhenti dengan membatalkan langganan. Galat berupa [LocationStreamException].
  /// Dengan [notification], di Android jalan sebagai foreground service (tetap hidup saat layar mati).
  Stream<DevicePosition> positions({
    int distanceFilterMeters = 10,
    TrackingNotification? notification,
  });

  /// Membuka pengaturan aplikasi (untuk [LocationAccess.deniedForever]). False bila gagal dibuka.
  Future<bool> openAppSettings();

  /// Membuka pengaturan lokasi HP (untuk [LocationAccess.serviceDisabled]). False bila gagal dibuka.
  Future<bool> openLocationSettings();
}
