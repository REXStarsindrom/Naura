import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../domain/assistant.dart';

const _hPad = AppSpacing.lg;

/// Pesan galat per jenis. Teksnya dari app, bukan dari server, supaya tidak ada detail hulu yang bocor ke layar.
String assistantFailureText(AssistantFailure f) => switch (f) {
  AssistantFailure.notConfigured => 'Asisten belum diaktifkan di server.',
  AssistantFailure.busy => 'Asisten sedang sibuk. Coba lagi sebentar lagi.',
  AssistantFailure.dailyLimit =>
    'Batas pertanyaan hari ini sudah tercapai. Coba lagi besok.',
  AssistantFailure.throttled => 'Terlalu banyak pertanyaan dalam satu menit. Tunggu sebentar, lalu kirim ulang.',
  AssistantFailure.network =>
    'Tidak bisa terhubung ke server. Periksa sambungan Ibu, lalu kirim ulang.',
  AssistantFailure.other => 'Asisten belum bisa menjawab. Coba kirim ulang.',
};

/// Penanda bahwa lawan bicara adalah AI, dan jawabannya bisa keliru.
class AiNote extends StatelessWidget {
  const AiNote({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(_hPad, 0, _hPad, AppSpacing.md),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.primarySoft,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.primaryBorder),
        ),
        child: const Padding(
          padding: EdgeInsets.all(AppSpacing.md),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'Asisten AI. ',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                TextSpan(
                  text:
                      'Jawabannya dibuat otomatis dari data patungan di RT Ibu dan bisa keliru. '
                      'Cek lagi di halaman patungan sebelum ikut.',
                ),
              ],
            ),
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Keadaan kosong: contoh pertanyaan yang langsung terkirim saat diketuk.
class SuggestionList extends StatelessWidget {
  const SuggestionList({
    super.key,
    required this.suggestions,
    required this.onPick,
  });

  final List<String> suggestions;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(_hPad, AppSpacing.md, _hPad, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Tanya soal belanja patungan',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          const Text(
            'Ketuk salah satu contoh, atau tulis pertanyaan Ibu sendiri.',
            style: TextStyle(
              fontSize: 14,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          for (final q in suggestions)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: OutlinedButton(
                onPressed: () => onPick(q),
                style: OutlinedButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.md,
                  ),
                ),
                child: Text(q, textAlign: TextAlign.left),
              ),
            ),
        ],
      ),
    );
  }
}

/// Bingkai satu giliran: label pengirim di atas, gelembung di bawahnya.
class _Turn extends StatelessWidget {
  const _Turn({required this.mine, required this.child, this.below});

  final bool mine;
  final Widget child;
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    final maxWidth = MediaQuery.sizeOf(context).width * 0.86;
    return Padding(
      padding: const EdgeInsets.fromLTRB(_hPad, 0, _hPad, AppSpacing.md),
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Column(
            crossAxisAlignment: mine
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              if (!mine)
                const Padding(
                  padding: EdgeInsets.only(left: 4, bottom: 4),
                  child: Text(
                    'Asisten AI',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              child,
              ?below,
            ],
          ),
        ),
      ),
    );
  }
}

BoxDecoration _bubble({required Color color, Color? border}) => BoxDecoration(
  color: color,
  borderRadius: BorderRadius.circular(AppRadius.lg),
  border: border == null ? null : Border.all(color: border),
);

class MessageBubble extends StatelessWidget {
  const MessageBubble({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final mine = message.role == ChatRole.user;
    final bubble = DecoratedBox(
      decoration: mine
          ? _bubble(color: AppColors.primary)
          : _bubble(color: AppColors.surface, border: AppColors.border),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Text(
          message.text,
          style: TextStyle(
            fontSize: 15,
            height: 1.4,
            color: mine ? AppColors.textOnPrimary : AppColors.textPrimary,
          ),
        ),
      ),
    );
    return _Turn(
      mine: mine,
      below: message.references.isEmpty
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Wrap(
                spacing: AppSpacing.sm,
                children: [
                  for (final r in message.references) ReferenceChip(item: r),
                ],
              ),
            ),
      child: bubble,
    );
  }
}

/// Membuka detail patungan yang disebut jawaban.
class ReferenceChip extends StatelessWidget {
  const ReferenceChip({super.key, required this.item});

  final PatunganRef item;

  @override
  Widget build(BuildContext context) {
    void open() => context.push('/patungan/${Uri.encodeComponent(item.id)}');
    // Nama "Beras" saja ambigu untuk sebuah tombol: pembaca layar membaca aksinya juga.
    return Semantics(
      // container: tanpa ini labelnya menempel ke teks jawaban dan dua chip tidak bisa dipilih terpisah.
      container: true,
      button: true,
      label: 'Buka patungan ${item.name}',
      onTap: open,
      excludeSemantics: true,
      child: ActionChip(
        avatar: const Icon(
          Icons.storefront_outlined,
          size: 18,
          color: AppColors.primary,
        ),
        label: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        tooltip: 'Buka patungan ${item.name}',
        labelStyle: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: AppColors.primaryDark,
        ),
        backgroundColor: AppColors.primarySoft,
        side: const BorderSide(color: AppColors.primaryBorder),
        onPressed: open,
      ),
    );
  }
}

/// Gelembung menunggu jawaban.
class TypingBubble extends StatelessWidget {
  const TypingBubble({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: 'Asisten sedang menyiapkan jawaban',
      child: ExcludeSemantics(
        child: _Turn(
          mine: false,
          child: DecoratedBox(
            decoration: _bubble(
              color: AppColors.surface,
              border: AppColors.border,
            ),
            child: const Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Shimmer(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonBox(width: 190, height: 12),
                        SizedBox(height: AppSpacing.sm),
                        SkeletonBox(width: 120, height: 12),
                      ],
                    ),
                  ),
                  SizedBox(height: AppSpacing.sm),
                  Text(
                    'Sedang menyiapkan jawaban',
                    style: TextStyle(
                      fontSize: 12.5,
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

/// Permintaan gagal: pertanyaan tidak hilang, tinggal dikirim ulang.
class ErrorBubble extends StatelessWidget {
  const ErrorBubble({super.key, required this.failure, required this.onRetry});

  final AssistantFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: _Turn(
        mine: false,
        child: DecoratedBox(
          decoration: _bubble(
            color: AppColors.dangerSoft,
            border: AppColors.danger,
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  assistantFailureText(failure),
                  style: const TextStyle(
                    fontSize: 14.5,
                    height: 1.4,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                OutlinedButton(
                  onPressed: onRetry,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.surface,
                  ),
                  child: const Text('Kirim ulang'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
