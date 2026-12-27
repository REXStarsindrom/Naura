import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naura_mobile/core/network/api_client.dart';
import 'package:naura_mobile/features/auth/data/api_auth_repository.dart';
import 'package:naura_mobile/features/auth/domain/auth_repository.dart';
import 'package:naura_mobile/features/shell/naura_nav_bar.dart';

import '../../support/fakes.dart';

const profil = 4;

Finder inProfile(Finder f) =>
    find.descendant(of: find.byKey(const ValueKey('tab-$profil')), matching: f);

/// Menggulir daftar Profil sampai tombol Hapus akun ada dan terlihat, seperti jari Ibu.
/// ListView membangun anak secara malas, jadi di teks besar tombolnya baru ada setelah digulir.
Future<Finder> scrollToDeleteButton(WidgetTester t) async {
  final button = inProfile(find.text('Hapus akun'));
  await t.scrollUntilVisible(
    button,
    120,
    scrollable: inProfile(find.byType(Scrollable)).first,
  );
  await t.pumpAndSettle();
  return button;
}

Future<void> openProfile(WidgetTester t) async {
  await t.tap(find.text('Profil').last);
  await t.pumpAndSettle();
}

/// Profil terbuka, tombol Hapus akun sudah diketuk, dialog konfirmasi tampil.
Future<void> openDeleteDialog(WidgetTester t) async {
  await openProfile(t);
  final button = await scrollToDeleteButton(t);
  await t.tap(button);
  await t.pumpAndSettle();
}

Finder inDialog(Finder f) =>
    find.descendant(of: find.byType(AlertDialog), matching: f);

Finder confirmButton() => find
    .descendant(of: find.byType(AlertDialog), matching: find.byType(TextButton))
    .last;

