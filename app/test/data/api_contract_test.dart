import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:naura_mobile/core/network/api_client.dart';
import 'package:naura_mobile/features/auth/data/api_auth_repository.dart';
import 'package:naura_mobile/features/auth/domain/auth_repository.dart';
import 'package:naura_mobile/features/patungan/data/api_open_patungan_repository.dart';
import 'package:naura_mobile/features/patungan/data/api_patungan_repository.dart';
import 'package:naura_mobile/features/patungan/domain/open_patungan.dart';
import 'package:naura_mobile/features/patungan/domain/patungan.dart';
import 'package:naura_mobile/features/patungan/domain/patungan_repository.dart';
import 'package:naura_mobile/features/patungan/domain/payment_options.dart';
import 'package:naura_mobile/features/penjual/data/api_seller_repository.dart';
import 'package:naura_mobile/features/penjual/domain/product.dart';
import 'package:naura_mobile/features/wallet/data/api_wallet_repository.dart';

// Isi JSON di bawah disalin dari jawaban server Laravel yang benar-benar berjalan
// (php artisan serve + curl), bukan dikarang. Kalau server berubah, tes ini yang pecah lebih dulu.
const _patunganJson =
    '{"id":"beras-1","rt_id":2,"name":"Beras","seller":"Penggilingan Sri Rejeki","unit":"kg",'
    '"normal_price":15500,"group_price":13000,"collected_qty":17,"target_qty":25,"status":"open",'
    '"closes_at":"2026-12-29T20:00:00.000000Z","pickup_place":"Rumah Bu Sari","pickup_time":"Sabtu, 09.00\\u201312.00"}';

class Spy {
  final requests = <http.Request>[];
}

ApiClient clientFor(
  Spy spy,
  http.Response Function(http.Request) answer, {
  String? token = 'tok-1',
  void Function()? onUnauthorized,
}) {
  return ApiClient(
    client: MockClient((req) async {
      spy.requests.add(req);
      return answer(req);
    }),
    baseUrl: 'http://srv.test',
    token: () => token,
    onUnauthorized: onUnauthorized,
  );
}

http.Response json(int status, String body) =>
    http.Response(body, status, headers: {'content-type': 'application/json'});

