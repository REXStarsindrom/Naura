import 'package:flutter/services.dart' show PlatformException;
import 'package:url_launcher/url_launcher.dart';

/// Membuka aplikasi peta di HP untuk satu titik ("Buka di aplikasi peta"). Dibuat antarmuka supaya
/// layar bisa diuji tanpa platform.
abstract interface class MapLauncher {
  /// True bila ada aplikasi yang membuka titik itu. False bila koordinat tidak valid atau tidak ada
  /// aplikasi (atau peramban) yang bisa menanganinya.
  Future<bool> openInMaps(double lat, double lng, String label);
}

typedef UrlOpener = Future<bool> Function(Uri url);

Future<bool> _openExternally(Uri url) =>
    launchUrl(url, mode: LaunchMode.externalApplication);

/// Mencoba `geo:` lebih dulu (aplikasi peta apa pun di Android), lalu halaman OpenStreetMap di peramban.
///
/// Tidak memakai `canLaunchUrl`: Android 11+ membutuhkan `<queries>` agar hasilnya benar, dan
/// `launchUrl` sudah memberi tahu bila tidak ada penanganan.
class UrlMapLauncher implements MapLauncher {
  const UrlMapLauncher({this._open = _openExternally});

  final UrlOpener _open;

  @override
  Future<bool> openInMaps(double lat, double lng, String label) async {
    if (!_validCoordinate(lat, lng)) return false;
    for (final url in buildUris(lat, lng, label)) {
      if (await _tryOpen(url)) return true;
    }
    return false;
  }

  Future<bool> _tryOpen(Uri url) async {
    try {
      return await _open(url);
    } on PlatformException {
      // Android: ACTIVITY_NOT_FOUND bila tidak ada aplikasi untuk skema itu.
      return false;
    } on Exception {
      return false;
    }
  }

  static bool _validCoordinate(double lat, double lng) =>
      lat.isFinite &&
      lng.isFinite &&
      lat >= -90 &&
      lat <= 90 &&
      lng >= -180 &&
      lng <= 180;

  /// Urutan percobaan: `geo:`, lalu https.
  static List<Uri> buildUris(double lat, double lng, String label) {
    final at = '${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)}';
    // Kurung adalah pembatas label di skema geo:, jadi dibuang dari label.
    final name = label.replaceAll(RegExp(r'[()]'), ' ').trim();
    final pin = name.isEmpty ? at : '$at(${Uri.encodeComponent(name)})';
    return [
      Uri.parse('geo:$at?q=$pin'),
      Uri.parse(
        'https://www.openstreetmap.org/?mlat=${lat.toStringAsFixed(6)}'
        '&mlon=${lng.toStringAsFixed(6)}#map=17/${lat.toStringAsFixed(6)}/${lng.toStringAsFixed(6)}',
      ),
    ];
  }
}
