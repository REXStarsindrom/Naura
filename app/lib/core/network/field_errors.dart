import 'api_client.dart';

/// Galat validasi 422 dari Laravel (`{"errors": {"kolom": ["pesan"]}}`) dengan satu pesan per kolom,
/// supaya layar bisa menaruhnya di bawah kolom yang bersangkutan.
class FieldErrors implements Exception {
  const FieldErrors(this.byField);

  final Map<String, String> byField;

  /// null bila [e] bukan galat validasi.
  static FieldErrors? from(ApiException e) {
    final body = e.body;
    if (e.statusCode != 422 || body is! Map || body['errors'] is! Map) {
      return null;
    }
    final errors = (body['errors'] as Map).cast<String, Object?>();
    return FieldErrors({
      for (final entry in errors.entries)
        if (entry.value is List && (entry.value as List).isNotEmpty)
          entry.key: (entry.value as List).first.toString(),
    });
  }
}
