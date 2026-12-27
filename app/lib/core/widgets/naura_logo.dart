import 'package:material_ui/material_ui.dart';

/// Emblem NAURA dari prototype. Gambar aslinya membawa lengkung mint di bagian atas sebagai latar;
/// di atas gradasi aplikasi lengkung itu tampak seperti potongan pita, jadi hanya bagian daunnya yang dipakai.
class NauraLogo extends StatelessWidget {
  const NauraLogo({super.key, this.size = 76});

  /// Lebar emblem. Tingginya mengikuti bagian daun saja.
  final double size;

  static const _leafFraction = 0.58;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'NAURA',
      image: true,
      child: ExcludeSemantics(
        child: ClipRect(
          child: Align(
            alignment: Alignment.bottomCenter,
            heightFactor: _leafFraction,
            child: Image.asset(
              'assets/images/naura-emblem.png',
              width: size,
              fit: BoxFit.fitWidth,
            ),
          ),
        ),
      ),
    );
  }
}