void main() {
  group('layar Profil', () {
    testWidgets('Hapus akun menjelaskan akibatnya dan Batal tidak menghapus', (
      t,
    ) async {
      final h = Harness();
      await pumpNaura(t, h);
      await openDeleteDialog(t);

      expect(find.text('Hapus akun NAURA?'), findsOneWidget);
      expect(
        find.textContaining('Nama, nomor HP, dan RT Ibu dihapus'),
        findsOneWidget,
      );
      expect(
        find.textContaining('tetap disimpan tanpa nama Ibu'),
        findsOneWidget,
      );
      expect(find.textContaining('tidak bisa dibatalkan'), findsOneWidget);

      await t.tap(inDialog(find.text('Batal')));
      await t.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(h.auth.deleted, isFalse);
      expect(inProfile(find.text('Bu Sari')), findsOneWidget);
      expect(h.tokens.token, isNotNull);
    });

    testWidgets(
      'konfirmasi menghapus, mencabut token lokal, dan keluar otomatis',
      (t) async {
        final h = Harness();
        await pumpNaura(t, h);
        await openDeleteDialog(t);

        await t.tap(inDialog(find.text('Hapus akun')));
        await t.pumpAndSettle();

        expect(h.auth.deleted, isTrue);
        expect(h.tokens.token, isNull, reason: 'token di HP dibuang');
        expect(find.text('Masuk ke akun Ibu'), findsOneWidget);
        expect(
          find.byType(AlertDialog),
          findsNothing,
          reason: 'dialog tidak tertinggal',
        );
        expect(find.text('Bu Sari'), findsNothing);
      },
    );

    testWidgets('selagi menghapus: tombol mati dan ada penanda menunggu', (
      t,
    ) async {
      final h = Harness();
      h.auth.deleteGate = Completer<void>();
      await pumpNaura(t, h);
      await openDeleteDialog(t);

      await t.tap(inDialog(find.text('Hapus akun')));
      await t.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      for (final b in t.widgetList<TextButton>(
        inDialog(find.byType(TextButton)),
      )) {
        expect(b.onPressed, isNull, reason: 'tidak bisa diketuk dua kali');
      }
      expect(h.auth.deleted, isFalse);

      h.auth.deleteGate!.complete();
      await t.pumpAndSettle();
      expect(h.auth.deleted, isTrue);
      expect(find.text('Masuk ke akun Ibu'), findsOneWidget);
    });

    testWidgets('ditolak karena saldo: alasan jelas, tetap masuk', (t) async {
      final h = Harness();
      h.auth.deleteError = const AccountDeletionBlockedException(
        balance: 25000,
      );
      await pumpNaura(t, h);
      await openDeleteDialog(t);

      await t.tap(inDialog(find.text('Hapus akun')));
      await t.pumpAndSettle();

      expect(find.text('Akun belum bisa dihapus'), findsOneWidget);
      expect(
        find.textContaining('Saldo dompet Ibu masih Rp25.000'),
        findsOneWidget,
      );
      expect(find.textContaining('pesanan yang berjalan'), findsNothing);
      expect(h.auth.deleted, isFalse);
      expect(h.tokens.token, isNotNull);

      await t.tap(find.text('Mengerti'));
      await t.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(inProfile(find.text('Bu Sari')), findsOneWidget);
    });

    testWidgets('ditolak karena pesanan berjalan, dan karena keduanya', (
      t,
    ) async {
      final h = Harness();
      h.auth.deleteError = const AccountDeletionBlockedException(
        activeOrders: true,
      );
      await pumpNaura(t, h);
      await openDeleteDialog(t);
      await t.tap(inDialog(find.text('Hapus akun')));
      await t.pumpAndSettle();

      expect(
        find.textContaining('Masih ada pesanan yang berjalan'),
        findsOneWidget,
      );
      expect(find.textContaining('Saldo dompet'), findsNothing);
      await t.tap(find.text('Mengerti'));
      await t.pumpAndSettle();

      h.auth.deleteError = const AccountDeletionBlockedException(
        activeOrders: true,
        balance: 4500,
      );
      await t.tap(inProfile(find.text('Hapus akun')));
      await t.pumpAndSettle();
      await t.tap(inDialog(find.text('Hapus akun')));
      await t.pumpAndSettle();

      expect(
        find.textContaining('Masih ada pesanan yang berjalan'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Saldo dompet Ibu masih Rp4.500'),
        findsOneWidget,
      );
    });

    testWidgets(
      'gangguan jaringan: pesan di dialog, bisa dicoba lagi sampai berhasil',
      (t) async {
        final h = Harness();
        h.auth.deleteError = TimeoutException('offline');
        await pumpNaura(t, h);
        await openDeleteDialog(t);

        await t.tap(inDialog(find.text('Hapus akun')));
        await t.pumpAndSettle();

        expect(find.textContaining('Akun belum terhapus'), findsOneWidget);
        expect(
          find.text('Hapus akun NAURA?'),
          findsOneWidget,
          reason: 'dialog tetap terbuka',
        );
        expect(h.tokens.token, isNotNull);

        h.auth.deleteError = null;
        await t.tap(inDialog(find.text('Hapus akun')));
        await t.pumpAndSettle();

        expect(h.auth.deleted, isTrue);
        expect(find.text('Masuk ke akun Ibu'), findsOneWidget);
      },
    );

    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'layar 320 dan teks ${scale}x: tidak meluber, tombol terjangkau',
        (t) async {
          t.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
          final h = Harness();
          await pumpNaura(t, h, size: const Size(320, 640));
          await openProfile(t);

          final button = await scrollToDeleteButton(t);
          final r = t.getRect(
            find.ancestor(of: button, matching: find.byType(TextButton)),
          );
          expect(r.height, greaterThanOrEqualTo(44));
          expect(r.left, greaterThanOrEqualTo(0));
          expect(r.right, lessThanOrEqualTo(320));
          expect(
            r.bottom,
            lessThanOrEqualTo(t.getRect(find.byType(NauraNavBar)).top),
            reason: 'tombol tidak boleh tertutup navigasi bawah',
          );

          await t.tap(button);
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
          for (final b
              in t
                  .widgetList(inDialog(find.byType(TextButton)))
                  .toList()
                  .asMap()
                  .keys) {
            final rect = t.getRect(inDialog(find.byType(TextButton)).at(b));
            expect(rect.height, greaterThanOrEqualTo(44));
            expect(rect.left, greaterThanOrEqualTo(0));
            expect(rect.right, lessThanOrEqualTo(320));
          }

          // Dialog yang tinggi tetap bisa digulir sampai tombol.
          await t.ensureVisible(confirmButton());
          await t.pumpAndSettle();
          expect(t.getRect(confirmButton()).bottom, lessThanOrEqualTo(640));

          h.auth.deleteError = const AccountDeletionBlockedException(
            activeOrders: true,
            balance: 1250000,
          );
          await t.tap(confirmButton());
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
          expect(find.textContaining('Rp1.250.000'), findsOneWidget);
          await t.ensureVisible(find.text('Mengerti'));
          await t.pumpAndSettle();
          final ok = t.getRect(find.text('Mengerti'));
          expect(ok.right, lessThanOrEqualTo(320));
          expect(ok.bottom, lessThanOrEqualTo(640));
        },
      );
    }
  });

  group('ApiAuthRepository.deleteAccount', () {
    http.Request? seen;

    ApiAuthRepository repo(http.Response Function() answer) =>
        ApiAuthRepository(
          ApiClient(
            client: MockClient((req) async {
              seen = req;
              return answer();
            }),
            baseUrl: 'http://srv.test',
            token: () => 'tok-1',
          ),
        );

    http.Response json(int status, Object body) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json'},
    );

    test(
      'mengirim DELETE /api/v1/me dengan token dan selesai bila 200',
      () async {
        await repo(() => json(200, {'ok': true})).deleteAccount();

        expect(seen!.method, 'DELETE');
        expect(seen!.url.toString(), 'http://srv.test/api/v1/me');
        expect(seen!.headers['authorization'], 'Bearer tok-1');
      },
    );

    test(
      '409 karena saldo dan pesanan dipetakan dari jawaban server',
      () async {
        final e = await repo(
          () => json(409, {
            'error': 'account_has_active_participation',
            'reasons': [
              'account_has_active_participation',
              'account_wallet_not_empty',
            ],
            'balance': 4500,
            'active_participations': 1,
          }),
        ).deleteAccount().then<Object?>((_) => null, onError: (Object e) => e);

        expect(e, isA<AccountDeletionBlockedException>());
        e as AccountDeletionBlockedException;
        expect(e.activeOrders, isTrue);
        expect(e.balance, 4500);
      },
    );

    test('409 hanya saldo: tanpa pesanan', () async {
      final e = await repo(
        () => json(409, {
          'error': 'account_wallet_not_empty',
          'reasons': ['account_wallet_not_empty'],
          'balance': 25000,
          'active_participations': 0,
        }),
      ).deleteAccount().then<Object?>((_) => null, onError: (Object e) => e);

      e as AccountDeletionBlockedException;
      expect(e.activeOrders, isFalse);
      expect(e.balance, 25000);
    });

    test(
      '409 dengan kode yang tidak dikenal dan galat lain tetap ApiException',
      () async {
        await expectLater(
          repo(() => json(409, {'error': 'patungan_closed'})).deleteAccount(),
          throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'status', 409),
          ),
        );
        await expectLater(
          repo(() => json(429, {'message': 'Too Many Attempts.'}))
              .deleteAccount(),
          throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'status', 429),
          ),
        );
        await expectLater(
          repo(() => json(500, {'message': 'Server Error'})).deleteAccount(),
          throwsA(isA<ApiException>()),
        );
      },
    );
  });
}
