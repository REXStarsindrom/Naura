import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';

enum NauraMarkerKind {
  posko('Posko', Icons.storefront_rounded),
  rumah('Rumah', Icons.home_rounded),
  driver('Mitra antar', Icons.two_wheeler_rounded);

  const NauraMarkerKind(this.noun, this.icon);

  /// Dibacakan pembaca layar di depan [NauraMapMarker.label].
  final String noun;
  final IconData icon;
}

/// Satu titik di [NauraMap]. [id] membedakan titik yang sama antar-rebuild: marker driver yang
/// berpindah dengan id sama meluncur halus ke posisi baru, bukan lompat.
class NauraMapMarker {
  const NauraMapMarker({
    required this.id,
    required this.kind,
    required this.point,
    required this.label,
  });

  final String id;
  final NauraMarkerKind kind;
  final LatLng point;
  final String label;
}

/// Sisi marker. Bukan target sentuh (marker belum bisa diketuk), jadi tidak terikat 44px.
const nauraMarkerSize = 40.0;

class NauraMarkerPin extends StatelessWidget {
  const NauraMarkerPin(this.marker, {super.key});

  final NauraMapMarker marker;

  @override
  Widget build(BuildContext context) {
    // Pembeda utama adalah ikon dan label, bukan warna saja. Isi dan ikon dipilih agar kontras >= 3:1.
    final (fill, iconColor) = switch (marker.kind) {
      NauraMarkerKind.posko => (AppColors.primary, AppColors.textOnPrimary),
      NauraMarkerKind.rumah => (AppColors.surface, AppColors.primary),
      NauraMarkerKind.driver => (AppColors.accentOrange, AppColors.textPrimary),
    };
    return Semantics(
      label: '${marker.kind.noun}, ${marker.label}',
      image: true,
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            shape: BoxShape.circle,
            // Cincin putih memisahkan marker dari tile; tanpa bayangan (AppShadows.card hanya untuk kartu).
            border: Border.all(
              color: marker.kind == NauraMarkerKind.rumah
                  ? AppColors.primary
                  : AppColors.surface,
              width: 3,
            ),
          ),
          child: Icon(marker.kind.icon, size: 20, color: iconColor),
        ),
      ),
    );
  }
}
