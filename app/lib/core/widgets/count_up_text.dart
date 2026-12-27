import 'package:material_ui/material_ui.dart';

import '../motion/motion.dart';

/// Angka yang berhitung naik ke [value] saat tampil, dan berpindah halus saat berubah.
class CountUpText extends StatelessWidget {
  const CountUpText({
    super.key,
    required this.value,
    required this.format,
    this.style,
    this.duration = const Duration(milliseconds: 900),
  });

  final int value;
  final String Function(int) format;
  final TextStyle? style;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: Motion.scaled(context, duration),
      curve: Motion.settle,
      builder: (context, v, _) =>
          Text(format(v.round()), style: style, semanticsLabel: format(value)),
    );
  }
}
