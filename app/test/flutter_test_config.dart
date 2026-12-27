import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

/// Dijalankan Flutter sekali sebelum setiap berkas test: font asli harus siap sebelum test pertama.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await loadRealFonts();
  await testMain();
}
