import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:naura_mobile/core/location/ping_queue.dart';
import 'package:shared_preferences/shared_preferences.dart';

LocationPing ping(int n, {double? speed}) => LocationPing(
  lat: -6.9 + n / 1000,
  lng: 107.6,
  recordedAt: DateTime.utc(2026, 12, 27, 3, 0, n),
  speed: speed,
);

/// Pengirim palsu: mencatat ping yang diterima server dan menjawab dari [script] satu per satu
/// (kosong berarti sukses).
class Server {
  final received = <int>[];
  final script = <Object>[];
  var calls = 0;

  int _n(LocationPing p) => p.recordedAt.second;

  Future<PingSendResult> call(LocationPing p) async {
    calls++;
    final next = script.isEmpty ? PingSendResult.sent : script.removeAt(0);
    if (next is Exception) throw next;
    if (next == PingSendResult.sent) received.add(_n(p));
    return next as PingSendResult;
  }
}

Future<SharedPreferences> freshPrefs([Map<String, Object> seed = const {}]) {
  SharedPreferences.setMockInitialValues(seed);
  return SharedPreferences.getInstance();
}

void main() {
  test('LocationPing: JSON memakai nama kolom location_pings dan bisa dibaca balik', () {
    final json = ping(7, speed: 3.5).toJson();
    expect(json.keys, ['lat', 'lng', 'speed', 'heading', 'recorded_at']);
    expect(json['recorded_at'], '2026-12-27T03:00:07.000Z');
    final back = LocationPing.fromJson(json);
    expect(back.lat, ping(7).lat);
    expect(back.speed, 3.5);
    expect(back.heading, isNull);
    expect(back.recordedAt, ping(7).recordedAt);
  });

  group('submit', () {
    test('antrean kosong dan kirim sukses: tidak ada yang disimpan', () async {
      final prefs = await freshPrefs();
      final q = PingQueue(prefs);
      final s = Server();
      await q.submit(ping(1), s.call);
      expect(s.received, [1]);
      expect(q.length, 0);
      expect(prefs.getStringList('location_ping_queue'), isNull);
    });

    test(
      'gagal langsung: masuk antrean dan tidak diulang detik itu juga',
      () async {
        final prefs = await freshPrefs();
        final q = PingQueue(prefs);
        final s = Server()..script.add(PingSendResult.failed);
        await q.submit(ping(1), s.call);
        expect(
          s.calls,
          1,
          reason: 'jaringan sedang gagal, jangan menembak dua kali',
        );
        expect(q.pending.map((p) => p.recordedAt.second), [1]);
        expect(prefs.getStringList('location_ping_queue'), hasLength(1));
      },
    );

    test('ping baru mengantre di belakang yang tertunda, terkirim berurutan dari yang tertua', () async {
      final q = PingQueue(await freshPrefs());
      final s = Server()..script.add(PingSendResult.failed);
      await q.submit(ping(1), s.call);
      await q.enqueue(ping(2));
      await q.submit(ping(3), s.call);
      expect(s.received, [1, 2, 3]);
      expect(q.length, 0);
    });

    test(
      'berhenti di kegagalan pertama; sisanya tetap dan urutannya terjaga',
      () async {
        final q = PingQueue(await freshPrefs());
        for (final n in [1, 2, 3]) {
          await q.enqueue(ping(n));
        }
        final s = Server()
          ..script.addAll([PingSendResult.sent, PingSendResult.failed]);
        final r = await q.flush(s.call);
        expect(r, (sent: 1, rejected: 0));
        expect(s.received, [1]);
        expect(q.pending.map((p) => p.recordedAt.second), [2, 3]);
        expect(s.calls, 2, reason: 'tidak mencoba 3 setelah 2 gagal');

        final r2 = await q.flush(s.call);
        expect(r2, (sent: 2, rejected: 0));
        expect(s.received, [1, 2, 3]);
      },
    );

    test(
      'ping yang ditolak permanen dibuang, tidak menyumbat yang di belakangnya',
      () async {
        final q = PingQueue(await freshPrefs());
        for (final n in [1, 2, 3]) {
          await q.enqueue(ping(n));
        }
        final s = Server()..script.add(PingSendResult.rejected);
        final r = await q.flush(s.call);
        expect(r, (sent: 2, rejected: 1));
        expect(s.received, [2, 3]);
        expect(q.length, 0);
      },
    );

    test(
      'pengirim yang melempar Exception dianggap gagal: ping tidak hilang',
      () async {
        final q = PingQueue(await freshPrefs());
        await q.enqueue(ping(1));
        final s = Server()..script.add(Exception('timeout'));
        await q.flush(s.call);
        expect(q.length, 1);
        await q.flush(s.call);
        expect(q.length, 0);
        expect(s.received, [1]);
      },
    );

    test('submit yang datang berdekatan tidak saling menyalip', () async {
      final q = PingQueue(await freshPrefs());
      final order = <int>[];
      final gate = Completer<void>();
      Future<PingSendResult> slowFirst(LocationPing p) async {
        if (p.recordedAt.second == 1) await gate.future;
        order.add(p.recordedAt.second);
        return PingSendResult.sent;
      }

      final a = q.submit(ping(1), slowFirst);
      final b = q.submit(ping(2), slowFirst);
      final c = q.submit(ping(3), slowFirst);
      await Future<void>.delayed(Duration.zero);
      expect(order, isEmpty, reason: 'ping 2 dan 3 menunggu ping 1');
      gate.complete();
      await Future.wait([a, b, c]);
      expect(order, [1, 2, 3]);
    });

    test(
      'satu job yang melempar Error tidak menyumbat antrean job berikutnya',
      () async {
        final q = PingQueue(await freshPrefs());
        await expectLater(
          q.submit(ping(1), (_) => throw StateError('bug pengirim')),
          throwsStateError,
        );
        final s = Server();
        await q.submit(ping(2), s.call);
        expect(s.received, [2]);
      },
    );
  });

  group('penyimpanan', () {
    test('selamat dari aplikasi yang ditutup: antrean baru membaca yang tersimpan, urutan sama', () async {
      final prefs = await freshPrefs();
      final first = PingQueue(prefs);
      await first.enqueue(ping(1, speed: 2));
      await first.enqueue(ping(2));

      final reopened = PingQueue(prefs);
      expect(reopened.pending.map((p) => p.recordedAt.second), [1, 2]);
      expect(reopened.pending.first.speed, 2);
    });

    test('yang sudah terkirim ikut hilang dari penyimpanan', () async {
      final prefs = await freshPrefs();
      final q = PingQueue(prefs);
      await q.enqueue(ping(1));
      await q.enqueue(ping(2));
      await q.flush(Server().call);
      expect(PingQueue(prefs).length, 0);
    });

    test(
      'dibatasi ukurannya: yang tertua dibuang, yang terbaru dipertahankan',
      () async {
        final prefs = await freshPrefs();
        final q = PingQueue(prefs, maxSize: 3);
        for (var n = 1; n <= 5; n++) {
          await q.enqueue(ping(n));
        }
        expect(q.pending.map((p) => p.recordedAt.second), [3, 4, 5]);
        expect(PingQueue(prefs, maxSize: 3).length, 3);
      },
    );

    test('batas yang lebih kecil dari isi tersimpan memangkas yang tertua saat dibuka', () async {
      final prefs = await freshPrefs();
      final q = PingQueue(prefs);
      for (var n = 1; n <= 5; n++) {
        await q.enqueue(ping(n));
      }
      expect(
        PingQueue(prefs, maxSize: 2).pending.map((p) => p.recordedAt.second),
        [4, 5],
      );
    });

    test('entri rusak dilewati, entri sehat tetap terbaca', () async {
      final prefs = await freshPrefs({
        'location_ping_queue': [
          'bukan json',
          '{"lat": "x"}',
          '{"lat": -6.9, "lng": 107.6, "recorded_at": "2026-12-27T03:00:09.000Z"}',
        ],
      });
      final q = PingQueue(prefs);
      expect(q.pending.map((p) => p.recordedAt.second), [9]);
    });

    test('clear mengosongkan antrean dan penyimpanan', () async {
      final prefs = await freshPrefs();
      final q = PingQueue(prefs);
      await q.enqueue(ping(1));
      await q.clear();
      expect(q.length, 0);
      expect(PingQueue(prefs).length, 0);
    });
  });
}
