import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/storage/preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      // Riverpod 3 mengulang provider yang gagal sampai 10 kali: pengguna menatap spinner berpuluh detik
      // saat server mati. Di sini gagal langsung tampil dengan tombol "Coba lagi".
      retry: (_, _) => null,
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const NauraApp(),
    ),
  );
}
