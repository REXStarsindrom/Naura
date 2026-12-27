import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../motion/motion.dart';

/// Mengecilkan anak sedikit saat ditekan lalu memantul kembali saat dilepas.
///
/// Memakai [Listener], bukan GestureDetector, jadi tidak ikut berebut gestur:
/// tombol atau InkWell di dalamnya tetap menangani tap, fokus keyboard, dan semantik sendiri.
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.child,
    this.pressedScale = 0.97,
    this.enabled = true,
  });

  final Widget child;
  final double pressedScale;
  final bool enabled;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;
  Timer? _hold;

  // Jeda kecil supaya menggulir daftar tidak membuat kartu berkedip mengecil.
  void _press() {
    _hold?.cancel();
    _hold = Timer(const Duration(milliseconds: 45), () {
      if (mounted) setState(() => _down = true);
    });
  }

  void _release() {
    _hold?.cancel();
    if (_down && mounted) setState(() => _down = false);
  }

  @override
  void dispose() {
    _hold?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = _down && widget.enabled && !Motion.reduced(context);
    return Listener(
      onPointerDown: (_) => _press(),
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _release(),
      child: AnimatedScale(
        scale: active ? widget.pressedScale : 1,
        duration: active ? Motion.fast : Motion.base,
        curve: active ? Curves.easeOut : Motion.spring,
        child: widget.child,
      ),
    );
  }
}
