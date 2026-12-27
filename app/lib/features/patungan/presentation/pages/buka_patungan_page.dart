import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../core/format/rupiah.dart';
import '../../../../core/format/tanggal.dart';
import '../../../../core/ids.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/field_errors.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../penjual/domain/product.dart';
import '../../../penjual/presentation/widgets/product_photo.dart';
import '../../domain/open_patungan.dart';
import '../open_patungan_controller.dart';
import '../patungan_controller.dart';

/// Pilihan lama penutupan. Semuanya di antara batas server (1 jam sampai 14 hari).
const _durations = <({String label, Duration value})>[
  (label: '6 jam', value: Duration(hours: 6)),
  (label: '1 hari', value: Duration(days: 1)),
  (label: '2 hari', value: Duration(days: 2)),
  (label: '3 hari', value: Duration(days: 3)),
  (label: '7 hari', value: Duration(days: 7)),
];

/// Warga membuka patungan baru di RT-nya dari barang penjual.
class BukaPatunganPage extends ConsumerWidget {
  const BukaPatunganPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(productCatalogProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Buka patungan')),
      body: catalog.when(
        loading: () => const Shimmer(
          child: Padding(
            padding: EdgeInsets.all(AppSpacing.xl),
            child: Column(
              children: [
                SkeletonBox(height: 72, radius: AppRadius.lg),
                SizedBox(height: AppSpacing.md),
                SkeletonBox(height: 72, radius: AppRadius.lg),
                SizedBox(height: AppSpacing.md),
                SkeletonBox(height: 52, radius: AppRadius.md),
              ],
            ),
          ),
        ),
        error: (_, _) =>
            ErrorView(onRetry: () => ref.invalidate(productCatalogProvider)),
        data: (products) => products.isEmpty
            ? const EmptyView(
                title: 'Belum ada barang untuk dipatungankan',
                body: 'Patungan dibuka dari barang yang dipasang penjual. Coba lagi nanti.',
              )
            : _Form(products: products),
      ),
    );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({required this.products});

  final List<Product> products;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  final _target = TextEditingController();
  final _price = TextEditingController();
  Product? _product;
  Duration _duration = const Duration(days: 3);
  bool _submitting = false;
  bool _attempted = false;
  Map<String, String> _serverErrors = {};

  /// Satu isian = satu kunci: sinyal putus lalu dicoba lagi tidak membuka patungan kedua. Dihitung dari
  /// isinya, bukan dari listener kolom, karena listener juga terpicu saat kursor pindah.
  final _keys = <Object, String>{};

  @override
  void initState() {
    super.initState();
    for (final entry in {
      'target_qty': _target,
      'group_price': _price,
    }.entries) {
      entry.value.addListener(
        () => setState(() => _serverErrors.remove(entry.key)),
      );
    }
  }

  @override
  void dispose() {
    _target.dispose();
    _price.dispose();
    super.dispose();
  }

  DateTime get _now => ref.read(clockProvider)();

  Map<String, String> get _localErrors => OpenPatunganRules.validate(
    product: _product,
    targetQty: int.tryParse(_target.text.trim()),
    groupPrice: int.tryParse(_price.text.trim()),
    closesAt: _now.add(_duration),
    now: _now,
  );

  String? _error(String field) =>
      _serverErrors[field] ?? (_attempted ? _localErrors[field] : null);

  void _select(Product p) {
    HapticFeedback.selectionClick();
    setState(() {
      _product = p;
      _serverErrors.remove('product_id');
      _price.text = p.groupPrice.toString();
    });
  }