void main() {
  group('ApiClient', () {
    test(
      'selalu kirim Accept json dan Bearer, memakai prefix /api/v1',
      () async {
        final spy = Spy();
        await clientFor(spy, (_) => json(200, '[]')).get('$apiV1/patungan');

        final r = spy.requests.single;
        expect(r.url.toString(), 'http://srv.test/api/v1/patungan');
        expect(r.headers['accept'], 'application/json');
        expect(r.headers['authorization'], 'Bearer tok-1');
      },
    );

    test('tanpa token tidak mengirim header Authorization', () async {
      final spy = Spy();
      await clientFor(spy, (_) => json(200, '{}'), token: null).get('/x');
      expect(spy.requests.single.headers.containsKey('authorization'), isFalse);
    });

    test(
      '401 dengan token memanggil onUnauthorized, tanpa token tidak',
      () async {
        var calls = 0;
        final spy = Spy();
        final withToken = clientFor(
          spy,
          (_) => json(401, '{"message":"Unauthenticated."}'),
          onUnauthorized: () => calls++,
        );
        await expectLater(
          withToken.get('/me'),
          throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'status', 401),
          ),
        );
        expect(calls, 1);

        final noToken = clientFor(
          spy,
          (_) => json(401, '{"message":"x"}'),
          token: null,
          onUnauthorized: () => calls++,
        );
        await expectLater(
          noToken.post('/auth/otp/verify', {}),
          throwsA(isA<ApiException>()),
        );
        expect(calls, 1, reason: 'login yang gagal bukan sesi yang dicabut');
      },
    );

    test('ApiException.code membaca field error', () {
      expect(
        const ApiException(409, {
          'error': 'quota_exceeded',
          'remaining': 3,
        }).code,
        'quota_exceeded',
      );
      expect(const ApiException(500, 'bukan json map').code, isNull);
    });
  });

  group('ApiPatunganRepository', () {
    test(
      'list: membaca bentuk JSON server, closes_at dibaca sebagai waktu UTC',
      () async {
        final spy = Spy();
        final repo = ApiPatunganRepository(
          clientFor(spy, (_) => json(200, '[$_patunganJson]')),
        );

        final items = await repo.list();

        expect(spy.requests.single.method, 'GET');
        expect(spy.requests.single.url.path, '/api/v1/patungan');
        final p = items.single;
        expect(p.id, 'beras-1');
        expect(p.groupPrice, 13000);
        expect(p.collectedQty, 17);
        expect(p.targetQty, 25);
        expect(p.status, PatunganStatus.open);
        expect(p.closesAt, DateTime.utc(2026, 12, 29, 20));
        expect(p.pickupTime, 'Sabtu, 09.00–12.00');
      },
    );

    test('join: path, body, header Idempotency-Key, dan membaca respons', () async {
      final spy = Spy();
      final repo = ApiPatunganRepository(
        clientFor(
          spy,
          (_) => json(
            200,
            '{"participation":{"id":1,"qty":2,"amount":26000,"status":"held"},"patungan":$_patunganJson,"balance":74000}',
          ),
        ),
      );

      final r = await repo.join(
        'beras-1',
        2,
        idempotencyKey: 'abcdef1234567890abcdef1234567890',
      );

      final req = spy.requests.single;
      expect(req.method, 'POST');
      expect(req.url.path, '/api/v1/patungan/beras-1/join');
      expect(
        req.headers['Idempotency-Key'] ?? req.headers['idempotency-key'],
        'abcdef1234567890abcdef1234567890',
      );
      // Dompet dikirim eksplisit: server tidak perlu menebak metodenya.
      expect(jsonDecode(req.body), {'qty': 2, 'payment_method': 'wallet'});
      expect(r.participationId, 1);
      expect(r.paymentMethod, PaymentMethod.wallet);
      expect(r.amount, 26000);
      expect(r.balance, 74000);
      expect(r.patungan.collectedQty, 17);
    });

    test('buka patungan: path, body, dan header Idempotency-Key', () async {
      final spy = Spy();
      await ApiOpenPatunganRepository(
        clientFor(spy, (_) => json(201, _patunganJson)),
      ).open(
        OpenPatunganInput(
          productId: 1,
          targetQty: 20,
          groupPrice: 13000,
          closesAt: DateTime.utc(2026, 12, 30, 3),
        ),
        idempotencyKey: 'kunci-buka-1',
      );

      final req = spy.requests.single;
      expect((req.method, req.url.path), ('POST', '/api/v1/patungan'));
      expect(req.headers['Idempotency-Key'], 'kunci-buka-1');
      expect(jsonDecode(req.body), {
        'product_id': 1,
        'target_qty': 20,
        'group_price': 13000,
        'closes_at': '2026-12-30T03:00:00.000Z',
      });
    });

    test('tambah barang: path dan header Idempotency-Key', () async {
      final spy = Spy();
      await ApiSellerRepository(
        clientFor(
          spy,
          (_) => json(
            201,
            '{"id":1,"name":"Gula","unit":"kg","normal_price":18000,"group_price":16000,"image_url":null,"active":true,"seller":"Toko"}',
          ),
        ),
      ).create(
        const ProductInput(
          name: 'Gula',
          unit: 'kg',
          normalPrice: 18000,
          groupPrice: 16000,
          active: true,
        ),
        idempotencyKey: 'kunci-barang-1',
      );

      final req = spy.requests.single;
      expect((req.method, req.url.path), ('POST', '/api/v1/seller/products'));
      expect(req.headers['Idempotency-Key'], 'kunci-barang-1');
    });

    test('join: 409 quota_exceeded membawa sisa kuota', () async {
      final repo = ApiPatunganRepository(
        clientFor(
          Spy(),
          (_) => json(409, '{"error":"quota_exceeded","remaining":3}'),
        ),
      );
      await expectLater(
        repo.join('beras-1', 5, idempotencyKey: 'abcdefgh1'),
        throwsA(
          isA<QuotaExceededException>().having(
            (e) => e.remaining,
            'remaining',
            3,
          ),
        ),
      );
    });

    test('join: 409 patungan_closed', () async {
      final repo = ApiPatunganRepository(
        clientFor(Spy(), (_) => json(409, '{"error":"patungan_closed"}')),
      );
      await expectLater(
        repo.join('beras-1', 1, idempotencyKey: 'abcdefgh1'),
        throwsA(isA<PatunganClosedException>()),
      );
    });

    test('join: 422 insufficient_balance membawa saldo dan kebutuhan', () async {
      final repo = ApiPatunganRepository(
        clientFor(
          Spy(),
          (_) => json(
            422,
            '{"error":"insufficient_balance","balance":74000,"needed":275000}',
          ),
        ),
      );
      await expectLater(
        repo.join('telur-1', 10, idempotencyKey: 'abcdefgh1'),
        throwsA(
          isA<InsufficientBalanceException>().having(
            (e) => e.needed - e.balance,
            'kurang',
            201000,
          ),
        ),
      );
    });

    test(
      'join: galat lain (500) tetap ApiException, tidak disamarkan',
      () async {
        final repo = ApiPatunganRepository(
          clientFor(Spy(), (_) => json(500, '{"message":"Server Error"}')),
        );
        await expectLater(
          repo.join('beras-1', 1, idempotencyKey: 'abcdefgh1'),
          throwsA(isA<ApiException>()),
        );
      },
    );

    test('myParticipations: membaca status, waktu, dan patungan di dalamnya', () async {
      final repo = ApiPatunganRepository(
        clientFor(
          Spy(),
          (_) => json(
            200,
            '[{"id":1,"qty":2,"amount":26000,"status":"held","created_at":"2026-12-27T07:52:44.000000Z","patungan":$_patunganJson}]',
          ),
        ),
      );
      final list = await repo.myParticipations();
      expect(list.single.status, 'held');
      expect(list.single.patungan.name, 'Beras');
      expect(list.single.createdAt, DateTime.utc(2026, 12, 27, 7, 52, 44));
    });
  });

  group('ApiAuthRepository', () {
    const userJson =
        '{"id":1,"phone":"+6281234500001","name":"","role":"warga","rt":null,"needs_profile":true}';

    test(
      'verifyOtp: membaca token dan pengguna yang belum punya profil',
      () async {
        final spy = Spy();
        final repo = ApiAuthRepository(
          clientFor(
            spy,
            (_) => json(200, '{"token":"1|abc","user":$userJson}'),
            token: null,
          ),
        );
        final s = await repo.verifyOtp('+6281234500001', '123456');
        expect(spy.requests.single.url.path, '/api/v1/auth/otp/verify');
        expect(jsonDecode(spy.requests.single.body), {
          'phone': '+6281234500001',
          'code': '123456',
        });
        expect(s.token, '1|abc');
        expect(s.user.needsProfile, isTrue);
        expect(s.user.rt, isNull);
      },
    );

    test('verifyOtp: kode salah, kedaluwarsa, terkunci, dibatasi', () async {
      Future<Object?> failWith(int status, String body) async {
        final repo = ApiAuthRepository(
          clientFor(Spy(), (_) => json(status, body), token: null),
        );
        try {
          await repo.verifyOtp('+6281234500001', '000000');
        } catch (e) {
          return e;
        }
        return null;
      }

      expect(
        await failWith(422, '{"error":"otp_invalid"}'),
        isA<OtpException>().having(
          (e) => e.reason,
          'reason',
          OtpFailure.invalid,
        ),
      );
      expect(
        await failWith(422, '{"error":"otp_expired"}'),
        isA<OtpException>().having(
          (e) => e.reason,
          'reason',
          OtpFailure.expired,
        ),
      );
      expect(
        await failWith(429, '{"error":"otp_locked"}'),
        isA<OtpException>().having(
          (e) => e.reason,
          'reason',
          OtpFailure.locked,
        ),
      );
      expect(
        await failWith(429, '{"message":"Too Many Attempts."}'),
        isA<TooManyRequestsException>(),
      );
    });

    test('requestOtp: 422 nomor tidak valid, 429 terlalu sering', () async {
      Future<Object?> failWith(int status) async {
        final repo = ApiAuthRepository(
          clientFor(Spy(), (_) => json(status, '{"message":"x"}'), token: null),
        );
        try {
          await repo.requestOtp('+62');
        } catch (e) {
          return e;
        }
        return null;
      }

      expect(await failWith(422), isA<InvalidPhoneException>());
      expect(await failWith(429), isA<TooManyRequestsException>());
    });

    test('updateProfile dan rts membaca bentuk server', () async {
      const rt =
          '{"id":2,"name":"RT 05 \\/ RW 03","kelurahan":"Tegallega","posko_name":"Posko RT 05","posko_lat":-6.9339,"posko_lng":107.6047}';
      final spy = Spy();
      final repo = ApiAuthRepository(
        clientFor(spy, (req) {
          if (req.method == 'PATCH') {
            return json(
              200,
              '{"id":1,"phone":"+6281234500001","name":"Bu Sari","role":"warga","rt":$rt,"needs_profile":false}',
            );
          }
          return json(200, '[$rt]');
        }),
      );

      final user = await repo.updateProfile(name: 'Bu Sari', rtId: 2);
      expect(jsonDecode(spy.requests.single.body), {
        'name': 'Bu Sari',
        'rt_id': 2,
      });
      expect(user.needsProfile, isFalse);
      expect(user.rt!.name, 'RT 05 / RW 03');

      final rts = await repo.rts();
      expect(rts.single.poskoName, 'Posko RT 05');
    });
  });

  group('ApiWalletRepository', () {
    test('info, entries, dan topup memakai path dan bentuk server', () async {
      final spy = Spy();
      final repo = ApiWalletRepository(
        clientFor(spy, (req) {
          return switch (req.url.path) {
            '/api/v1/wallet' => json(
              200,
              '{"balance":74000,"can_topup_simulated":true}',
            ),
            '/api/v1/wallet/entries' => json(
              200,
              '[{"id":2,"amount":-26000,"kind":"join","created_at":"2026-12-27T07:52:44.000000Z"},'
              '{"id":1,"amount":100000,"kind":"topup_simulated","created_at":"2026-12-27T07:52:44.000000Z"}]',
            ),
            _ => json(200, '{"balance":174000}'),
          };
        }),
      );

      final info = await repo.info();
      expect(info.balance, 74000);
      expect(info.canTopupSimulated, isTrue);

      final entries = await repo.entries();
      expect(entries.map((e) => e.amount), [-26000, 100000]);
      expect(entries.first.kind, 'join');

      await repo.topupSimulated(100000);
      final topup = spy.requests.last;
      expect(topup.method, 'POST');
      expect(topup.url.path, '/api/v1/wallet/topup');
      expect(jsonDecode(topup.body), {'amount': 100000});
    });
  });
}
