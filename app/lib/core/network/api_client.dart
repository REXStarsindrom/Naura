import 'dart:convert';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../storage/token_store.dart';

const _apiUrlOverride = String.fromEnvironment('API_URL');

/// Semua endpoint ada di bawah prefix ini.
const apiV1 = '/api/v1';

/// Ganti dengan `--dart-define=API_URL=http://192.168.x.x:8000` untuk HP asli.
/// Default: emulator Android melihat komputer host di 10.0.2.2.
String get apiBaseUrl {
  if (_apiUrlOverride.isNotEmpty) return _apiUrlOverride;
  return defaultTargetPlatform == TargetPlatform.android
      ? 'http://10.0.2.2:8000'
      : 'http://localhost:8000';
}

/// Respons server dengan status >= 400. [body] adalah JSON hasil decode.
class ApiException implements Exception {
  const ApiException(this.statusCode, this.body);

  final int statusCode;
  final Object? body;

  /// Kode galat dari server, mis. `quota_exceeded`, `otp_invalid`.
  String? get code => body is Map ? (body as Map)['error'] as String? : null;

  @override
  String toString() => 'ApiException($statusCode, $body)';
}

class ApiClient {
  ApiClient({
    http.Client? client,
    String? baseUrl,
    this.token,
    this.onUnauthorized,
  }) : _client = client ?? http.Client(),
       _baseUrl = baseUrl ?? apiBaseUrl;

  static const _timeout = Duration(seconds: 10);
  static const _uploadTimeout = Duration(seconds: 40);

  /// Dibaca setiap request, jadi login dan logout langsung berlaku.
  final String? Function()? token;

  /// Dipanggil saat server menjawab 401 padahal kita membawa token (token dicabut atau kedaluwarsa).
  final void Function()? onUnauthorized;

  final http.Client _client;
  final String _baseUrl;

  /// Accept json wajib: tanpa itu Laravel membalas redirect HTML saat validasi gagal.
  Map<String, String> _headers([Map<String, String>? extra]) {
    final t = token?.call();
    return {
      'accept': 'application/json',
      'content-type': 'application/json',
      if (t != null) 'authorization': 'Bearer $t',
      ...?extra,
    };
  }

  Uri _uri(String path) => Uri.parse('$_baseUrl$path');

  Future<Object?> get(String path) async => _decode(
    await _client.get(_uri(path), headers: _headers()).timeout(_timeout),
  );

  Future<Object?> post(
    String path,
    Object body, {
    Map<String, String>? headers,
    Duration? timeout,
  }) async => _decode(
    await _client
        .post(_uri(path), headers: _headers(headers), body: jsonEncode(body))
        .timeout(timeout ?? _timeout),
  );

  Future<Object?> patch(String path, Object body) async => _decode(
    await _client
        .patch(_uri(path), headers: _headers(), body: jsonEncode(body))
        .timeout(_timeout),
  );

  Future<Object?> delete(String path) async => _decode(
    await _client.delete(_uri(path), headers: _headers()).timeout(_timeout),
  );

  /// Unggah satu berkas (multipart). Batas waktunya lebih longgar: foto lewat sinyal HP butuh lebih lama.
  Future<Object?> postFile(
    String path, {
    required String field,
    required List<int> bytes,
    required String filename,
  }) async {
    final request = http.MultipartRequest('POST', _uri(path))
      ..headers.addAll(_headers()..remove('content-type'))
      ..files.add(
        http.MultipartFile.fromBytes(field, bytes, filename: filename),
      );
    final streamed = await _client.send(request).timeout(_uploadTimeout);
    return _decode(
      await http.Response.fromStream(streamed).timeout(_uploadTimeout),
    );
  }

  Object? _decode(http.Response response) {
    final body = response.bodyBytes.isEmpty
        ? null
        : jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode == 401 && token?.call() != null) {
      onUnauthorized?.call();
    }
    if (response.statusCode >= 400) {
      throw ApiException(response.statusCode, body);
    }
    return body;
  }
}

/// Naik setiap kali server menolak token. AuthController mendengarkan ini dan keluar,
/// jadi core tidak perlu tahu apa-apa soal fitur auth.
class UnauthorizedSignal extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final unauthorizedSignalProvider = NotifierProvider<UnauthorizedSignal, int>(
  UnauthorizedSignal.new,
);

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(
    token: () => ref.read(sessionTokenProvider),
    onUnauthorized: () => ref.read(unauthorizedSignalProvider.notifier).bump(),
  ),
);
