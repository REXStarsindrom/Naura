import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/motion.dart';
import 'naura_nav_bar.dart';

/// Cangkang dengan navigasi bawah. Tab warga: Pesanan, Dompet, Patungan (tengah), Asisten, Profil.
/// Tab untuk peran lain (penjual, mitra antar, admin) menyusul di fase berikutnya.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  /// Urutan harus sama dengan cabang di router. Patungan di tengah (indeks 2).
  static const _tabs = <NavItem>[
    (
      label: 'Pesanan',
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long_rounded,
    ),
    (
      label: 'Dompet',
      icon: Icons.account_balance_wallet_outlined,
      selectedIcon: Icons.account_balance_wallet_rounded,
    ),
    (
      label: 'Patungan',
      icon: Icons.storefront_outlined,
      selectedIcon: Icons.storefront_rounded,
    ),
    (
      label: 'Asisten',
      icon: Icons.chat_bubble_outline_rounded,
      selectedIcon: Icons.chat_bubble_rounded,
    ),
    (
      label: 'Profil',
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: NauraNavBar(
        items: _tabs,
        emphasizedIndex: 2,
        selectedIndex: shell.currentIndex,
        onSelected: (i) {
          HapticFeedback.selectionClick();
          ScaffoldMessenger.of(context).clearSnackBars();
          // Mengetuk tab yang sedang aktif kembali ke halaman awal tab itu.
          shell.goBranch(i, initialLocation: i == shell.currentIndex);
        },
      ),
    );
  }
}

/// Semua tab tetap hidup (keadaan dan posisi gulir terjaga), tab yang tidak aktif memudar
/// dan tidak bisa disentuh, difokus, atau dibaca pembaca layar.
class FadingBranches extends StatelessWidget {
  const FadingBranches({
    super.key,
    required this.currentIndex,
    required this.children,
  });

  final int currentIndex;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final duration = Motion.scaled(context, Motion.base);
    return Stack(
      children: [
        for (var i = 0; i < children.length; i++)
          Positioned.fill(
            child: ExcludeSemantics(
              excluding: i != currentIndex,
              child: ExcludeFocus(
                excluding: i != currentIndex,
                child: IgnorePointer(
                  ignoring: i != currentIndex,
                  child: AnimatedOpacity(
                    key: ValueKey('tab-$i'),
                    opacity: i == currentIndex ? 1 : 0,
                    duration: duration,
                    curve: Motion.settle,
                    child: AnimatedSlide(
                      offset: i == currentIndex
                          ? Offset.zero
                          : const Offset(0, 0.012),
                      duration: duration,
                      curve: Motion.settle,
                      // Ticker dimatikan hanya untuk isi tab. Kalau membungkus AnimatedOpacity juga, fade-out
                      // ikut membeku di opacity 1 dan tab lama menutupi tab baru.
                      child: TickerMode(
                        enabled: i == currentIndex,
                        child: children[i],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
