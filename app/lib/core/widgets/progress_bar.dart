import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../motion/motion.dart';

/// Bar kuota yang terisi dengan animasi saat pertama tampil dan saat angkanya berubah.
class ProgressBar extends StatelessWidget {
  const ProgressBar({
    super.key,
    required this.current,
    required this.target,
    this.height = 6,
  });

  final int current;
  final int target;
  final double height;

  @override
  Widget build(BuildContext context) {
    final value = target > 0 ? (current / target).clamp(0.0, 1.0) : 0.0;
    return Semantics(
      label: '${(value * 100).round()} persen terkumpul',
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value),
        duration: Motion.scaled(context, const Duration(milliseconds: 900)),
        curve: Motion.settle,
        builder: (context, v, _) => ClipRRect(
          borderRadius: BorderRadius.circular(height),
          child: LinearProgressIndicator(
            value: v,
            minHeight: height,
            color: AppColors.primary,
            backgroundColor: AppColors.primarySoft,
          ),
        ),
      ),
    );
  }
}
