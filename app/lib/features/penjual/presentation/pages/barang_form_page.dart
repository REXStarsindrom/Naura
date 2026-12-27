import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../core/format/rupiah.dart';
import '../../../../core/ids.dart';
import '../../../../core/media/image_picker_service.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/field_errors.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../domain/product.dart';
import '../seller_controller.dart';
import '../widgets/product_photo.dart';

/// Tambah barang ([id] null) atau ubah barang yang sudah ada. Foto dipilih lewat [ImagePickerService].
class BarangFormPage extends ConsumerWidget {
  const BarangFormPage({super.key, this.id});

  final int? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editing = id != null;
    final Widget body;
    if (!editing) {
      body = const _BarangForm();
    } else {
      body = ref
          .watch(sellerProductsProvider)
          .when(
            loading: () => const Shimmer(
              child: Padding(
                padding: EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 96, height: 96, radius: AppRadius.md),
                    SizedBox(height: AppSpacing.lg),
                    SkeletonBox(height: 52, radius: AppRadius.md),
                    SizedBox(height: AppSpacing.md),
                    SkeletonBox(height: 52, radius: AppRadius.md),
                  ],
                ),
              ),
            ),
            error: (_, _) => ErrorView(
              onRetry: () => ref.invalidate(sellerProductsProvider),
            ),
            data: (items) {
              final product = items.where((p) => p.id == id).firstOrNull;
              if (product == null) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xxl),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Barang tidak ditemukan.',
                          style: TextStyle(fontSize: 16),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        OutlinedButton(
                          onPressed: () => context.go('/penjual/barang'),
                          child: const Text('Lihat barang saya'),
                        ),
                      ],
                    ),
                  ),
                );
              }
              return _BarangForm(key: ValueKey(product.id), product: product);
            },
          );
    }

    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Ubah barang' : 'Tambah barang')),
      body: body,
    );
  }
}

class _BarangForm extends ConsumerStatefulWidget {
  const _BarangForm({super.key, this.product});

  final Product? product;

  @override
  ConsumerState<_BarangForm> createState() => _BarangFormState();
}

class _BarangFormState extends ConsumerState<_BarangForm> {
  late final _name = TextEditingController(text: widget.product?.name);
  late final _unit = TextEditingController(text: widget.product?.unit);
  late final _normal = TextEditingController(
    text: widget.product?.normalPrice.toString(),
  );
  late final _group = TextEditingController(
    text: widget.product?.groupPrice.toString(),
  );
  late bool _active = widget.product?.active ?? true;
  PickedPhoto? _photo;
  bool _saving = false;
  bool _attempted = false;
  Map<String, String> _serverErrors = {};

  /// Satu isian = satu kunci: sinyal putus lalu dicoba lagi tidak membuat barang kedua. Dihitung dari
  /// isinya, bukan dari listener kolom, karena listener juga terpicu saat kursor pindah.
  final _keys = <Object, String>{};

  bool get _editing => widget.product != null;

