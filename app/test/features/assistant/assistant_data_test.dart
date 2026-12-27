import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:naura_mobile/core/network/api_client.dart';
import 'package:naura_mobile/features/assistant/data/api_assistant_repository.dart';
import 'package:naura_mobile/features/assistant/domain/assistant.dart';
import 'package:naura_mobile/features/assistant/presentation/assistant_controller.dart';
import 'package:naura_mobile/features/auth/presentation/auth_controller.dart';

import '../../support/assistant_fakes.dart';

ChatMessage ask(String text) => ChatMessage(role: ChatRole.user, text: text);

http.Response jsonResponse(int status, Object body) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

ApiAssistantRepository repoFor(
  http.Response Function(http.Request) answer, {
  List<http.Request>? spy,
}) => ApiAssistantRepository(
  ApiClient(
    client: MockClient((req) async {
      spy?.add(req);
      return answer(req);
    }),
    baseUrl: 'http://srv.test',
    token: () => 'tok-1',
  ),
);

Future<AssistantFailure> failureOf(ApiAssistantRepository repo) async {
  try {
    await repo.chat([ask('Halo')]);
  } on AssistantException catch (e) {
    return e.failure;
  }
  fail('seharusnya melempar AssistantException');
}

void main() {
  group('ApiAssistantRepository', () {
    test('mengirim riwayat ke /ai/chat dengan Bearer dan membaca jawaban dan rujukan', () async {
      final spy = <http.Request>[];
      final repo = repoFor(
        (_) => jsonResponse(200, {
          'reply': 'Beras Rp13.000 per kg.',
          'references': [
            {'type': 'patungan', 'id': 'beras-1', 'name': 'Beras'},
            {'type': 'lain', 'id': 'x', 'name': 'Diabaikan'},
          ],
        }),
        spy: spy,
      );

      final reply = await repo.chat([
        ask('Halo'),
        const ChatMessage(role: ChatRole.assistant, text: 'Hai Ibu'),
        ask('Harga beras?'),
      ]);

      final r = spy.single;
      expect(r.method, 'POST');
      expect(r.url.toString(), 'http://srv.test/api/v1/ai/chat');
      expect(r.headers['authorization'], 'Bearer tok-1');
      expect(jsonDecode(r.body), {
        'messages': [
          {'role': 'user', 'content': 'Halo'},
          {'role': 'assistant', 'content': 'Hai Ibu'},
          {'role': 'user', 'content': 'Harga beras?'},
        ],
      });
      expect(reply.role, ChatRole.assistant);
      expect(reply.text, 'Beras Rp13.000 per kg.');
      expect(
        [for (final p in reply.references) (p.id, p.name)],
        [('beras-1', 'Beras')],
      );
    });

    test('kode galat server dipetakan ke jenis galat yang tepat', () async {
      Future<AssistantFailure> fails(int status, Object body) =>
          failureOf(repoFor((_) => jsonResponse(status, body)));

      expect(
        await fails(503, {'error': 'AI_NOT_CONFIGURED', 'message': 'x'}),
        AssistantFailure.notConfigured,
      );
      expect(
        await fails(503, {'error': 'AI_BUSY', 'message': 'x'}),
        AssistantFailure.busy,
      );
      expect(
        await fails(429, {'error': 'AI_DAILY_LIMIT', 'message': 'x'}),
        AssistantFailure.dailyLimit,
      );
      // Batas per menit dari Laravel: 429 tanpa kode.
      expect(
        await fails(429, {'message': 'Too Many Attempts.'}),
        AssistantFailure.throttled,
      );
      expect(
        await fails(502, {'error': 'AI_UPSTREAM_ERROR', 'message': 'x'}),
        AssistantFailure.other,
      );
      expect(
        await fails(422, {'message': 'x', 'errors': {}}),
        AssistantFailure.other,
      );
      expect(
        await fails(500, {'message': 'Server Error'}),
        AssistantFailure.other,
      );
    });

    test(
      'jaringan putus atau habis waktu = network, isi jawaban rusak = other',
      () async {
        final offline = ApiAssistantRepository(
          ApiClient(
            client: MockClient((_) async => throw const SocketException('x')),
            baseUrl: 'http://srv.test',
          ),
        );
        expect(await failureOf(offline), AssistantFailure.network);

        final slow = ApiAssistantRepository(
          ApiClient(
            client: MockClient((_) async => throw TimeoutException('x')),
            baseUrl: 'http://srv.test',
          ),
        );
        expect(await failureOf(slow), AssistantFailure.network);

        expect(
          await failureOf(repoFor((_) => jsonResponse(200, {'oops': 1}))),
          AssistantFailure.other,
        );
        expect(
          await failureOf(
            repoFor((_) => jsonResponse(200, ['bukan', 'objek'])),
          ),
          AssistantFailure.other,
        );
      },
    );
  });

  group('AssistantController', () {
    late FakeAssistantRepository repo;

    ProviderContainer make({int? userId = 7}) {
      repo = FakeAssistantRepository();
      final c = ProviderContainer(
        retry: (_, _) => null,
        overrides: [
          assistantRepositoryProvider.overrideWithValue(repo),
          currentUserIdProvider.overrideWithValue(userId),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    AssistantController notifier(ProviderContainer c) =>
        c.read(assistantControllerProvider.notifier);
    AssistantState state(ProviderContainer c) =>
        c.read(assistantControllerProvider);

    test(
      'kirim: pertanyaan masuk dulu, jawaban menyusul, sending kembali false',
      () async {
        final c = make();
        repo.gate = Completer<void>();
        repo.outcomes.add(assistantReply('Ada beras.'));

        final f = notifier(c).send('  Ada beras?  ');
        expect(state(c).sending, isTrue);
        expect([for (final m in state(c).messages) m.text], ['Ada beras?']);

        repo.gate!.complete();
        await f;
        expect(state(c).sending, isFalse);
        expect(state(c).failure, isNull);
        expect(
          [for (final m in state(c).messages) m.role],
          [ChatRole.user, ChatRole.assistant],
        );
      },
    );

    test(
      'teks kosong atau hanya spasi, dan kirim saat masih menunggu, diabaikan',
      () async {
        final c = make();
        await notifier(c).send('   ');
        expect(repo.calls, isEmpty);

        repo.gate = Completer<void>();
        final first = notifier(c).send('Satu');
        await notifier(c).send('Dua');
        expect(repo.calls, hasLength(1));
        repo.gate!.complete();
        await first;
        expect(state(c).messages.map((m) => m.text), [
          'Satu',
          'Jawaban contoh.',
        ]);
      },
    );

    test('galat: pertanyaan tetap ada, retry memakai riwayat yang sama tanpa menambah pesan', () async {
      final c = make();
      repo.outcomes
        ..add(const AssistantException(AssistantFailure.busy))
        ..add(assistantReply('Sudah bisa.'));

      await notifier(c).send('Tolong cek');
      expect(state(c).failure, AssistantFailure.busy);
      expect(state(c).sending, isFalse);
      expect(state(c).messages.map((m) => m.text), ['Tolong cek']);

      await notifier(c).retry();
      expect(state(c).failure, isNull);
      expect(state(c).messages.map((m) => m.text), [
        'Tolong cek',
        'Sudah bisa.',
      ]);
      expect(repo.calls.map((h) => h.map((m) => m.text).toList()), [
        ['Tolong cek'],
        ['Tolong cek'],
      ]);
    });

    test(
      'retry tanpa galat tidak melakukan apa pun; galat tak dikenal jadi other',
      () async {
        final c = make();
        await notifier(c).retry();
        expect(repo.calls, isEmpty);

        repo.outcomes.add(StateError('tak terduga'));
        await notifier(c).send('Halo');
        expect(state(c).failure, AssistantFailure.other);
      },
    );

    test('riwayat dikirim maksimal 20 pesan, dimulai dari pesan pengguna, jawaban panjang dipotong', () async {
      final c = make();
      // 25 giliran: pertanyaan pendek, jawaban 1.500 huruf.
      for (var i = 0; i < 25; i++) {
        repo.outcomes.add(assistantReply('J$i${'x' * 1500}'));
        await notifier(c).send('T$i');
      }
      repo.calls.clear();
      repo.outcomes.add(assistantReply('Terakhir'));
      await notifier(c).send('Pertanyaan baru');

      final sent = repo.calls.single;
      expect(sent.length, lessThanOrEqualTo(maxHistoryMessages));
      expect(sent.first.role, ChatRole.user);
      expect(sent.last.text, 'Pertanyaan baru');
      expect(sent.last.role, ChatRole.user);
      expect(sent.every((m) => m.text.length <= maxMessageChars), isTrue);
      // Riwayat di layar tidak dipotong.
      expect(state(c).messages.length, 52);
    });

    test('ganti akun mengosongkan riwayat, dan jawaban yang telat tiba tidak masuk ke akun baru', () async {
      repo = FakeAssistantRepository();
      final user = StateProvider0();
      final c = ProviderContainer(
        retry: (_, _) => null,
        overrides: [
          assistantRepositoryProvider.overrideWithValue(repo),
          currentUserIdProvider.overrideWith((ref) => ref.watch(user.provider)),
        ],
      );
      addTearDown(c.dispose);
      c.read(user.provider.notifier).set(7);
      await notifier(c).send('Halo dari akun 7');
      expect(state(c).messages, hasLength(2));

      repo.gate = Completer<void>();
      final late = notifier(c).send('Pertanyaan telat');
      c.read(user.provider.notifier).set(8);
      expect(state(c).messages, isEmpty);
      expect(state(c).sending, isFalse);

      repo.gate!.complete();
      await late;
      expect(state(c).messages, isEmpty);
      expect(state(c).failure, isNull);
    });
  });
}

/// Pengganti kecil untuk mengubah id pengguna di tengah test.
class StateProvider0 {
  late final provider = NotifierProvider<_IdNotifier, int?>(_IdNotifier.new);
}

class _IdNotifier extends Notifier<int?> {
  @override
  int? build() => null;

  void set(int? v) => state = v;
}
