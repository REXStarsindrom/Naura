import 'dart:async';

import 'package:naura_mobile/features/assistant/domain/assistant.dart';

ChatMessage assistantReply(
  String text, {
  List<PatunganRef> references = const [],
}) => ChatMessage(role: ChatRole.assistant, text: text, references: references);

/// Asisten palsu. Jawaban diambil dari antrean [outcomes] (ChatMessage = jawaban, lainnya dilempar);
/// kalau antrean kosong, menjawab teks tetap.
class FakeAssistantRepository implements AssistantRepository {
  /// Riwayat yang diterima server, satu entri per panggilan.
  final calls = <List<ChatMessage>>[];
  final outcomes = <Object>[];

  /// Kalau diisi, panggilan menunggu sampai selesai: menahan jawaban di tengah jalan.
  Completer<void>? gate;

  @override
  Future<ChatMessage> chat(List<ChatMessage> history) async {
    calls.add(List.of(history));
    await gate?.future;
    if (outcomes.isEmpty) return assistantReply('Jawaban contoh.');
    final next = outcomes.removeAt(0);
    if (next is ChatMessage) return next;
    throw next;
  }
}
