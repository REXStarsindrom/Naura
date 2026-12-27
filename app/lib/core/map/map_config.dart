/// Tile publik OpenStreetMap, hanya untuk pengembangan. Tanpa subdomain `{s}` (kebijakan tile OSM
/// menyarankan menghindarinya). Produksi: ganti ke penyedia tile atau self-host lewat
/// `--dart-define=MAP_TILE_URL=https://.../{z}/{x}/{y}.png`.
const _defaultTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const _tileUrlOverride = String.fromEnvironment('MAP_TILE_URL');

/// Atribusi wajib ditampilkan untuk data OSM. Bila tile diganti ke penyedia lain, sesuaikan
/// lewat `--dart-define=MAP_ATTRIBUTION=...`.
const _defaultAttribution = '© OpenStreetMap';
const _attributionOverride = String.fromEnvironment('MAP_ATTRIBUTION');

/// Nilai kosong (`--dart-define=MAP_TILE_URL=`) dianggap tidak diisi.
String get mapTileUrl =>
    _tileUrlOverride.isEmpty ? _defaultTileUrl : _tileUrlOverride;

String get mapAttribution =>
    _attributionOverride.isEmpty ? _defaultAttribution : _attributionOverride;

/// Sama dengan `applicationId` Android dan bundle id iOS. Masuk ke header User-Agent permintaan tile.
const mapUserAgentPackageName = 'com.naura.app';
