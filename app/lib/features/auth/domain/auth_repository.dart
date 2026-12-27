import 'auth_user.dart';

enum OtpFailure { invalid, expired, locked }

class OtpException implements Exception {
  const OtpException(this.reason);

  final OtpFailure reason;
}

class InvalidPhoneException implements Exception {
  const InvalidPhoneException();
}

/// Terlalu sering minta kode. Server membatasi per nomor dan per alamat IP.
class TooManyRequestsException implements Exception {
  const TooManyRequestsException();
}

/// Akun belum bisa dihapus (server membalas 409): ada pesanan yang masih berjalan
/// dan/atau saldo dompet belum nol.
class AccountDeletionBlockedException implements Exception {
  const AccountDeletionBlockedException({
    this.activeOrders = false,
    this.balance = 0,
  });

  /// Masih ada ikut-patungan yang dananya ditahan.
  final bool activeOrders;

  /// Saldo dompet saat ditolak, dalam rupiah. Lebih dari nol berarti saldo ikut menghalangi.
  final int balance;
}

abstract interface class AuthRepository {
  Future<void> requestOtp(String phone);
  Future<AuthSession> verifyOtp(String phone, String code);
  Future<AuthUser> me();
  Future<AuthUser> updateProfile({required String name, required int rtId});
  Future<List<Rt>> rts();
  Future<void> logout();

  /// Hapus akun sendiri. Melempar [AccountDeletionBlockedException] bila belum boleh.
  Future<void> deleteAccount();
}
