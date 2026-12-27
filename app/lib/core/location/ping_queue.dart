import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Satu titik lokasi driver yang akan dikirim ke server. Nama kolom JSON mengikuti tabel
/// `location_pings` di rancangan (lat, lng, speed, heading, recorded_at).
class LocationPing {
  const LocationPing({
    required this.lat,
    required this.lng,
    required this.recordedAt,
    this.speed,
    this.heading,
  });

  factory LocationPing.fromJson(Map<String, Object?> json) => LocationPing(
    lat: (json['lat']! as num).toDouble(),
    lng: (json['lng']! as num).toDouble(),
    recordedAt: DateTime.parse(json['recorded_at']! as String),
    speed: (json['speed'] as num?)?.toDouble(),
    heading: (json['heading'] as num?)?.toDouble(),
  );

  final double lat;
  final double lng;

  /// Waktu pengambilan posisi (bukan waktu terkirim), dalam UTC.
  final DateTime recordedAt;
  final double? speed;
  final double? heading;

  Map<String, Object?> toJson() => {
    'lat': lat,
    'lng': lng,
    'speed': speed,
    'heading': heading,
    'recorded_at': recordedAt.toUtc().toIso8601String(),
  };
}

enum PingSendResult {
  /// Diterima server.
  sent,

  /// Ditolak permanen (mis. 422): dibuang dari antrean supaya tidak menyumbat ping di belakangnya.
  rejected,

  /// Gagal sementara (jaringan, 5xx): tetap di antrean, pengiriman berhenti dan diulang nanti.
  failed,
}

typedef PingSender = Future<PingSendResult> Function(LocationPing ping);

/// Antrean ping yang gagal terkirim. Disimpan di `shared_preferences` supaya selamat dari aplikasi
/// yang ditutup, dikirim ulang berurutan dari yang tertua, dan dibatasi ukurannya (yang tertua
/// dibuang lebih dulu: posisi lama paling tidak berguna).
///
/// Semua operasi berjalan satu per satu (antri), jadi `submit` yang datang berdekatan tidak
/// saling menyalip dan urutan kirim selalu urutan ambil.
class PingQueue {
  PingQueue(this._prefs, {this.maxSize = defaultMaxSize})
    : assert(maxSize > 0),
      _items = _load(_prefs) {
    if (_items.length > maxSize) {
      _items.removeRange(0, _items.length - maxSize);
    }
  }

  /// Sekitar 25 menit tanpa sinyal pada ping tiap 5 detik.
  static const defaultMaxSize = 300;
  static const _key = 'location_ping_queue';

  final SharedPreferences _prefs;
  final int maxSize;
  final List<LocationPing> _items;
  Future<void> _tail = Future.value();

  int get length => _items.length;

  /// Salinan antrean, tertua dulu.
  List<LocationPing> get pending => List.unmodifiable(_items);

  /// Kirim [ping] setelah semua yang tertunda. Bila antrean kosong dan kirim langsung sukses,
  /// tidak ada yang ditulis ke disk. Gagal langsung berarti jaringan sedang bermasalah: [ping]
  /// masuk antrean tanpa mencoba lagi sekarang. Bila antrean tidak kosong, [ping] antre di
  /// belakang dan antrean dikirim dari yang tertua.
  Future<void> submit(LocationPing ping, PingSender send) => _serial(() async {
    if (_items.isEmpty) {
      if (await _attempt(send, ping) != PingSendResult.failed) return;
      return _enqueue(ping);
    }
    await _enqueue(ping);
    await _flush(send);
  });

  /// Menambah ke antrean tanpa mengirim.
  Future<void> enqueue(LocationPing ping) => _serial(() => _enqueue(ping));

  /// Mengirim antrean dari yang tertua; berhenti di kegagalan pertama. Mengembalikan jumlah ping
  /// yang keluar dari antrean ([sent] diterima, [rejected] ditolak permanen).
  Future<({int sent, int rejected})> flush(PingSender send) =>
      _serial(() => _flush(send));

  /// Mengosongkan antrean, mis. saat logout supaya ping satu akun tidak terkirim atas nama akun lain.
  Future<void> clear() => _serial(() async {
    _items.clear();
    await _save();
  });

  Future<T> _serial<T>(Future<T> Function() job) {
    final run = _tail.then((_) => job());
    // Satu job yang melempar tidak boleh menyumbat job berikutnya.
    _tail = run.then((_) {}, onError: (_) {});
    return run;
  }

  Future<void> _enqueue(LocationPing ping) async {
    _items.add(ping);
    if (_items.length > maxSize) {
      _items.removeRange(0, _items.length - maxSize);
    }
    await _save();
  }

  Future<({int sent, int rejected})> _flush(PingSender send) async {
    var sent = 0;
    var rejected = 0;
    while (_items.isNotEmpty) {
      final head = _items.first;
      final result = await _attempt(send, head);
      if (result == PingSendResult.failed) break;
      _items.removeAt(0);
      await _save();
      result == PingSendResult.sent ? sent++ : rejected++;
    }
    return (sent: sent, rejected: rejected);
  }

  static Future<PingSendResult> _attempt(
    PingSender send,
    LocationPing ping,
  ) async {
    try {
      return await send(ping);
    } on Exception {
      return PingSendResult.failed;
    }
  }

  Future<void> _save() => _prefs.setStringList(_key, [
    for (final p in _items) jsonEncode(p.toJson()),
  ]);

  /// Entri rusak dilewati, bukan membuat seluruh antrean hilang atau aplikasi gagal mulai.
  static List<LocationPing> _load(SharedPreferences prefs) {
    final out = <LocationPing>[];
    for (final raw in prefs.getStringList(_key) ?? const <String>[]) {
      try {
        out.add(
          LocationPing.fromJson(
            Map<String, Object?>.from(jsonDecode(raw) as Map),
          ),
        );
      } on Object {
        continue;
      }
    }
    return out;
  }
}
