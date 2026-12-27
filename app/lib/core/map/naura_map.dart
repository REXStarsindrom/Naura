import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_dimens.dart';
import '../motion/motion.dart';
import 'map_config.dart';
import 'naura_map_marker.dart';

export 'naura_map_marker.dart' show NauraMapMarker, NauraMarkerKind;

/// Pusat cadangan saat belum ada titik sama sekali: Tegallega, Bandung (RT contoh di data awal).
const defaultMapCenter = LatLng(-6.9395, 107.6063);

const _glideDuration = Duration(milliseconds: 900);
const _minZoom = 3.0;
const _maxZoom = 19.0;

/// Peta dasar NAURA: tile OSM, marker (posko, rumah, driver), satu garis rute, dan kontrol zoom.
///
/// - Kamera menyesuaikan diri ke semua titik di awal dan setiap kali himpunan id marker berubah.
///   Posisi marker yang hanya bergeser (driver berjalan) tidak menggeser kamera, supaya pengguna yang
///   sedang menggeser peta tidak ditarik balik. Tombol "Tampilkan semua titik" memanggilnya kembali.
/// - Marker driver dengan id yang sama meluncur ke posisi barunya. Saat animasi dimatikan di HP
///   (reduced motion) semua gerak kamera dan marker langsung ke keadaan akhir.
/// - Tile gagal dimuat tidak merusak layar: marker dan rute tetap tampil, dan muncul keterangan
///   jujur dengan tombol "Muat ulang peta".
class NauraMap extends StatefulWidget {
  const NauraMap({
    super.key,
    this.markers = const [],
    this.route = const [],
    this.fallbackCenter = defaultMapCenter,
    this.overlayPadding = EdgeInsets.zero,
    this.semanticLabel = 'Peta',
    this.tileUrl,
    this.tileProvider,
  });

  final List<NauraMapMarker> markers;

  /// Titik-titik garis rute berurutan. Kosong berarti tanpa garis.
  final List<LatLng> route;

  /// Dipakai hanya bila [markers] dan [route] kosong.
  final LatLng fallbackCenter;

  /// Ruang yang ditutup widget lain di atas peta (mis. panel geser di bawah). Kontrol, atribusi,
  /// dan ruang pas-kamera bergeser menjauhi area itu.
  final EdgeInsets overlayPadding;

  final String semanticLabel;

  /// Bawaan: [mapTileUrl] (konfigurasi `--dart-define=MAP_TILE_URL`).
  final String? tileUrl;

  /// Untuk test (tanpa jaringan). Bawaan: pemuat jaringan flutter_map dengan cache disk.
  final TileProvider? tileProvider;

  @override
  State<NauraMap> createState() => _NauraMapState();
}

class _NauraMapState extends State<NauraMap> with TickerProviderStateMixin {
  final _controller = MapController();
  final _reset = StreamController<void>.broadcast();
  final _tilesFailed = ValueNotifier(false);
  late final AnimationController _cameraAnim;
  late final AnimationController _glide;

  LatLng _camFrom = defaultMapCenter;
  LatLng _camTo = defaultMapCenter;
  double _zoomFrom = 0;
  double _zoomTo = 0;

  // Posisi tampil marker driver: dari [_glideFrom] ke [_glideTo] sepanjang [_glide].
  var _glideFrom = <String, LatLng>{};
  var _glideTo = <String, LatLng>{};

  @override
  void initState() {
    super.initState();
    _cameraAnim = AnimationController(vsync: this)..addListener(_onCameraTick);
    _glide = AnimationController(vsync: this, duration: _glideDuration);
    _syncGlideTargets(animate: false);
  }

