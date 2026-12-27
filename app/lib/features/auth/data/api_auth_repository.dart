import '../../../core/network/api_client.dart';
import '../domain/auth_repository.dart';
import '../domain/auth_user.dart';

class ApiAuthRepository implements AuthRepository {
  const ApiAuthRepository(this._api);

  final ApiClient _api;

  @override
  Future<void> requestOtp(String phone) async {
    try {
      await _api.post('$apiV1/auth/otp/request', {'phone': phone});
    } on ApiException catch (e) {
      throw switch (e.statusCode) {
        422 => const InvalidPhoneException(),
        429 => const TooManyRequestsException(),
        _ => e,
      };
    }
  }

  @override
  Future<AuthSession> verifyOtp(String phone, String code) async {
    try {
      final json = await _api.post('$apiV1/auth/otp/verify', {
        'phone': phone,
        'code': code,
      }) as Map;
      return AuthSession(
        token: json['token'] as String,
        user: userFromJson(json['user'] as Map),
      );
    } on ApiException catch (e) {
      throw switch (e.code) {
        'otp_invalid' => const OtpException(OtpFailure.invalid),
        'otp_expired' => const OtpException(OtpFailure.expired),
        'otp_locked' => const OtpException(OtpFailure.locked),
        _ when e.statusCode == 422 => const OtpException(OtpFailure.invalid),
        _ when e.statusCode == 429 => const TooManyRequestsException(),
        _ => e,
      };
    }
  }

  @override
  Future<AuthUser> me() async =>
      userFromJson(await _api.get('$apiV1/me') as Map);

  @override
  Future<AuthUser> updateProfile({
    required String name,
    required int rtId,
  }) async => userFromJson(
    await _api.patch('$apiV1/me', {'name': name, 'rt_id': rtId}) as Map,
  );

  @override
  Future<List<Rt>> rts() async {
    final json = await _api.get('$apiV1/rts') as List;
    return [for (final r in json) _rtFromJson(r as Map)];
  }

  @override
  Future<void> logout() async {
    await _api.post('$apiV1/logout', const {});
  }

  @override
  Future<void> deleteAccount() async {
    try {
      await _api.delete('$apiV1/me');
    } on ApiException catch (e) {
      if (e.statusCode != 409) rethrow;
      final body = e.body is Map ? e.body as Map : const {};
      final reasons = {
        ?e.code,
        for (final r in body['reasons'] as List? ?? const []) '$r',
      };
      final orders = reasons.contains('account_has_active_participation');
      if (!orders && !reasons.contains('account_wallet_not_empty')) rethrow;
      throw AccountDeletionBlockedException(
        activeOrders: orders,
        balance: (body['balance'] as num?)?.toInt() ?? 0,
      );
    }
  }
}

Rt _rtFromJson(Map j) => Rt(
  id: j['id'] as int,
  name: j['name'] as String,
  kelurahan: j['kelurahan'] as String,
  poskoName: j['posko_name'] as String,
);

AuthUser userFromJson(Map j) => AuthUser(
  id: j['id'] as int,
  phone: j['phone'] as String,
  name: j['name'] as String,
  role: j['role'] as String,
  rt: j['rt'] == null ? null : _rtFromJson(j['rt'] as Map),
  needsProfile: j['needs_profile'] as bool,
);
