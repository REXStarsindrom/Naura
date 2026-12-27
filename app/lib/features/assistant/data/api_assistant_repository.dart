import '../../../core/network/api_client.dart';
import '../domain/assistant.dart';

class ApiAssistantRepository implements AssistantRepository {
  const ApiAssistantRepository(this._api);

  final ApiClient _api;

  /// Server boleh memanggil Claude beberapa putaran, jadi lebih longgar dari batas 10 detik bawaan.
  static const _timeout = Duration(seconds: 90);

  @override
  Future<ChatMessage> chat(List<ChatMessage> history) async {
    final Object? json;
    try {
      json = await _api.post('$apiV1/ai/chat', {
        'messages': [
          for (final m in history) {'role': m.role.name, 'content': m.text},
        ],
      }, timeout: _timeout);
    } on ApiException catch (e) {
      throw AssistantException(_failureFor(e));
    } catch (_) {
      throw const AssistantException(AssistantFailure.network);
    }

    try {
      final map = json as Map<String, dynamic>;
      return ChatMessage(
        role: ChatRole.assistant,
        text: map['reply'] as String,
        references: [
          for (final r
              in (map['references'] as List).cast<Map<String, dynamic>>())
            if (r['type'] == 'patungan')
              PatunganRef(id: r['id'] as String, name: r['name'] as String),
        ],
      );
    } catch (_) {
      throw const AssistantException(AssistantFailure.other);
    }
  }

  AssistantFailure _failureFor(ApiException e) =>
      switch ((e.statusCode, e.code)) {
        (503, 'AI_NOT_CONFIGURED') => AssistantFailure.notConfigured,
        (503, 'AI_BUSY') => AssistantFailure.busy,
        (429, 'AI_DAILY_LIMIT') => AssistantFailure.dailyLimit,
        (429, _) => AssistantFailure.throttled,
        _ => AssistantFailure.other,
      };
}
