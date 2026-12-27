import 'package:material_ui/material_ui.dart';

import '../motion/motion.dart';

/// Muncul dengan fade dan naik sedikit. [index] membuat item daftar masuk berurutan.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.index = 0,
    this.offset = 18,
  });

  final Widget child;
  final int index;
  final double offset;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  static const _stagger = 55;
  late final AnimationController _c;
  late final Animation<double> _t;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    final delay = widget.index.clamp(0, 8) * _stagger;
    final total = Motion.slow.inMilliseconds + delay;
    _c = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: total),
    );
    // Jeda dipasang sebagai bagian dari kurva (Interval), bukan Timer, jadi tidak ada yang tertinggal saat widget dilepas.
    _t = CurvedAnimation(
      parent: _c,
      curve: Interval(delay / total, 1, curve: Motion.settle),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (Motion.reduced(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _t.value.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1 - _t.value) * widget.offset),
          child: child,
        ),
      ),
    );
  }
}
