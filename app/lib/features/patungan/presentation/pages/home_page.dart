import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../core/format/rupiah.dart';
import '../../../../core/widgets/count_up_text.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../../../core/widgets/press_scale.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../wallet/presentation/wallet_controller.dart';
import '../patungan_controller.dart';
import '../widgets/catalog_section.dart';
import '../widgets/patungan_card.dart';

enum _HomeView { patungan, katalog }

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  _HomeView _view = _HomeView.patungan;

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(patunganListProvider);
    final user = ref.watch(authControllerProvider).value;
    final now = ref.watch(clockProvider)();
    final canOpen = user != null && user.role == 'warga' && user.rt != null;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            ref.invalidate(walletInfoProvider);
            ref.invalidate(patunganListProvider);
            await ref.read(patunganListProvider.future);
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.xl,
                    AppSpacing.lg,
                    AppSpacing.xl,
                    AppSpacing.md,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user == null || user.name.isEmpty
                                  ? 'Halo, Bu'
                                  : 'Halo, ${user.name}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w900,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              user?.rt == null
                                  ? ''
                                  : '${user!.rt!.name}, Kel. ${user.rt!.kelurahan}',
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      const _BalanceChip(),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    0,
                    AppSpacing.lg,
                    AppSpacing.md,
                  ),
                  child: _ViewSwitch(
                    view: _view,
                    onChanged: (v) => setState(() => _view = v),
                  ),
                ),
              ),
              // Hanya warga yang sudah punya RT; peran lain ditolak server (403).
              if (canOpen)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      0,
                      AppSpacing.lg,
                      AppSpacing.md,
                    ),
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: () => context.push('/patungan/buka'),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Buka patungan'),
                    ),
                  ),
                ),
              ...list.when(
                loading: () => [
                  const SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      0,
                      AppSpacing.lg,
                      AppSpacing.xxl,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Shimmer(
                        child: Column(
                          children: [
                            PatunganCardSkeleton(),
                            SizedBox(height: AppSpacing.md),
                            PatunganCardSkeleton(),
                            SizedBox(height: AppSpacing.md),
                            PatunganCardSkeleton(),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
                error: (_, _) => [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: ErrorView(
                      onRetry: () => ref.invalidate(patunganListProvider),
                    ),
                  ),
                ],
                data: (items) => _view == _HomeView.katalog
                    ? [
                        SliverToBoxAdapter(
                          child: CatalogSection(
                            items: items,
                            now: now,
                            onOpen: (id) => context.push('/patungan/$id'),
                          ),
                        ),
                      ]
                    : items.isEmpty
                    ? [
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: EmptyView(
                            title: 'Belum ada patungan di RT Ibu',
                            body: canOpen
                                ? 'Ibu bisa membuka patungan pertama lewat tombol Buka patungan. Tarik ke bawah untuk memuat ulang.'
                                : 'Belum ada patungan yang dibuka. Tarik ke bawah untuk memuat ulang.',
                          ),
                        ),
                      ]
                    : [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            0,
                            AppSpacing.lg,
                            AppSpacing.xxl,
                          ),
                          sliver: SliverList.separated(
                            itemCount: items.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: AppSpacing.md),
                            itemBuilder: (_, i) => FadeSlideIn(
                              index: i,
                              child: PatunganCard(
                                item: items[i],
                                now: now,
                                onTap: () =>
                                    context.push('/patungan/${items[i].id}'),
                              ),
                            ),
                          ),
                        ),
                      ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ViewSwitch extends StatelessWidget {
  const _ViewSwitch({required this.view, required this.onChanged});

  final _HomeView view;
  final ValueChanged<_HomeView> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<_HomeView>(
      showSelectedIcon: false,
      expandedInsets: EdgeInsets.zero,
      segments: const [
        ButtonSegment(value: _HomeView.patungan, label: Text('Patungan')),
        ButtonSegment(value: _HomeView.katalog, label: Text('Katalog')),
      ],
      selected: {view},
      onSelectionChanged: (s) {
        HapticFeedback.selectionClick();
        onChanged(s.first);
      },
      style: SegmentedButton.styleFrom(
        minimumSize: const Size.fromHeight(44),
        foregroundColor: AppColors.textSecondary,
        selectedForegroundColor: AppColors.primaryDark,
        selectedBackgroundColor: AppColors.primarySoft,
        side: const BorderSide(color: AppColors.border),
      ),
    );
  }
}

class _BalanceChip extends ConsumerWidget {
  const _BalanceChip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallet = ref.watch(walletInfoProvider);
    return PressScale(
      child: Semantics(
        button: true,
        label: 'Buka dompet',
        child: Material(
          color: AppColors.primarySoft,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: () => context.go('/dompet'),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'Saldo',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  wallet.when(
                    loading: () => const Text(
                      '...',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    error: (_, _) => const Text(
                      'Gagal',
                      style: TextStyle(fontSize: 14, color: AppColors.danger),
                    ),
                    data: (w) => CountUpText(
                      value: w.balance,
                      format: formatRupiah,
                      duration: const Duration(milliseconds: 700),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDark,
                      ),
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
