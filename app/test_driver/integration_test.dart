import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

/// Menyimpan screenshot dari HP ke build/e2e/ supaya bisa dilihat setelah tes selesai.
Future<void> main() => integrationDriver(
  onScreenshot: (name, bytes, [args]) async {
    final file = File('build/e2e/$name.png');
    await file.create(recursive: true);
    await file.writeAsBytes(bytes);
    return true;
  },
);
