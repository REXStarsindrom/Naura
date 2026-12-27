import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Diisi di main() setelah SharedPreferences selesai dimuat, supaya pembacaan selanjutnya sinkron.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (_) => throw UnimplementedError(
    'override sharedPreferencesProvider di ProviderScope',
  ),
);
