import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../core/motion/motion.dart';
import '../../../core/widgets/page_header.dart';
import 'assistant_controller.dart';
import 'widgets/chat_bubbles.dart';

/// Tiga contoh yang bisa diketuk dan benar-benar dikirim. Semuanya bisa dijawab dari data patungan di RT.
const assistantSuggestions = [
  'Patungan apa saja yang masih terbuka?',
  'Barang apa yang paling hemat kalau ikut patungan?',
  'Patungan mana yang kuotanya hampir penuh?',
];

/// Tab Asisten: tanya jawab soal barang dan harga patungan di RT. Riwayat hanya di memori.
class AssistantPage extends ConsumerStatefulWidget {
  const AssistantPage({super.key});

  @override
  ConsumerState<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends ConsumerState<AssistantPage>
    with WidgetsBindingObserver {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Papan ketik naik atau turun: jawaban terakhir harus tetap terlihat di atas kolom input.
  @override
  void didChangeMetrics() => _scrollToEnd();

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      if (Motion.reduced(context)) {
        _scroll.jumpTo(end);
      } else {
        _scroll
            .animateTo(end, duration: Motion.base, curve: Motion.settle)
            .then((_) {
              // Daftar malas: tinggi gelembung baru baru terukur setelah tergulir, jadi ujungnya bergeser.
              if (mounted && _scroll.hasClients) {
                _scroll.jumpTo(_scroll.position.maxScrollExtent);
              }
            });
      }
    });
  }

  void _send(String text) {
    if (text.trim().isEmpty || ref.read(assistantControllerProvider).sending) {
      return;
    }
    HapticFeedback.selectionClick();
    _input.clear();
    ref.read(assistantControllerProvider.notifier).send(text);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(assistantControllerProvider);
    ref.listen(assistantControllerProvider, (prev, next) {
      if (prev?.messages.length != next.messages.length ||
          prev?.sending != next.sending ||
          prev?.failure != next.failure) {
        _scrollToEnd();
      }
    });
    final empty = s.messages.isEmpty && !s.sending && s.failure == null;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                controller: _scroll,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: PageHeader('Asisten NAURA'),
                  ),
                  const AiNote(),
                  if (empty)
                    SuggestionList(
                      suggestions: assistantSuggestions,
                      onPick: _send,
                    ),
                  for (final m in s.messages) MessageBubble(message: m),
                  if (s.sending) const TypingBubble(),
                  if (s.failure != null && !s.sending)
                    ErrorBubble(
                      failure: s.failure!,
                      onRetry: () => ref
                          .read(assistantControllerProvider.notifier)
                          .retry(),
                    ),
                ],
              ),
            ),
            Composer(
              controller: _input,
              sending: s.sending,
              onSend: () => _send(_input.text),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kolom tulis. Tombol kirim mati saat kosong atau saat jawaban sedang ditunggu.
class Composer extends StatelessWidget {
  const Composer({
    super.key,
    required this.controller,
    required this.sending,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.sm,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                minLines: 1,
                maxLines: 4,
                maxLength: maxMessageChars,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                style: const TextStyle(
                  fontSize: 15.5,
                  color: AppColors.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'Tanya soal barang atau patungan',
                  hintStyle: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 15.5,
                  ),
                  counterText: '',
                  filled: true,
                  fillColor: AppColors.surfaceMuted,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.md,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            // Mendengarkan teks supaya tombol hidup begitu ada isinya.
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, _) => IconButton.filled(
                tooltip: 'Kirim pertanyaan',
                onPressed: sending || value.text.trim().isEmpty ? null : onSend,
                icon: const Icon(Icons.arrow_upward_rounded),
                style: IconButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.textOnPrimary,
                  disabledBackgroundColor: AppColors.border,
                  disabledForegroundColor: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
