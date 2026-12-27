import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/motion/motion.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/mint_backdrop.dart';
import '../../../../core/widgets/naura_logo.dart';
import '../auth_controller.dart';

/// Tampil selama aplikasi memeriksa apakah token tersimpan masih berlaku.
class SplashPage extends ConsumerWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);

    return Scaffold(
      body: MintBackdrop(
        child: SafeArea(
          child: auth.hasError && !auth.isLoading
              ? ErrorView(onRetry: () => ref.invalidate(authControllerProvider))
              : Center(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.86, end: 1),
                    duration: Motion.scaled(context, Motion.slow),
                    curve: Motion.spring,
                    builder: (context, scale, child) => Opacity(
                      opacity: ((scale - 0.86) / 0.14).clamp(0.0, 1.0),
                      child: Transform.scale(scale: scale, child: child),
                    ),
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        NauraLogo(size: 96),
                        SizedBox(height: 8),
                        Text(
                          'NAURA',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Menyiapkan patungan RT Ibu',
                          style: TextStyle(
                            fontSize: 14,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
