import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../core/format/rupiah.dart';
import '../domain/auth_repository.dart';
import 'auth_controller.dart';

/// Merah untuk teks tombol hapus. `AppColors.danger` hanya 4,2:1 di atas latar halaman,
/// di bawah batas AA (4,5:1) untuk teks sekecil ini.
const deleteAccountTextColor = Color(0xFFB42318);

/// Konfirmasi hapus akun. Sukses = Ibu keluar otomatis (router mengalihkan ke layar masuk).
Future<void> showDeleteAccountDialog(BuildContext context) => showDialog<void>(
  context: context,
  builder: (_) => const _DeleteAccountDialog(),
);

class _DeleteAccountDialog extends ConsumerStatefulWidget {
  const _DeleteAccountDialog();

  @override
  ConsumerState<_DeleteAccountDialog> createState() =>
      _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<_DeleteAccountDialog> {
  bool _busy = false;
  bool _failed = false;
  AccountDeletionBlockedException? _blocked;

  Future<void> _delete() async {
    final auth = ref.read(authControllerProvider.notifier);
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await auth.deleteAccount();
      // Router biasanya sudah menutup dialog bersama halaman Profil. Kalau belum, tutup di sini.
      if (mounted) Navigator.of(context).pop();
    } on AccountDeletionBlockedException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _blocked = e;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final blocked = _blocked;
    return PopScope(
      canPop: !_busy,
      child: blocked == null ? _confirm() : _blockedDialog(blocked),
    );
  }

  Widget _confirm() {
    return AlertDialog(
      scrollable: true,
      title: const Text('Hapus akun NAURA?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Bila Ibu menghapus akun:'),
          const SizedBox(height: AppSpacing.sm),
          const _Bullet('Nama, nomor HP, dan RT Ibu dihapus dari NAURA.'),
          const _Bullet(
            'Ibu keluar dari semua HP, dan akun ini tidak bisa dibuka lagi.',
          ),
          const _Bullet(
            'Catatan uang (saldo dan riwayat patungan) tetap disimpan tanpa nama Ibu.',
          ),
          const SizedBox(height: AppSpacing.sm),
          const Text(
            'Akun hanya bisa dihapus bila tidak ada pesanan yang masih '
            'berjalan dan saldo dompet sudah nol. Penghapusan tidak bisa dibatalkan.',
          ),
          if (_failed) ...[
            const SizedBox(height: AppSpacing.md),
            Semantics(
              liveRegion: true,
              child: const Text(
                'Akun belum terhapus. Periksa sinyal Ibu, lalu coba lagi.',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: deleteAccountTextColor,
                ),
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: _busy ? null : _delete,
          style: TextButton.styleFrom(foregroundColor: deleteAccountTextColor),
          child: _busy
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: deleteAccountTextColor,
                    semanticsLabel: 'Menghapus akun',
                  ),
                )
              : const Text('Hapus akun'),
        ),
      ],
    );
  }

  Widget _blockedDialog(AccountDeletionBlockedException blocked) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Akun belum bisa dihapus'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Selesaikan dulu hal berikut, lalu coba lagi:'),
          const SizedBox(height: AppSpacing.sm),
          if (blocked.activeOrders)
            const _Bullet(
              'Masih ada pesanan yang berjalan dan dana Ibu masih ditahan. '
              'Tunggu sampai pesanan selesai atau patungannya dibatalkan.',
            ),
          if (blocked.balance > 0)
            _Bullet(
              'Saldo dompet Ibu masih ${formatRupiah(blocked.balance)}. '
              'Saldo harus nol sebelum akun dihapus.',
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Mengerti'),
        ),
      ],
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(right: AppSpacing.sm),
            child: Text('•', style: TextStyle(color: AppColors.textSecondary)),
          ),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
