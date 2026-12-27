import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../core/format/tanggal.dart';
import '../../../core/network/api_client.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/skeleton.dart';
import '../domain/approval.dart';
import 'approval_controller.dart';
import 'widgets/approval_status_chip.dart';

class ApprovalDetailPage extends ConsumerStatefulWidget {
  const ApprovalDetailPage({super.key, required this.id});

  /// Dari alamat rute, jadi bisa saja bukan angka.
  final String id;

  @override
  ConsumerState<ApprovalDetailPage> createState() => _ApprovalDetailPageState();
}

class _ApprovalDetailPageState extends ConsumerState<ApprovalDetailPage> {
  /// Keputusan yang sedang dikirim, null = tidak ada.
  ApprovalDecision? _sending;

  /// Jawaban server atas keputusan kita. Dipakai selama daftar belum selesai dimuat ulang.
  Approval? _decided;

  /// Pesan di atas tombol: keputusan bentrok (409) atau gagal terkirim.
  String? _notice;

  Future<void> _decide(Approval approval, ApprovalDecision decision) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) =>
          _ConfirmDialog(approval: approval, decision: decision),
    );
    if (yes != true || !mounted) return;

    setState(() {
      _sending = decision;
      _notice = null;
    });
    try {
      final result = await ref
          .read(approvalActionsProvider)
          .decide(approval, decision);
      HapticFeedback.mediumImpact();
      _decided = result;
    } on ApprovalAlreadyDecidedException {
      _notice = 'Usulan ini sudah diputuskan di tempat lain. Status terbarunya tampil di bawah.';
    } on ApprovalForbiddenException {
      _notice =
          'Usulan ini bukan untuk Ibu, jadi tidak bisa diputuskan dari sini.';
    } on ApiException catch (e) {
      _notice = e.statusCode == 429
          ? 'Terlalu sering mencoba. Tunggu sebentar lalu coba lagi.'
          : 'Keputusan belum terkirim. Coba lagi.';
    } catch (_) {
      _notice = 'Keputusan belum terkirim. Periksa sinyal Ibu lalu coba lagi.';
    } finally {
      if (mounted) setState(() => _sending = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = int.tryParse(widget.id);
    final approvals = ref.watch(approvalsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Detail usulan')),
      body: approvals.when(
        loading: () => const Shimmer(
          child: Padding(
            padding: EdgeInsets.all(AppSpacing.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 150, height: 26, radius: 999),
                SizedBox(height: AppSpacing.lg),
                SkeletonBox(height: 28),
                SizedBox(height: AppSpacing.md),
                SkeletonBox(height: 120, radius: AppRadius.lg),
              ],
            ),
          ),
        ),
        error: (_, _) => ErrorView(
          message: 'Usulan belum bisa dimuat. Periksa sinyal Ibu.',
          onRetry: () => ref.invalidate(approvalsProvider),
        ),
        data: (list) {
          final fromList = list.where((a) => a.id == id).firstOrNull;
          if (fromList == null) return const _NotFound();
          // Daftar yang belum sempat dimuat ulang masih menyebut menunggu; keputusan kita lebih baru.
          final shown =
              _decided != null &&
                  _decided!.id == fromList.id &&
                  fromList.isPending
              ? _decided!
              : fromList;
          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: ref.read(approvalActionsProvider).refresh,
            child: _Content(
              approval: shown,
              sending: _sending,
              notice: _notice,
              onDecide: (d) => _decide(shown, d),
              onCheck: ref.read(approvalActionsProvider).refresh,
            ),
          );
        },
      ),
    );
  }
}

class _NotFound extends StatelessWidget {
  const _NotFound();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Usulan ini tidak ditemukan. Mungkin bukan untuk Ibu, atau sudah dihapus.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, height: 1.4),
          ),
          const SizedBox(height: AppSpacing.lg),
          OutlinedButton(
            onPressed: () => Navigator.of(context).maybePop(),
            child: const Text('Kembali ke daftar'),
          ),
        ],
      ),
    ),
  );
}

class _Content extends StatelessWidget {
  const _Content({
    required this.approval,
    required this.sending,
    required this.notice,
    required this.onDecide,
    required this.onCheck,
  });

