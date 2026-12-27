import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../core/motion/motion.dart';
import '../../../core/widgets/primary_button.dart';
import 'onboarding_controller.dart';
import 'scenes/price_scene.dart';
import 'scenes/quota_scene.dart';
import 'scenes/route_scene.dart';

class _Slide {
  const _Slide({
    required this.title,
    required this.body,
    required this.scene,
    required this.label,
  });

  final String title;
  final String body;
  final Widget Function(double t) scene;

  /// Penjelasan adegan untuk pembaca layar, karena adegannya sendiri hanya gambar.
  final String label;
}

final _slides = <_Slide>[
  _Slide(
    title: 'Harga turun karena belinya bareng',
    body: 'Satu RT patungan membeli langsung ke penjual dalam jumlah besar, jadi harga per kilo lebih rendah dari harga biasa.',
    scene: (t) => PriceScene(t: t),
    label: 'Contoh: harga beras turun dari Rp15.500 menjadi Rp13.000 per kilo, hemat Rp2.500.',
  ),
  _Slide(
    title: 'Kuota penuh, baru jalan',
    body: 'Patungan diproses setelah kuotanya terisi. Kalau sampai batas waktu belum penuh, uang Ibu kembali ke dompet NAURA.',
    scene: (t) => QuotaScene(t: t),
    label: 'Contoh: kuota beras terisi dari 15 sampai penuh di 25 kilo.',
  ),
  _Slide(
    title: 'Ambil di posko RT',
    body: 'Penjual mengantar sekali ke satu titik. Ibu ambil pesanan sesuai jam yang tertera di tiap patungan.',
    scene: (t) => RouteScene(t: t),
    label: 'Rute dari penjual ke posko RT.',
  ),
];

// Pasangan warna atas dan bawah latar tiap halaman. Latar berpindah mengikuti jari, bukan melompat.
const _backdrops = [
  (Color(0xFFD4ECDD), Color(0xFFF6F8F2)),
  (Color(0xFFDDEFE3), Color(0xFFFBEFD9)),
  (Color(0xFFD0EADA), Color(0xFFEEF5EF)),
];

class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final _pc = PageController();
  int _index = 0;

  bool get _last => _index == _slides.length - 1;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  double get _page => _pc.hasClients && _pc.position.haveDimensions
      ? (_pc.page ?? _index.toDouble())
      : _index.toDouble();

  Future<void> _next() async {
    if (_last) return _finish();
    // nextPage menolak durasi nol, jadi tanpa animasi pindah dengan lompatan.
    if (Motion.reduced(context)) {
      _pc.jumpToPage(_index + 1);
    } else {
      await _pc.nextPage(
        duration: const Duration(milliseconds: 520),
        curve: Motion.settle,
      );
    }
  }

  Future<void> _finish() =>
      ref.read(onboardingSeenProvider.notifier).markSeen();

  @override
  Widget build(BuildContext context) {
    final reduced = Motion.reduced(context);

    return Scaffold(
      body: AnimatedBuilder(
        animation: _pc,
        builder: (context, child) {
          final page = _page.clamp(0.0, _slides.length - 1.0);
          final i = page.floor().clamp(0, _slides.length - 2);
          final f = page - i;
          final top = Color.lerp(_backdrops[i].$1, _backdrops[i + 1].$1, f)!;
          final bottom = Color.lerp(_backdrops[i].$2, _backdrops[i + 1].$2, f)!;
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [top, Color.lerp(top, bottom, 0.55)!, bottom],
              ),
            ),
            child: child,
          );
        },
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xxl,
                  8,
                  AppSpacing.md,
                  0,
                ),
                child: Row(
                  children: [
                    const Text(
                      'NAURA',
                      // Wordmark brand: ukurannya tetap, tidak ikut pengaturan ukuran huruf.
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    const Spacer(),
                    AnimatedOpacity(
                      opacity: _last ? 0 : 1,
                      duration: Motion.scaled(context, Motion.base),
                      child: IgnorePointer(
                        ignoring: _last,
                        child: TextButton(
                          onPressed: _finish,
                          child: const Text('Lewati'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pc,
                  itemCount: _slides.length,
                  onPageChanged: (i) {
                    HapticFeedback.selectionClick();
                    setState(() => _index = i);
                  },
                  itemBuilder: (context, i) => AnimatedBuilder(
                    animation: _pc,
                    builder: (context, _) {
                      final t = (_page - i).clamp(-1.0, 1.0);
                      return _SlideView(
                        slide: _slides[i],
                        t: t,
                        reduced: reduced,
                      );
                    },
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xxl,
                  12,
                  AppSpacing.xxl,
                  AppSpacing.xxl,
                ),
                child: Column(
                  children: [
                    _Dots(
                      controller: _pc,
                      count: _slides.length,
                      index: _index,
                    ),
                    const SizedBox(height: 20),
                    PrimaryButton(
                      title: _last ? 'Masuk dengan nomor HP' : 'Lanjut',
                      onPressed: _next,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  const _SlideView({
    required this.slide,
    required this.t,
    required this.reduced,
  });

  final _Slide slide;
  final double t;
  final bool reduced;

  @override
  Widget build(BuildContext context) {
    final distance = t.abs();
    return LayoutBuilder(
      builder: (context, box) {
        // Layar sangat pendek atau huruf diperbesar: adegan tidak lebih kecil dari 220, sisanya bisa digulir.
        final sceneHeight = max(220.0, box.maxHeight * 0.6);
        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: Column(
            children: [
              SizedBox(
                height: sceneHeight,
                child: Semantics(
                  label: slide.label,
                  image: true,
                  // Adegan adalah ilustrasi: ukuran teksnya dikunci supaya komposisi tidak pecah saat huruf
                  // diperbesar. Informasinya tetap ada di label semantik dan di teks isi di bawahnya.
                  child: ExcludeSemantics(
                    child: MediaQuery(
                      data: MediaQuery.of(context)
                          .copyWith(textScaler: TextScaler.noScaling),
                      child: Opacity(
                        opacity: (1 - distance * 1.1).clamp(0.0, 1.0),
                        // Adegan tertinggal di belakang teks saat digeser: kesan kedalaman.
                        child: Transform.translate(
                          offset: Offset(
                            reduced ? 0 : t * box.maxWidth * 0.2,
                            0,
                          ),
                          child: slide.scene(t),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 140),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 20),
                      Opacity(
                        opacity: (1 - distance * 1.5).clamp(0.0, 1.0),
                        child: Text(
                          slide.title,
                          style: const TextStyle(
                            fontSize: 30,
                            height: 1.12,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.4,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Opacity(
                        opacity: (1 - distance * 2).clamp(0.0, 1.0),
                        child: Text(
                          slide.body,
                          style: const TextStyle(
                            fontSize: 16,
                            height: 1.45,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Titik halaman yang melebar jadi pil mengikuti geseran jari.
class _Dots extends StatelessWidget {
  const _Dots({
    required this.controller,
    required this.count,
    required this.index,
  });

  final PageController controller;
  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Halaman ${index + 1} dari $count',
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final page =
              controller.hasClients && controller.position.haveDimensions
              ? (controller.page ?? index.toDouble())
              : index.toDouble();
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < count; i++)
                () {
                  final near = (1 - (page - i).abs()).clamp(0.0, 1.0);
                  return Container(
                    width: 8 + 22 * near,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: Color.lerp(
                        AppColors.primaryBorder,
                        AppColors.primary,
                        near,
                      ),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  );
                }(),
            ],
          );
        },
      ),
    );
  }
}
