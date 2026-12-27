import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/motion/motion.dart';

/// Potongan 0..1 dari [p] antara [a] dan [b], dengan kurva. Dipakai untuk menjadwalkan beberapa gerakan
/// dalam satu animasi tanpa banyak controller.
double seg(double p, double a, double b, [Curve curve = Curves.easeOutCubic]) =>
    curve.transform(((p - a) / (b - a)).clamp(0.0, 1.0));

/// Memutar animasi sekali saat adegan bergeser ke tengah layar, dan mengembalikannya ke awal
/// setelah adegan benar-benar keluar, supaya kembali ke halaman ini memutarnya lagi.
///
/// [t] adalah posisi halaman relatif ke layar: 0 di tengah, ±1 di luar. Kalau animasi dimatikan
/// di pengaturan HP, adegan langsung tampil di keadaan akhir.
class PlayWhenActive extends StatefulWidget {
  const PlayWhenActive({
    super.key,
    required this.t,
    required this.duration,
    required this.builder,
    this.onComplete,
  });

  final double t;
  final Duration duration;
  final Widget Function(BuildContext context, double progress) builder;
  final VoidCallback? onComplete;

  @override
  State<PlayWhenActive> createState() => _PlayWhenActiveState();
}

class _PlayWhenActiveState extends State<PlayWhenActive>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  bool _played = false;

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onComplete?.call();
    });
    SchedulerBinding.instance.addPostFrameCallback((_) => _sync());
  }

  @override
  void didUpdateWidget(PlayWhenActive old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (!mounted) return;
    if (Motion.reduced(context)) {
      _c.value = 1;
      return;
    }
    final distance = widget.t.abs();
    if (distance < 0.5 && !_played) {
      _played = true;
      _c.forward(from: 0);
    } else if (distance >= 0.999 && _played) {
      _played = false;
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, _) => widget.builder(context, _c.value),
  );
}
