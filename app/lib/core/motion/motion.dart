import 'package:material_ui/material_ui.dart';

/// Satu sumber untuk durasi dan kurva, supaya seluruh aplikasi bergerak dengan irama yang sama.
abstract final class Motion {
  static const fast = Duration(milliseconds: 140);
  static const base = Duration(milliseconds: 280);
  static const slow = Duration(milliseconds: 560);

  /// Cepat di awal lalu mendarat halus, mirip kurva pegas iOS.
  static const Curve settle = Cubic(0.22, 1.0, 0.36, 1.0);

  /// Sedikit melewati target lalu kembali, untuk umpan balik sentuhan.
  static const Curve spring = Curves.easeOutBack;

  /// Pengguna mematikan animasi di pengaturan HP: semua gerak harus langsung ke keadaan akhir.
  static bool reduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  static Duration scaled(BuildContext context, Duration d) =>
      reduced(context) ? Duration.zero : d;
}