  @override
  void didUpdateWidget(NauraMap old) {
    super.didUpdateWidget(old);
    _syncGlideTargets(animate: !Motion.reduced(context));
    if (_fitSignature(old) != _fitSignature(widget)) {
      // Setelah frame ini, supaya ukuran peta sudah diketahui.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _fitAll();
      });
    }
  }

  @override
  void dispose() {
    _cameraAnim.dispose();
    _glide.dispose();
    _reset.close();
    _tilesFailed.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// Berubah hanya saat titik bertambah atau berkurang, atau rute muncul atau hilang.
  static String _fitSignature(NauraMap w) {
    final ids = [for (final m in w.markers) m.id]..sort();
    return '${ids.join(',')}|${w.route.isNotEmpty}';
  }

  CameraFit? _fit() {
    final points = [for (final m in widget.markers) m.point, ...widget.route];
    if (points.isEmpty) return null;
    return CameraFit.coordinates(
      coordinates: points,
      // Kanan lebih lebar karena kolom kontrol ada di sana.
      padding:
          const EdgeInsets.fromLTRB(48, 48, 72, 64) + widget.overlayPadding,
      // Satu titik (batas nol) tanpa batas ini akan melompat ke zoom tak hingga.
      maxZoom: 17,
    );
  }

  void _fitAll() {
    final fit = _fit();
    if (fit == null) return;
    final target = fit.fit(_controller.camera);
    _flyTo(target.center, target.zoom);
  }

  void _zoomBy(double delta) {
    final cam = _controller.camera;
    _flyTo(cam.center, (cam.zoom + delta).clamp(_minZoom, _maxZoom));
  }

  void _flyTo(LatLng center, double zoom) {
    _cameraAnim.stop();
    final duration = Motion.scaled(context, Motion.slow);
    if (duration == Duration.zero) {
      _controller.move(center, zoom);
      return;
    }
    final cam = _controller.camera;
    _camFrom = cam.center;
    _zoomFrom = cam.zoom;
    _camTo = center;
    _zoomTo = zoom;
    _cameraAnim.duration = duration;
    _cameraAnim.forward(from: 0);
  }

  void _onCameraTick() {
    final t = Motion.settle.transform(_cameraAnim.value);
    _controller.move(
      _lerp(_camFrom, _camTo, t),
      _zoomFrom + (_zoomTo - _zoomFrom) * t,
    );
  }

  static LatLng _lerp(LatLng a, LatLng b, double t) => LatLng(
    a.latitude + (b.latitude - a.latitude) * t,
    a.longitude + (b.longitude - a.longitude) * t,
  );

  LatLng _shown(String id, LatLng fallback) {
    final to = _glideTo[id];
    if (to == null) return fallback;
    return _lerp(
      _glideFrom[id] ?? to,
      to,
      Curves.easeInOut.transform(_glide.value),
    );
  }

  /// Mencatat posisi baru marker driver. Yang berpindah meluncur dari posisi yang sedang tampil.
  /// Rebuild tanpa perubahan target tidak menyentuh animasi yang sedang berjalan.
  void _syncGlideTargets({required bool animate}) {
    final to = {
      for (final m in widget.markers)
        if (m.kind == NauraMarkerKind.driver) m.id: m.point,
    };
    final moved = to.entries.any(
      (e) => _glideTo[e.key] != null && _glideTo[e.key] != e.value,
    );
    if (!moved) {
      _glideFrom = {
        for (final e in to.entries) e.key: _glideFrom[e.key] ?? e.value,
      };
      _glideTo = to;
      return;
    }
    _glideFrom = {for (final e in to.entries) e.key: _shown(e.key, e.value)};
    _glideTo = to;
    if (animate) {
      _glide.forward(from: 0);
    } else {
      _glide.value = 1;
    }
  }

  void _onTileError(TileImage tile, Object error, StackTrace? stack) {
    // Bisa terpanggil sinkron di tengah build; tunda sampai selesai.
    Future.microtask(() {
      if (mounted) _tilesFailed.value = true;
    });
  }

  void _reloadTiles() {
    _tilesFailed.value = false;
    _reset.add(null);
  }

  @override
  Widget build(BuildContext context) {
    final reduced = Motion.reduced(context);
    final fit = _fit();
    return Semantics(
      container: true,
      label: widget.semanticLabel,
      child: Stack(
        children: [
          Positioned.fill(
            child: FlutterMap(
              mapController: _controller,
              options: MapOptions(
                initialCenter: widget.fallbackCenter,
                initialZoom: 13,
                initialCameraFit: fit,
                minZoom: _minZoom,
                maxZoom: _maxZoom,
                backgroundColor: AppColors.surfaceMuted,
                // Utara selalu di atas: tanpa putar, marker tidak perlu diputar balik.
                interactionOptions: InteractionOptions(
                  flags:
                      InteractiveFlag.all &
                      ~InteractiveFlag.rotate &
                      (reduced
                          ? ~InteractiveFlag.flingAnimation
                          : InteractiveFlag.all),
                  doubleTapZoomDuration: Motion.scaled(
                    context,
                    const Duration(milliseconds: 200),
                  ),
                ),
              ),
              children: [
                TileLayer(
                  urlTemplate: widget.tileUrl ?? mapTileUrl,
                  userAgentPackageName: mapUserAgentPackageName,
                  tileProvider: widget.tileProvider,
                  errorTileCallback: _onTileError,
                  reset: _reset.stream,
                  tileDisplay: reduced
                      ? const TileDisplay.instantaneous()
                      : const TileDisplay.fadeIn(),
                ),
                if (widget.route.length >= 2)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: widget.route,
                        strokeWidth: 5,
                        color: AppColors.primary,
                        borderStrokeWidth: 2,
                        borderColor: AppColors.surface,
                      ),
                    ],
                  ),
                AnimatedBuilder(
                  animation: _glide,
                  builder: (context, _) => MarkerLayer(
                    markers: [
                      for (final m in widget.markers)
                        Marker(
                          point: m.kind == NauraMarkerKind.driver
                              ? _shown(m.id, m.point)
                              : m.point,
                          width: nauraMarkerSize,
                          height: nauraMarkerSize,
                          child: NauraMarkerPin(
                            m,
                            key: ValueKey('naura-marker-${m.id}'),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Positioned.fill(
            child: Padding(
              padding: widget.overlayPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ValueListenableBuilder(
                    valueListenable: _tilesFailed,
                    builder: (context, failed, _) => failed
                        ? _TileErrorBanner(onRetry: _reloadTiles)
                        : const SizedBox.shrink(),
                  ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomRight,
                      child: Padding(
                        padding: const EdgeInsets.only(
                          right: AppSpacing.md,
                          bottom: AppSpacing.sm,
                        ),
                        child: _Controls(
                          onZoomIn: () => _zoomBy(1),
                          onZoomOut: () => _zoomBy(-1),
                          onFit: fit == null ? null : _fitAll,
                        ),
                      ),
                    ),
                  ),
                  // Atribusi di baris sendiri di bawah kontrol: tidak mungkin saling menutupi.
                  const Align(
                    alignment: Alignment.bottomLeft,
                    child: _Attribution(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Attribution extends StatelessWidget {
  const _Attribution();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surface.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          child: Text(
            mapAttribution,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onFit,
  });

  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;

  /// Null bila tidak ada titik untuk ditampilkan.
  final VoidCallback? onFit;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onFit != null) ...[
          _MapButton(
            icon: Icons.center_focus_strong_rounded,
            tooltip: 'Tampilkan semua titik',
            onPressed: onFit,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        _MapButton(
          icon: Icons.add_rounded,
          tooltip: 'Perbesar peta',
          onPressed: onZoomIn,
        ),
        const SizedBox(height: AppSpacing.sm),
        _MapButton(
          icon: Icons.remove_rounded,
          tooltip: 'Perkecil peta',
          onPressed: onZoomOut,
        ),
      ],
    );
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon),
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(44),
        minimumSize: const Size.square(44),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        side: const BorderSide(color: AppColors.borderStrong),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
    );
  }
}

class _TileErrorBanner extends StatelessWidget {
  const _TileErrorBanner({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.xs,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Gambar peta belum bisa dimuat. Periksa sambungan internet Ibu, lalu coba lagi.',
                  style: TextStyle(fontSize: 14, color: AppColors.textPrimary),
                ),
              ),
              TextButton(
                onPressed: onRetry,
                child: const Text('Muat ulang peta'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
