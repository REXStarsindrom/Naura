import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/api_assistant_repository.dart';
import '../domain/assistant.dart';

final assistantRepositoryProvider = Provider<AssistantRepository>(
  (ref) => ApiAssistantRepository(ref.watch(apiClientProvider)),
);

/// Batas yang sama dengan server (`config/ai.php`): lebih dari ini ditolak 422.
const maxHistoryMessages = 20;
const maxMessageChars = 1000;

class AssistantState {
  const AssistantState({
    this.messages = const [],
    this.sending = false,
    this.failure,
  });

  final List<ChatMessage> messages;
  final bool sending;

  /// Galat dari permintaan terakhir. Pertanyaannya tetap ada di [messages], jadi bisa dikirim ulang.
  final AssistantFailure? failure;
}

/// Riwayat hanya di memori: hilang saat aplikasi ditutup atau berganti akun.
final assistantControllerProvider =
    NotifierProvider<AssistantController, AssistantState>(
      AssistantController.new,
    );

class AssistantController extends Notifier<AssistantState> {
  /// Naik setiap kali riwayat dikosongkan (ganti akun), supaya jawaban yang telat tiba tidak masuk ke akun baru.
  int _epoch = 0;

  @override
  AssistantState build() {
    ref.watch(currentUserIdProvider);
    _epoch++;
    return const AssistantState();
  }

  Future<void> send(String raw) async {
    final text = raw.trim();
    if (text.isEmpty || state.sending) return;
    state = AssistantState(
      messages: [
        ...state.messages,
        ChatMessage(role: ChatRole.user, text: text),
      ],
      sending: true,
    );
    await _ask();
  }

  /// Kirim ulang pertanyaan terakhir yang gagal, tanpa menambah pesan.
  Future<void> retry() async {
    if (state.sending || state.failure == null) return;
    state = AssistantState(messages: state.messages, sending: true);
    await _ask();
  }

  Future<void> _ask() async {
    final epoch = _epoch;
    try {
      final reply = await ref
          .read(assistantRepositoryProvider)
          .chat(_history());
      if (epoch != _epoch) return;
      state = AssistantState(messages: [...state.messages, reply]);
    } catch (e) {
      if (epoch != _epoch) return;
      state = AssistantState(
        messages: state.messages,
        failure: e is AssistantException ? e.failure : AssistantFailure.other,
      );
    }
  }

  /// Dua puluh pesan terakhir, dimulai dari pesan pengguna, jawaban panjang dipotong ke batas server.
  List<ChatMessage> _history() {
    final recent = state.messages.length > maxHistoryMessages
        ? state.messages.sublist(state.messages.length - maxHistoryMessages)
        : state.messages;
    final firstUser = recent.indexWhere((m) => m.role == ChatRole.user);
    return [
      for (final m in recent.skip(firstUser < 0 ? 0 : firstUser))
        ChatMessage(
          role: m.role,
          text: m.text.length > maxMessageChars
              ? m.text.substring(0, maxMessageChars)
              : m.text,
        ),
    ];
  }
}