  Future<void> _submit() async {
    setState(() => _attempted = true);
    if (_localErrors.isNotEmpty) return;

    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    // Warga bisa menekan kembali selagi mengirim; `ref` tidak bisa dipakai lagi setelah itu.
    final container = ProviderScope.containerOf(context, listen: false);
    void say(String text) =>
        messenger.showSnackBar(SnackBar(content: Text(text)));

    final product = _product!;
    final targetQty = int.parse(_target.text.trim());
    final groupPrice = int.parse(_price.text.trim());
    setState(() {
      _submitting = true;
      _serverErrors = {};
    });
    try {
      final created = await ref
          .read(openPatunganRepositoryProvider)
          .open(
            OpenPatunganInput(
              productId: product.id,
              targetQty: targetQty,
              groupPrice: groupPrice,
              closesAt: _now.add(_duration),
            ),
            idempotencyKey: _keys.putIfAbsent((
              product.id,
              targetQty,
              groupPrice,
              _duration,
            ), newIdempotencyKey),
          );
      // Daftar RT dimuat ulang dari server: patungan baru muncul bersama yang lain.
      container.invalidate(patunganListProvider);
      HapticFeedback.mediumImpact();
      if (mounted) router.pop();
      say(
        'Patungan ${created.name} dibuka. Tetangga di RT Ibu sudah bisa ikut.',
      );
    } on FieldErrors catch (e) {
      if (!mounted) {
        return say('Patungan belum terbuka. Isi ulang formulirnya.');
      }
      setState(() {
        _serverErrors = e.byField;
        _submitting = false;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _submitting = false);
      say(switch (e.statusCode) {
        403 => 'Akun Ibu belum bisa membuka patungan. Pastikan RT sudah dipilih di Profil.',
        429 => 'Terlalu sering mencoba. Tunggu sebentar.',
        _ => 'Patungan belum terbuka. Periksa sinyal lalu coba lagi.',
      });
    } catch (_) {
      if (mounted) setState(() => _submitting = false);
      say('Patungan belum terbuka. Periksa sinyal lalu coba lagi.');
    }
  }

  InputDecoration _decoration(
    String label, {
    required String field,
    String? hint,
    String? prefix,
    String? helper,
  }) {
    OutlineInputBorder border(Color c, [double w = 1.5]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      borderSide: BorderSide(color: c, width: w),
    );
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixText: prefix,
      helperText: helper,
      helperMaxLines: 3,
      errorText: _error(field),
      errorMaxLines: 3,
      counterText: '',
      filled: true,
      fillColor: AppColors.surface,
      border: border(AppColors.border),
      enabledBorder: border(AppColors.border),
      focusedBorder: border(AppColors.primary, 2),
      errorBorder: border(AppColors.danger),
      focusedErrorBorder: border(AppColors.danger, 2),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rt = ref.watch(authControllerProvider).value?.rt;
    final product = _product;
    final unit = product?.unit ?? 'satuan';
    final closes = _now.add(_duration);
    final price = int.tryParse(_price.text.trim());

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.all(AppSpacing.xl),
      children: [
        const _Label('Pilih barang'),
        const SizedBox(height: AppSpacing.sm),
        for (final p in widget.products) ...[
          _ProductChoice(
            product: p,
            selected: product?.id == p.id,
            onTap: _submitting ? null : () => _select(p),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (_error('product_id') case final message?)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(
              message,
              style: const TextStyle(fontSize: 13, color: AppColors.danger),
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _target,
          enabled: !_submitting,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          maxLength: 3,
          decoration: _decoration(
            'Target jumlah ($unit)',
            field: 'target_qty',
            hint: 'Contoh: 20',
            helper: 'Patungan ditutup bila target ini tercapai.',
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        TextField(
          controller: _price,
          enabled: !_submitting,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          maxLength: 7,
          decoration: _decoration(
            'Harga patungan per $unit',
            field: 'group_price',
            prefix: 'Rp ',
            helper: product == null
                ? 'Pilih barang dulu, harga yang disarankan penjual terisi sendiri.'
                : '${price == null ? '' : '${formatRupiah(price)}. '}Harga normal ${formatRupiah(product.normalPrice)}, harga patungan harus lebih rendah.',
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        const _Label('Ditutup dalam'),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final d in _durations)
              ChoiceChip(
                label: Text(d.label),
                selected: _duration == d.value,
                showCheckmark: false,
                selectedColor: AppColors.primarySoft,
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: _duration == d.value
                      ? AppColors.primaryDark
                      : AppColors.textSecondary,
                ),
                onSelected: _submitting
                    ? null
                    : (_) {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _duration = d.value;
                          _serverErrors.remove('closes_at');
                        });
                      },
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          _error('closes_at') ?? 'Tutup ${formatTanggal(closes)}.',
          style: TextStyle(
            fontSize: 13.5,
            color: _error('closes_at') == null
                ? AppColors.textSecondary
                : AppColors.danger,
          ),
        ),
        if (rt != null) ...[
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Patungan ini tampil untuk warga ${rt.name}. Barang diambil di ${rt.poskoName}.',
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        PrimaryButton(
          title: 'Buka patungan',
          loading: _submitting,
          onPressed: _submit,
        ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w800,
        color: AppColors.textPrimary,
      ),
    ),
  );
}

class _ProductChoice extends StatelessWidget {
  const _ProductChoice({
    required this.product,
    required this.selected,
    required this.onTap,
  });

  final Product product;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = product;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label:
          '${p.name}, ${p.seller}, normal ${formatRupiah(p.normalPrice)} per ${p.unit}',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected ? AppColors.primarySoft : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 2 : 1.5,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                ProductPhoto(name: p.name, imageUrl: p.imageUrl, size: 48),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        '${p.seller}, normal ${formatRupiah(p.normalPrice)} per ${p.unit}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  const Padding(
                    padding: EdgeInsets.only(left: AppSpacing.sm),
                    child: Icon(
                      Icons.check_circle_rounded,
                      color: AppColors.primary,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
