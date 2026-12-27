import 'package:material_ui/material_ui.dart';

/// Latar gradasi mint ke krem yang sama dengan layar masuk di prototype.
class MintBackdrop extends StatelessWidget {
  const MintBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFD5EDE0), Color(0xFFF2F8F4), Color(0xFFFAFBF9)],
          stops: [0, 0.36, 1],
        ),
      ),
      child: child,
    );
  }
}
