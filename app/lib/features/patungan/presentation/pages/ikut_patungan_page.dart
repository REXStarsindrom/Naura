import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../core/format/countdown.dart';
import '../../../../core/format/rupiah.dart';
import '../../../../core/ids.dart';
import '../../../../core/motion/motion.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../../../core/widgets/press_scale.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/product_thumb.dart';
import '../../../../core/widgets/progress_bar.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../core/widgets/success_check.dart';
import '../../domain/patungan.dart';
import '../../domain/patungan_repository.dart';
import '../../domain/payment_options.dart';
import '../patungan_controller.dart';
import '../payment_messages.dart';
import '../payment_options_controller.dart';
import '../widgets/payment_method_picker.dart';

/// Batas per sekali ikut. Hanya di UI; server menjaga sisa kuota dan saldo.
const _maxQtyPerJoin = 10;

class IkutPatunganPage extends ConsumerStatefulWidget {
  const IkutPatunganPage({super.key, required this.id});

  final String id;

  @override
  ConsumerState<IkutPatunganPage> createState() => _IkutPatunganPageState();
}

class _IkutPatunganPageState extends ConsumerState<IkutPatunganPage> {
  int _qty = 2;
  bool _submitting = false;

  /// Satu niat ikut = satu kunci. Gagal karena jaringan lalu dicoba lagi memakai kunci yang sama,
  /// jadi server tidak memotong dompet dua kali. Mengubah jumlah berarti niat baru.
  String _key = newIdempotencyKey();

  /// Pilihan Ibu. Kalau tidak (lagi) tersedia, yang dipakai metode pertama yang tersedia.
  PaymentMethod? _chosen;

  /// Jawaban payment-options terakhir. Dipertahankan selagi jumlah berubah dan jawaban baru dimuat,
  /// supaya kartu pilihan tidak berkedip dan tata letak tidak melompat.
  PaymentOptions? _shown;