  final Approval approval;
  final ApprovalDecision? sending;
  final String? notice;
  final void Function(ApprovalDecision) onDecide;
  final Future<void> Function() onCheck;

  @override
  Widget build(BuildContext context) {
    final busy = sending != null;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.xl),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: ApprovalStatusChip(approval.status),
        ),
        const SizedBox(height: AppSpacing.md),
        Semantics(
          header: true,
          child: Text(
            approval.title,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Yang akan terjadi kalau disetujui',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                approval.summary,
                style: const TextStyle(
                  fontSize: 16,
                  height: 1.5,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _Fact('Diusulkan oleh', approval.agentLabel),
        _Fact('Diusulkan pada', formatTanggal(approval.createdAt)),
        _Fact('Penerima', approval.assigneeName ?? 'Admin'),
        if (approval.decidedAt != null)
          _Fact('Diputuskan pada', formatTanggal(approval.decidedAt!)),
        const SizedBox(height: AppSpacing.lg),
        if (notice != null) _Notice(notice!),
        ..._outcome(context, busy),
      ],
    );
  }

  List<Widget> _outcome(BuildContext context, bool busy) {
    return switch (approval.status) {
      ApprovalStatus.pending => [
        PrimaryButton(
          title: 'Setujui usulan',
          loading: sending == ApprovalDecision.approve,
          onPressed: busy ? null : () => onDecide(ApprovalDecision.approve),
        ),
        const SizedBox(height: AppSpacing.md),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.danger,
            side: const BorderSide(color: AppColors.dangerSoft, width: 1.5),
            minimumSize: const Size.fromHeight(52),
          ),
          onPressed: busy ? null : () => onDecide(ApprovalDecision.reject),
          child: sending == ApprovalDecision.reject
              ? const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : const Text('Tolak usulan'),
        ),
      ],
      ApprovalStatus.approved => [
        const _Result(
          'Disetujui. Server sedang menjalankannya, biasanya hanya beberapa detik.',
        ),
        const SizedBox(height: AppSpacing.md),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
          ),
          onPressed: onCheck,
          child: const Text('Periksa status'),
        ),
      ],
      ApprovalStatus.executed => [
        _Result(
          approval.executedAt == null
              ? 'Sudah dijalankan server.'
              : 'Sudah dijalankan server pada ${formatTanggal(approval.executedAt!)}.',
        ),
      ],
      ApprovalStatus.rejected => [
        const _Result(
          'Ditolak. Usulan tidak dijalankan dan tidak ada yang berubah.',
        ),
      ],
      ApprovalStatus.failed => [
        _Result(
          'Disetujui, tetapi tidak bisa dijalankan'
          '${approval.error == null ? '.' : ': ${approval.error}'}',
          danger: true,
        ),
      ],
    };
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

class _Result extends StatelessWidget {
  const _Result(this.text, {this.danger = false});

  final String text;
  final bool danger;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: danger ? AppColors.dangerSoft : AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 15,
          height: 1.45,
          color: danger ? const Color(0xFFA82A2A) : AppColors.textPrimary,
        ),
      ),
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.warningSoft,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 14.5,
            height: 1.4,
            color: Color(0xFF92400E),
          ),
        ),
      ),
    ),
  );
}

class _ConfirmDialog extends StatelessWidget {
  const _ConfirmDialog({required this.approval, required this.decision});

  final Approval approval;
  final ApprovalDecision decision;

  @override
  Widget build(BuildContext context) {
    final approve = decision == ApprovalDecision.approve;
    return AlertDialog(
      title: Text(approve ? 'Setujui usulan ini?' : 'Tolak usulan ini?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(approval.summary),
            const SizedBox(height: AppSpacing.md),
            Text(
              approve
                  ? 'Begitu disetujui, server langsung menjalankannya dan tidak bisa dibatalkan dari sini.'
                  : 'Usulan tidak dijalankan dan tidak ada yang berubah.',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: approve
              ? null
              : TextButton.styleFrom(foregroundColor: AppColors.danger),
          child: Text(approve ? 'Ya, setujui' : 'Ya, tolak'),
        ),
      ],
    );
  }
}
