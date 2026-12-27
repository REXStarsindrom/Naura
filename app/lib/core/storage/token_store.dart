import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Tempat token login disimpan. Di HP: Keystore Android / Keychain iOS, bukan file biasa.
abstract interface class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

class SecureTokenStore implements TokenStore {
  SecureTokenStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'naura_token';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String token) => _storage.write(key: _key, value: token);

  @override
  Future<void> clear() => _storage.delete(key: _key);
}

final tokenStoreProvider = Provider<TokenStore>((_) => SecureTokenStore());

/// Token yang sedang dipakai ApiClient. Disimpan di memori supaya tiap request tidak menunggu disk.
class SessionToken extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? token) => state = token;
}

final sessionTokenProvider = NotifierProvider<SessionToken, String?>(
  SessionToken.new,
);
