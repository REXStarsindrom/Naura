enum ChatRole { user, assistant }

/// Rujukan ke satu patungan yang disebut jawaban. Membuka `/patungan/:id`.
class PatunganRef {
  const PatunganRef({required this.id, required this.name});

  final String id;
  final String name;
}

class ChatMessage {
  const ChatMessage({
    required this.role,
    required this.text,
    this.references = const [],
  });

  final ChatRole role;
  final String text;
  final List<PatunganRef> references;
}

enum AssistantFailure {
  /// Server belum diberi kunci Claude (`AI_NOT_CONFIGURED`).
  notConfigured,

  /// Claude sedang sibuk atau tidak terjangkau (`AI_BUSY`).
  busy,

  /// Batas pertanyaan harian (`AI_DAILY_LIMIT`).
  dailyLimit,

  /// Batas per menit (429 tanpa kode).
  throttled,

  /// Tidak sampai ke server: putus, habis waktu.
  network,
  other,
}

class AssistantException implements Exception {
  const AssistantException(this.failure);

  final AssistantFailure failure;
}

abstract interface class AssistantRepository {
  /// [history] urut lama ke baru, berakhir di pesan pengguna. Melempar [AssistantException].
  Future<ChatMessage> chat(List<ChatMessage> history);
}
