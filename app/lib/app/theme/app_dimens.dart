import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

abstract final class AppRadius {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double pill = 999;
}

abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
}

abstract final class AppShadows {
  /// Satu-satunya bayangan di aplikasi: tanda bahwa kartu bisa diketuk, bukan dekorasi.
  static final card = [
    BoxShadow(
      color: AppColors.primaryDark.withValues(alpha: 0.07),
      blurRadius: 14,
      offset: const Offset(0, 5),
    ),
  ];
}