  @override
  void initState() {
    super.initState();
    // Snackbar milik layar sebelumnya ikut pindah ke sini dan menutupi tombol Ikut patungan.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ScaffoldMessenger.of(context).clearSnackBars();
    });
  }

  void _setQty(int q) {
    HapticFeedback.selectionClick();
    setState(() {
      _qty = q;
      _key = newIdempotencyKey();
    });
  }

  /// Mengganti metode berarti niat baru: kunci lama akan dijawab ulang server dengan metode lama.
  void _choose(PaymentMethod m) {
    HapticFeedback.selectionClick();
    setState(() {
      _chosen = m;
      _key = newIdempotencyKey();
    });
  }

  PaymentMethod? _effective(PaymentOptions o) {
    final c = _chosen;
    return c != null && o.isAvailable(c) ? c : o.firstAvailable;
  }

  Future<void> _join(Patungan item, int qty, PaymentMethod method) async {
    // Dua ketukan sebelum layar sempat digambar ulang tetap hanya satu permintaan.
    if (_submitting) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    void say(String text, {SnackBarAction? action}) =>
        messenger.showSnackBar(SnackBar(content: Text(text), action: action));

    setState(() => _submitting = true);
    try {
      final result = await ref
          .read(patunganListProvider.notifier)
          .join(item.id, qty, _key, paymentMethod: method);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _SuccessDialog(
          text:
              '$qty ${item.unit} ${item.name}, ${formatRupiah(item.totalFor(qty))}'
              '${result.paymentMethod == PaymentMethod.cod ? '\nBayar tunai saat ambil di ${item.pickupPlace}. Dompet tidak dipotong.' : ''}',
        ),
      );
      router.pop();
    } on QuotaExceededException catch (e) {
      say('Kuota tinggal ${e.remaining} ${item.unit}. Atur ulang jumlahnya.');
    } on PatunganClosedException {
      say('Patungan ini sudah ditutup.');
    } on CodNotAllowedException catch (e) {
      // Batas bisa berubah sejak layar dibuka: muat ulang supaya kartu pilihan ikut benar.
      ref.invalidate(paymentOptionsProvider);
      say(codErrorText(e));
    } on InsufficientBalanceException catch (e) {
      ref.invalidate(paymentOptionsProvider);
      say(
        'Saldo kurang ${formatRupiah(e.needed - e.balance)}.',
        action: SnackBarAction(
          label: 'Isi saldo',
          onPressed: () => router.go('/dompet'),
        ),
      );
    } on ApiException catch (e) {
      say(
        e.statusCode == 429
            ? 'Terlalu sering mencoba. Tunggu sebentar.'
            : 'Gagal memproses. Coba lagi.',
      );
    } catch (_) {
      say('Gagal terhubung. Coba lagi.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final patungan = ref.watch(patunganListProvider);

    // Bilah bawah (total dan tombol) dipasang sebagai bottomNavigationBar supaya snackbar muncul
    // di atasnya, bukan menutupi tombol.
    Widget? bar;
    final body = patungan.when(
      loading: () => const Shimmer(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox(width: 96, height: 96, radius: AppRadius.lg),
              SizedBox(height: 16),
              SkeletonBox(width: 200, height: 26),
              SizedBox(height: 10),
              SkeletonBox(width: 140, height: 16),
              SizedBox(height: 24),
              SkeletonBox(height: 8, radius: 8),
            ],
          ),
        ),
      ),
      error: (_, _) =>
          ErrorView(onRetry: () => ref.invalidate(patunganListProvider)),
      data: (items) {
        final item = items.where((p) => p.id == widget.id).firstOrNull;
        if (item == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xxl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Patungan tidak ditemukan.',
                    style: TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  OutlinedButton(
                    onPressed: () => context.go('/'),
                    child: const Text('Lihat semua patungan'),
                  ),
                ],
              ),
            ),
          );
        }
        final c = _content(context, item);
        bar = c.bar;
        return c.body;
      },
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Ikut patungan')),
      body: body,
      bottomNavigationBar: bar,
    );
  }

  ({Widget body, Widget bar}) _content(BuildContext context, Patungan item) {
    final now = ref.watch(clockProvider)();
    final open = item.isOpenAt(now);
    final joinable = open && !item.isFull;
    final maxQty = max(1, min(_maxQtyPerJoin, item.remaining));
    final qty = _qty.clamp(1, maxQty);
    final total = item.totalFor(qty);

    // Metode bayar hanya ditanyakan ke server untuk patungan yang memang bisa diikuti.
    final optionsKey = (id: item.id, qty: qty);
    final options = joinable
        ? ref.watch(paymentOptionsProvider(optionsKey))
        : null;
    if (options?.hasValue ?? false) _shown = options!.requireValue;
    final shown = joinable ? _shown : null;
    // Hanya jawaban untuk jumlah yang sedang tampil yang boleh mengaktifkan tombol.
    final fresh =
        shown != null &&
        shown.qty == qty &&
        options != null &&
        !options.isLoading &&
        !options.hasError;
    final method = fresh ? _effective(shown) : null;

    final label = !open
        ? 'Patungan sudah ditutup'
        : item.isFull
        ? 'Kuota penuh'
        : method == PaymentMethod.cod
        ? 'Ikut patungan $qty ${item.unit}, bayar tunai'
        : 'Ikut patungan $qty ${item.unit}';

    final body = ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.lg,
      ),
      children: [
        FadeSlideIn(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProductThumb(
                name: item.name,
                size: 96,
                heroTag: 'patungan-img-${item.id}',
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      item.seller,
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${formatRupiah(item.groupPrice)}/${item.unit}',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: AppColors.primary,
                      ),
                    ),
                    if (item.savingPerUnit > 0)
                      Text(
                        'Hemat ${formatRupiah(item.savingPerUnit)}/${item.unit} dari ${formatRupiah(item.normalPrice)}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.accentOrange,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        FadeSlideIn(
          index: 1,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  runSpacing: 2,
                  children: [
                    Text(
                      '${item.collectedQty} dari ${item.targetQty} ${item.unit} terkumpul',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      closesInLabel(item.closesAt, now),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: open
                            ? AppColors.accentOrange
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              ProgressBar(
                current: item.collectedQty,
                target: item.targetQty,
                height: 8,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        if (joinable) ...[
          FadeSlideIn(
            index: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Jumlah untuk Ibu',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpacing.sm),
                _Stepper(
                  qty: qty,
                  unit: item.unit,
                  onMinus: qty > 1 ? () => _setQty(qty - 1) : null,
                  onPlus: qty < maxQty ? () => _setQty(qty + 1) : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        FadeSlideIn(
          index: 3,
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ambil di ${item.pickupPlace}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDark,
                  ),
                ),
                Text(
                  item.pickupTime,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (joinable) ...[
          const SizedBox(height: AppSpacing.xl),
          FadeSlideIn(
            index: 4,
            child: PaymentMethodPicker(
              options: (options?.hasError ?? false) ? null : shown,
              failed: options?.hasError ?? false,
              selected: method,
              pickupPlace: item.pickupPlace,
              onSelect: _choose,
              onTopup: () => context.go('/dompet'),
              onRetry: () => ref.invalidate(paymentOptionsProvider),
            ),
          ),
        ],
      ],
    );

    // Total dan tombol menempel di bawah: pilihan bayar bisa memanjang tanpa mendorong tombol keluar layar.
    final bar = DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.md,
            AppSpacing.xl,
            AppSpacing.md,
          ),
          // min: bottomNavigationBar diberi tinggi layar penuh, Column bawaan akan mengisinya dan isi halaman jadi nol.
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total',
                    style: TextStyle(
                      fontSize: 15,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  AnimatedSwitcher(
                    duration: Motion.scaled(context, Motion.fast),
                    child: Text(
                      formatRupiah(total),
                      key: ValueKey(total),
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              if (method != null) ...[
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    method == PaymentMethod.cod
                        ? 'Dibayar tunai saat ambil di ${item.pickupPlace}. Dompet tidak dipotong.'
                        : 'Dibayar dari dompet NAURA.',
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(
                title: label,
                loading: _submitting,
                onPressed: joinable && method != null
                    ? () => _join(item, qty, method)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );

    return (body: body, bar: bar);
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.qty,
    required this.unit,
    required this.onMinus,
    required this.onPlus,
  });

  final int qty;
  final String unit;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          PressScale(
            enabled: onMinus != null,
            child: IconButton.outlined(
              tooltip: 'Kurangi',
              onPressed: onMinus,
              icon: const Icon(Icons.remove),
            ),
          ),
          AnimatedSwitcher(
            duration: Motion.scaled(context, Motion.fast),
            switchInCurve: Motion.spring,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: ScaleTransition(scale: anim, child: child),
            ),
            child: Text(
              '$qty $unit',
              key: ValueKey(qty),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
          ),
          PressScale(
            enabled: onPlus != null,
            child: IconButton.filled(
              tooltip: 'Tambah',
              onPressed: onPlus,
              icon: const Icon(Icons.add),
            ),
          ),
        ],
      ),
    );
  }
}

class _SuccessDialog extends StatefulWidget {
  const _SuccessDialog({required this.text});

  final String text;

  @override
  State<_SuccessDialog> createState() => _SuccessDialogState();
}

class _SuccessDialogState extends State<_SuccessDialog> {
  Timer? _close;

  @override
  void initState() {
    super.initState();
    // Cukup lama untuk melihat centangnya tergambar dan membaca ringkasannya.
    _close = Timer(const Duration(milliseconds: 1900), () {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  void dispose() {
    _close?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl + 4),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 28, 28, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SuccessCheck(),
            const SizedBox(height: 16),
            const Text(
              'Berhasil ikut patungan',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            Text(
              widget.text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14.5,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
