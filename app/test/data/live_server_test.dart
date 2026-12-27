import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:naura_mobile/core/ids.dart';
import 'package:naura_mobile/core/network/api_client.dart';
import 'package:naura_mobile/features/auth/data/api_auth_repository.dart';
import 'package:naura_mobile/features/auth/domain/auth_repository.dart';
import 'package:naura_mobile/features/patungan/data/api_patungan_repository.dart';
import 'package:naura_mobile/features/patungan/domain/patungan_repository.dart';
import 'package:naura_mobile/features/wallet/data/api_wallet_repository.dart';

/// Menjalankan repository app yang asli ke server Laravel yang hidup. Dilewati kecuali diminta:
///
///   cd server && php artisan migrate:fresh --seed && php artisan serve --port=8123
///   cd app && flutter test test/data/live_server_test.dart --dart-define=LIVE_API=http://127.0.0.1:8123
///
/// Mengubah data server (membuat pengguna, mengikuti patungan): hanya untuk server pengembangan
/// dengan OTP_FIXED_CODE=123456.
const _live = String.fromEnvironment('LIVE_API');

void main() {
  test(
    'alur Ibu dari login sampai ikut patungan, memakai server sungguhan',
    () async {
      HttpOverrides.global = null; // binding uji memblokir jaringan; tes ini memang butuh yang asli
      String? token;
      final api = ApiClient(baseUrl: _live, token: () => token);
      final auth = ApiAuthRepository(api);
      final patungan = ApiPatunganRepository(api);
      final wallet = ApiWalletRepository(api);

      final phone = '+62812${Random().nextInt(90000000) + 10000000}';
      await auth.requestOtp(phone);
      await expectLater(
        auth.verifyOtp(phone, '000000'),
        throwsA(isA<OtpException>()),
      );
      final session = await auth.verifyOtp(phone, '123456');
      token = session.token;
      expect(session.user.needsProfile, isTrue);

      final rts = await auth.rts();
      // Seeder mengisi patungan di RT 05.
      final rt05 = rts.firstWhere((r) => r.name.startsWith('RT 05'));
      final profile = await auth.updateProfile(name: 'Bu Uji', rtId: rt05.id);
      expect(profile.needsProfile, isFalse);

      final list = await patungan.list();
      expect(list, isNotEmpty, reason: 'jalankan migrate:fresh --seed dulu');
      final target = list.firstWhere((p) => p.remaining >= 2);

      await expectLater(
        patungan.join(target.id, 1, idempotencyKey: newIdempotencyKey()),
        throwsA(isA<InsufficientBalanceException>()),
      );

      await wallet.topupSimulated(1000000);
      final key = newIdempotencyKey();
      final first = await patungan.join(target.id, 2, idempotencyKey: key);
      final again = await patungan.join(target.id, 2, idempotencyKey: key);

      expect(again.participationId, first.participationId);
      expect(first.patungan.collectedQty, target.collectedQty + 2);
      expect(first.balance, 1000000 - target.totalFor(2));
      expect(
        (await wallet.info()).balance,
        first.balance,
        reason: 'kunci sama tidak memotong dua kali',
      );

      await expectLater(
        patungan.join(target.id, 1000, idempotencyKey: newIdempotencyKey()),
        throwsA(isA<QuotaExceededException>()),
      );

      final mine = await patungan.myParticipations();
      expect(mine.single.status, 'held');
      expect((await wallet.entries()).map((e) => e.kind), [
        'join',
        'topup_simulated',
      ]);

      await auth.logout();
      await expectLater(auth.me(), throwsA(isA<ApiException>()));
    },
    skip: _live.isEmpty
        ? 'set --dart-define=LIVE_API=http://127.0.0.1:8123'
        : false,
  );
}
