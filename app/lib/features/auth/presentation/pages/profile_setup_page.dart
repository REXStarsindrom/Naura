import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../core/motion/motion.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../../../core/widgets/mint_backdrop.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../domain/auth_user.dart';
import '../auth_controller.dart';

/// Nama panggilan dan RT. Dipakai dua kali: sekali jalan setelah verifikasi pertama, dan sebagai
/// "Ubah nama dan RT" dari tab Profil ([editing]). RT menentukan patungan mana yang tampil, jadi wajib diisi.
class ProfileSetupPage extends ConsumerStatefulWidget {
  const ProfileSetupPage({super.key, this.editing = false});

  final bool editing;

  @override
  ConsumerState<ProfileSetupPage> createState() => _ProfileSetupPageState();
}

class _ProfileSetupPageState extends ConsumerState<ProfileSetupPage> {
  final _name = TextEditingController();
  int? _rtId;
  bool _saving = false;
  String _originalName = '';
  int? _originalRtId;

  @override
  void initState() {
    super.initState();
    if (widget.editing) {
      final user = ref.read(authControllerProvider).value;
      _originalName = user?.name ?? '';
      _originalRtId = user?.rt?.id;
      _name.text = _originalName;
      _rtId = _originalRtId;
    }
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  // Saat mengubah, Simpan baru aktif kalau memang ada yang berbeda.
  bool get _changed =>
      !widget.editing ||
      _name.text.trim() != _originalName ||
      _rtId != _originalRtId;

  bool get _valid => _name.text.trim().length >= 2 && _rtId != null && _changed;

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .updateProfile(name: _name.text.trim(), rtId: _rtId!);
      HapticFeedback.mediumImpact();
      if (widget.editing && mounted) {
        final messenger = ScaffoldMessenger.of(context);
        context.pop();
        messenger.showSnackBar(
          const SnackBar(content: Text('Profil tersimpan.')),
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Belum tersimpan. Periksa sinyal lalu coba lagi.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final rts = ref.watch(rtsProvider);

    return Scaffold(
      body: MintBackdrop(
        child: SafeArea(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xxl,
              32,
              AppSpacing.xxl,
              AppSpacing.xxl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.editing)
                  IconButton(
                    tooltip: 'Kembali',
                    // Rata kiri dengan judul di bawahnya.
                    alignment: Alignment.centerLeft,
                    padding: EdgeInsets.zero,
                    onPressed: () => context.pop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                FadeSlideIn(
                  child: Text(
                    widget.editing ? 'Ubah profil' : 'Satu langkah lagi',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                FadeSlideIn(
                  index: 1,
                  child: Text(
                    widget.editing
                        ? 'Mengganti RT mengganti daftar patungan yang Ibu lihat.'
                        : 'Nama dan RT dipakai untuk menampilkan patungan di lingkungan Ibu.',
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.4,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                FadeSlideIn(
                  index: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Nama panggilan',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.done,
                        maxLength: 60,
                        autofillHints: const [AutofillHints.name],
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Contoh: Bu Sari',
                          counterText: '',
                          filled: true,
                          fillColor: AppColors.surface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            borderSide: const BorderSide(
                              color: AppColors.border,
                              width: 1.5,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            borderSide: const BorderSide(
                              color: AppColors.border,
                              width: 1.5,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            borderSide: const BorderSide(
                              color: AppColors.primary,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const FadeSlideIn(
                  index: 3,
                  child: Text(
                    'RT tempat tinggal',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 8),
                rts.when(
                  loading: () => const Shimmer(
                    child: Column(
                      children: [
                        SkeletonBox(height: 64, radius: AppRadius.md),
                        SizedBox(height: 10),
                        SkeletonBox(height: 64, radius: AppRadius.md),
                      ],
                    ),
                  ),
                  error: (_, _) =>
                      ErrorView(onRetry: () => ref.invalidate(rtsProvider)),
                  data: (list) => Column(
                    children: [
                      for (var i = 0; i < list.length; i++)
                        FadeSlideIn(
                          index: 4 + i,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _RtTile(
                              rt: list[i],
                              selected: _rtId == list[i].id,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                // Memilih RT berarti nama sudah selesai: tutup keyboard supaya tombol Simpan terlihat.
                                FocusManager.instance.primaryFocus?.unfocus();
                                setState(() => _rtId = list[i].id);
                              },
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  title: widget.editing
                      ? 'Simpan perubahan'
                      : 'Simpan dan lihat patungan',
                  loading: _saving,
                  onPressed: _valid ? _save : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RtTile extends StatelessWidget {
  const _RtTile({
    required this.rt,
    required this.selected,
    required this.onTap,
  });

  final Rt rt;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: Motion.scaled(context, Motion.base),
        curve: Motion.settle,
        decoration: BoxDecoration(
          color: selected ? AppColors.primarySoft : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 2 : 1.5,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rt.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Kel. ${rt.kelurahan}',
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedScale(
                    scale: selected ? 1 : 0,
                    duration: Motion.scaled(context, Motion.base),
                    curve: Motion.spring,
                    child: const Icon(
                      Icons.check_circle_rounded,
                      color: AppColors.primary,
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