  @override
  void initState() {
    super.initState();
    // Mengetik di sebuah kolom menghapus galat server untuk kolom itu.
    for (final entry in {
      'name': _name,
      'unit': _unit,
      'normal_price': _normal,
      'group_price': _group,
    }.entries) {
      entry.value.addListener(
        () => setState(() => _serverErrors.remove(entry.key)),
      );
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    _normal.dispose();
    _group.dispose();
    super.dispose();
  }

  int? _price(TextEditingController c) => int.tryParse(c.text.trim());

  Map<String, String> get _localErrors => ProductRules.validate(
    name: _name.text,
    unit: _unit.text,
    normalPrice: _price(_normal),
    groupPrice: _price(_group),
  );

  /// Galat yang ditampilkan: server dulu, lalu aturan lokal setelah pengguna mencoba menyimpan.
  String? _error(String field) =>
      _serverErrors[field] ?? (_attempted ? _localErrors[field] : null);

  bool get _changed {
    final p = widget.product;
    if (p == null) return true;
    return _photo != null ||
        _name.text.trim() != p.name ||
        _unit.text.trim() != p.unit ||
        _price(_normal) != p.normalPrice ||
        _price(_group) != p.groupPrice ||
        _active != p.active;
  }

  Future<void> _pickPhoto() async {
    final messenger = ScaffoldMessenger.of(context);
    final source = await showModalBottomSheet<PhotoSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              minTileHeight: 56,
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Ambil dengan kamera'),
              onTap: () => Navigator.pop(context, PhotoSource.camera),
            ),
            ListTile(
              minTileHeight: 56,
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Pilih dari galeri'),
              onTap: () => Navigator.pop(context, PhotoSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    try {
      final photo = await ref.read(imagePickerServiceProvider).pick(source);
      if (photo != null && mounted) setState(() => _photo = photo);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Kamera atau galeri tidak bisa dibuka. Periksa izin aplikasi di pengaturan HP.',
          ),
        ),
      );
    }
  }

  Future<void> _save() async {
    setState(() => _attempted = true);
    if (_localErrors.isNotEmpty) return;

    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    void say(String text) =>
        messenger.showSnackBar(SnackBar(content: Text(text)));

    setState(() {
      _saving = true;
      _serverErrors = {};
    });
    try {
      await ref
          .read(sellerProductsProvider.notifier)
          .save(
            ProductInput(
              name: _name.text,
              unit: _unit.text,
              normalPrice: _price(_normal)!,
              groupPrice: _price(_group)!,
              active: _active,
            ),
            idempotencyKey: _keys.putIfAbsent((
              _name.text.trim(),
              _unit.text.trim(),
              _price(_normal),
              _price(_group),
            ), newIdempotencyKey),
            existing: widget.product,
            photo: _photo,
          );
      HapticFeedback.mediumImpact();
      // Penjual bisa sudah menekan kembali: tanpa cek ini halaman di bawahnya yang tertutup.
      if (mounted) router.pop();
      say('Barang tersimpan.');
    } on PhotoUploadFailed {
      // Barangnya sudah tersimpan: keluar dari form supaya tidak tersimpan dobel.
      if (mounted) router.pop();
      say(
        'Barang tersimpan, tetapi fotonya belum terunggah. Ketuk barangnya untuk memilih foto lagi.',
      );
    } on FieldErrors catch (e) {
      if (!mounted) {
        return say('Barang belum tersimpan. Isi ulang formulirnya.');
      }
      setState(() {
        _serverErrors = e.byField;
        _saving = false;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _saving = false);
      say(
        e.statusCode == 403
            ? 'Akun ini tidak bisa mengelola barang penjual.'
            : 'Belum tersimpan. Periksa sinyal lalu coba lagi.',
      );
    } catch (_) {
      if (mounted) setState(() => _saving = false);
      say('Belum tersimpan. Periksa sinyal lalu coba lagi.');
    }
  }

  InputDecoration _decoration(
    String label, {
    String? field,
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
      helperMaxLines: 2,
      errorText: field == null ? null : _error(field),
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
    final unit = _unit.text.trim().isEmpty ? 'satuan' : _unit.text.trim();
    final normal = _price(_normal);
    final group = _price(_group);

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.all(AppSpacing.xl),
      children: [
        Row(
          children: [
            _PhotoPreview(photo: _photo, product: widget.product),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: OutlinedButton(
                onPressed: _saving ? null : _pickPhoto,
                child: Text(
                  _photo != null || widget.product?.imageUrl != null
                      ? 'Ganti foto'
                      : 'Pilih foto',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        TextField(
          controller: _name,
          enabled: !_saving,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          maxLength: ProductRules.nameMax,
          decoration: _decoration(
            'Nama barang',
            field: 'name',
            hint: 'Contoh: Beras Pandan Wangi',
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        TextField(
          controller: _unit,
          enabled: !_saving,
          textInputAction: TextInputAction.next,
          maxLength: ProductRules.unitMax,
          decoration: _decoration(
            'Satuan',
            field: 'unit',
            hint: 'kg, liter, atau butir',
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        TextField(
          controller: _normal,
          enabled: !_saving,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          maxLength: 7,
          decoration: _decoration(
            'Harga normal per $unit',
            field: 'normal_price',
            prefix: 'Rp ',
            helper: normal == null ? null : formatRupiah(normal),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        TextField(
          controller: _group,
          enabled: !_saving,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          maxLength: 7,
          decoration: _decoration(
            'Harga patungan per $unit',
            field: 'group_price',
            prefix: 'Rp ',
            helper: group == null
                ? 'Harga yang disarankan untuk patungan.'
                : '${formatRupiah(group)}, harga yang disarankan untuk patungan.',
          ),
        ),
        if (_editing) ...[
          const SizedBox(height: AppSpacing.md),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Bisa dipilih warga'),
            subtitle: const Text('Matikan untuk menyembunyikan barang ini.'),
            value: _active,
            onChanged: _saving ? null : (v) => setState(() => _active = v),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        PrimaryButton(
          title: _editing ? 'Simpan perubahan' : 'Simpan barang',
          loading: _saving,
          onPressed: _changed ? _save : null,
        ),
      ],
    );
  }
}

class _PhotoPreview extends StatelessWidget {
  const _PhotoPreview({required this.photo, required this.product});

  final PickedPhoto? photo;
  final Product? product;

  static const _size = 96.0;

  @override
  Widget build(BuildContext context) {
    final picked = photo;
    final existing = product?.imageUrl;
    final Widget child;
    final String label;
    if (picked != null) {
      label = 'Foto baru sudah dipilih';
      child = ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Image.memory(
          picked.bytes,
          width: _size,
          height: _size,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => const _NoPhoto(),
        ),
      );
    } else if (existing != null) {
      label = 'Foto barang saat ini';
      child = ProductPhoto(
        name: product!.name,
        imageUrl: existing,
        size: _size,
      );
    } else {
      label = 'Belum ada foto';
      child = const _NoPhoto();
    }
    return Semantics(image: true, label: label, child: child);
  }
}

class _NoPhoto extends StatelessWidget {
  const _NoPhoto();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: _PhotoPreview._size,
      height: _PhotoPreview._size,
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.borderStrong),
      ),
      child: const Icon(
        Icons.photo_camera_outlined,
        size: 32,
        color: AppColors.textSecondary,
      ),
    );
  }
}
