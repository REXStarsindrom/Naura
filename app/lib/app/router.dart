import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/approval/presentation/approval_detail_page.dart';
import '../features/approval/presentation/approval_list_page.dart';
import '../features/assistant/presentation/assistant_page.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/auth/presentation/pages/login_page.dart';
import '../features/auth/presentation/pages/otp_page.dart';
import '../features/auth/presentation/pages/profile_page.dart';
import '../features/auth/presentation/pages/profile_setup_page.dart';
import '../features/auth/presentation/pages/splash_page.dart';
import '../features/onboarding/presentation/onboarding_controller.dart';
import '../features/onboarding/presentation/onboarding_page.dart';
import '../features/orders/presentation/orders_page.dart';
import '../features/patungan/presentation/pages/buka_patungan_page.dart';
import '../features/patungan/presentation/pages/home_page.dart';
import '../features/patungan/presentation/pages/ikut_patungan_page.dart';
import '../features/penjual/presentation/pages/barang_form_page.dart';
import '../features/penjual/presentation/pages/barang_page.dart';
import '../features/penjual/presentation/pages/pesanan_masuk_page.dart';
import '../features/shell/app_shell.dart';
import '../features/wallet/presentation/wallet_page.dart';

bool _isAuthRoute(String loc) =>
    loc == '/splash' ||
    loc == '/onboarding' ||
    loc.startsWith('/masuk') ||
    loc == '/profil-awal';

/// Satu router per ProviderScope, jadi tiap test punya router sendiri.
final routerProvider = Provider<GoRouter>((ref) {
  // Router mengevaluasi ulang redirect setiap status masuk atau onboarding berubah.
  final refresh = ValueNotifier<int>(0);
  ref.onDispose(refresh.dispose);
  // Hanya yang dibaca redirect di bawah. Mengubah nama atau RT tidak boleh me-refresh router:
  // refresh membuang halaman yang sedang di-push (mis. form Ubah profil) dari tumpukan.
  ref.listen(
    authControllerProvider.select(
      (a) => (a.hasValue, a.value == null, a.value?.needsProfile),
    ),
    (_, _) => refresh.value++,
  );
  ref.listen(onboardingSeenProvider, (_, _) => refresh.value++);

  final rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

  final router = GoRouter(
    navigatorKey: rootKey,
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      final auth = ref.read(authControllerProvider);

      // Belum tahu apakah token tersimpan masih berlaku, atau gagal memeriksanya (offline).
      if (!auth.hasValue) return loc == '/splash' ? null : '/splash';

      final user = auth.value;
      if (user == null) {
        if (!ref.read(onboardingSeenProvider)) {
          return loc == '/onboarding' ? null : '/onboarding';
        }
        return loc.startsWith('/masuk') ? null : '/masuk';
      }
      if (user.needsProfile) {
        return loc == '/profil-awal' ? null : '/profil-awal';
      }
      if (_isAuthRoute(loc)) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashPage()),
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingPage()),
      GoRoute(
        path: '/masuk',
        builder: (_, _) => const LoginPage(),
        routes: [
          GoRoute(
            path: 'kode',
            builder: (_, state) =>
                OtpPage(phone: state.uri.queryParameters['phone'] ?? ''),
          ),
        ],
      ),
      GoRoute(
        path: '/profil-awal',
        builder: (_, _) => const ProfileSetupPage(),
      ),
      GoRoute(
        path: '/profil/ubah',
        parentNavigatorKey: rootKey,
        builder: (_, _) => const ProfileSetupPage(editing: true),
      ),
      // Peran penjual: katalog barang dan pesanan masuk (titik masuk: Profil). Server yang menjaga peran.
      GoRoute(
        path: '/penjual/barang',
        parentNavigatorKey: rootKey,
        builder: (_, _) => const BarangPage(),
        routes: [
          // Harus sebelum ':id', kalau tidak "baru" terbaca sebagai id.
          GoRoute(
            path: 'baru',
            parentNavigatorKey: rootKey,
            builder: (_, _) => const BarangFormPage(),
          ),
          GoRoute(
            path: ':id',
            parentNavigatorKey: rootKey,
            builder: (_, state) => BarangFormPage(
              id: int.tryParse(state.pathParameters['id'] ?? ''),
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/penjual/pesanan',
        parentNavigatorKey: rootKey,
        builder: (_, _) => const PesananMasukPage(),
      ),
      // Warga membuka patungan. Harus sebelum '/patungan/:id', kalau tidak "buka" terbaca sebagai id.
      GoRoute(
        path: '/patungan/buka',
        parentNavigatorKey: rootKey,
        builder: (_, _) => const BukaPatunganPage(),
      ),
      // Persetujuan dan detailnya di navigator akar: menutupi navigasi bawah, ada tombol kembali.
      GoRoute(
        path: '/persetujuan',
        parentNavigatorKey: rootKey,
        builder: (_, _) => const ApprovalListPage(),
        routes: [
          GoRoute(
            path: ':id',
            parentNavigatorKey: rootKey,
            builder: (_, state) =>
                ApprovalDetailPage(id: state.pathParameters['id']!),
          ),
        ],
      ),
      // Di navigator akar supaya menutupi navigasi bawah selagi mengisi jumlah.
      GoRoute(
        path: '/patungan/:id',
        parentNavigatorKey: rootKey,
        builder: (_, state) =>
            IkutPatunganPage(id: state.pathParameters['id']!),
      ),
      StatefulShellRoute(
        builder: (_, _, shell) => AppShell(shell: shell),
        navigatorContainerBuilder: (_, shell, children) => FadingBranches(
          currentIndex: shell.currentIndex,
          children: children,
        ),
        // Urutan = urutan tab di AppShell. Patungan di tengah.
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/pesanan', builder: (_, _) => const OrdersPage()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/dompet', builder: (_, _) => const WalletPage()),
            ],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/', builder: (_, _) => const HomePage())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/asisten',
                builder: (_, _) => const AssistantPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/profil', builder: (_, _) => const ProfilePage()),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
