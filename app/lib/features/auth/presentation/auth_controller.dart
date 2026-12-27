import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/token_store.dart';
import '../data/api_auth_repository.dart';
import '../domain/auth_repository.dart';
import '../domain/auth_user.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => ApiAuthRepository(ref.watch(apiClientProvider)),
);

/// Pengguna yang sedang masuk, atau null. Data per pengguna (daftar patungan, dompet) menonton ini
/// supaya otomatis dimuat ulang saat berganti akun.
final currentUserIdProvider = Provider<int?>(
  (ref) => ref.watch(authControllerProvider.select((a) => a.value?.id)),
);

/// RT pengguna. Daftar patungan dibatasi per RT di server, jadi harus dimuat ulang saat RT berganti.
final currentRtIdProvider = Provider<int?>(
  (ref) => ref.watch(authControllerProvider.select((a) => a.value?.rt?.id)),
);

final authControllerProvider = AsyncNotifierProvider<AuthController, AuthUser?>(
  AuthController.new,
);

class AuthController extends AsyncNotifier<AuthUser?> {
  bool _booting = true;

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  @override
  Future<AuthUser?> build() async {
    _booting = true;
    // Server menolak token (dicabut atau kedaluwarsa): keluar. Diabaikan saat start,
    // karena build() sendiri yang menangani 401 dari /me.
    ref.listen(unauthorizedSignalProvider, (_, _) {
      if (!_booting) expire();
    });

    try {
      final token = await ref.read(tokenStoreProvider).read();
      if (token == null) return null;

      ref.read(sessionTokenProvider.notifier).set(token);
      try {
        return await _repo.me();
      } on ApiException catch (e) {
        if (e.statusCode != 401) rethrow;
        await _forgetToken();
        return null;
      }
    } finally {
      _booting = false;
    }
  }

  Future<void> requestOtp(String phone) => _repo.requestOtp(phone);

  Future<AuthUser> verifyOtp(String phone, String code) async {
    final session = await _repo.verifyOtp(phone, code);
    await ref.read(tokenStoreProvider).write(session.token);
    ref.read(sessionTokenProvider.notifier).set(session.token);
    state = AsyncData(session.user);
    return session.user;
  }

  Future<void> updateProfile({required String name, required int rtId}) async {
    final user = await _repo.updateProfile(name: name, rtId: rtId);
    state = AsyncData(user);
  }

  Future<void> signOut() async {
    // Cabut token di server kalau bisa. Saat offline tetap keluar di HP ini.
    try {
      await _repo.logout();
    } catch (_) {}
    await expire();
  }

  /// Hapus akun di server, lalu keluar di HP ini (token sudah dicabut server). Gagal = tetap masuk,
  /// termasuk [AccountDeletionBlockedException] saat masih ada pesanan berjalan atau saldo.
  Future<void> deleteAccount() async {
    await _repo.deleteAccount();
    await expire();
  }

  Future<void> expire() async {
    await _forgetToken();
    state = const AsyncData(null);
  }

  Future<void> _forgetToken() async {
    await ref.read(tokenStoreProvider).clear();
    ref.read(sessionTokenProvider.notifier).set(null);
  }
}

final rtsProvider = FutureProvider.autoDispose<List<Rt>>(
  (ref) => ref.watch(authRepositoryProvider).rts(),
);
