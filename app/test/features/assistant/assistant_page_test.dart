import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naura_mobile/features/assistant/domain/assistant.dart';
import 'package:naura_mobile/features/assistant/presentation/assistant_page.dart';
import 'package:naura_mobile/features/patungan/presentation/pages/ikut_patungan_page.dart';

import '../../support/assistant_fakes.dart';
import '../../support/fakes.dart';

const small = Size(320, 568);

/// Hanya di tab Asisten (indeks 3): label "Asisten" juga ada di navbar.
Finder inChat(Finder f) =>
    find.descendant(of: find.byKey(const ValueKey('tab-3')), matching: f);

Finder get input => inChat(find.byType(TextField));
Finder get sendButton => inChat(find.byTooltip('Kirim pertanyaan'));

Future<Harness> openChat(
  WidgetTester t, {
  Harness? harness,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  final h = harness ?? Harness();
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  await pumpNaura(t, h, size: size);
  await t.tap(find.text('Asisten').last);
  await t.pumpAndSettle();
  return h;
}

/// Mengetik lalu mengetuk kirim. Tidak menunggu selesai: pemanggil yang mengatur denyut.
Future<void> typeAndSend(WidgetTester t, String text) async {
  await t.enterText(input, text);
  await t.pump();
  await t.tap(sendButton);
}

bool sendEnabled(WidgetTester t) =>
    t
        .widget<IconButton>(
          find.ancestor(of: sendButton, matching: find.byType(IconButton)),
        )
        .onPressed !=
    null;

void main() {
  testWidgets(
    'keadaan kosong: berlabel Asisten AI dengan catatan bisa keliru, tiga contoh, tanpa "Segera hadir"',
    (t) async {
      await openChat(t);

      expect(inChat(find.text('Asisten NAURA')), findsOneWidget);
      final note = inChat(
        find.textContaining('Asisten AI', findRichText: true),
      );
      expect(note, findsOneWidget);
      expect(
        inChat(find.textContaining('bisa keliru', findRichText: true)),
        findsOneWidget,
      );
      for (final q in assistantSuggestions) {
        expect(inChat(find.text(q)), findsOneWidget);
      }
      expect(assistantSuggestions, hasLength(3));
      expect(find.text('Segera hadir'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'mengetuk contoh pertanyaan benar-benar mengirimnya dan jawabannya tampil',
    (t) async {
      final h = await openChat(t);
      h.assistant.outcomes.add(
        assistantReply('Sekarang ada empat patungan terbuka.'),
      );

      await t.tap(inChat(find.text(assistantSuggestions.first)));
      await t.pumpAndSettle();

      expect(h.assistant.calls, hasLength(1));
      expect(h.assistant.calls.single.single.role, ChatRole.user);
      expect(h.assistant.calls.single.single.text, assistantSuggestions.first);
      // Pertanyaan dan jawaban ada di layar, contoh-contoh sudah hilang.
      expect(inChat(find.text(assistantSuggestions.first)), findsOneWidget);
      expect(
        inChat(find.text('Sekarang ada empat patungan terbuka.')),
        findsOneWidget,
      );
      expect(inChat(find.text(assistantSuggestions[1])), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'tombol kirim mati saat kosong atau hanya spasi, hidup saat ada isi',
    (t) async {
      final h = await openChat(t);
      expect(sendEnabled(t), isFalse);

      await t.enterText(input, '    ');
      await t.pump();
      expect(sendEnabled(t), isFalse);

      await t.enterText(input, 'Harga beras?');
      await t.pump();
      expect(sendEnabled(t), isTrue);

      await t.tap(sendButton);
      await t.pumpAndSettle();
      expect(h.assistant.calls.single.single.text, 'Harga beras?');
      // Kolom dikosongkan setelah terkirim.
      expect(t.widget<TextField>(input).controller!.text, isEmpty);
      expect(sendEnabled(t), isFalse);
    },
  );

  testWidgets(
    'selama menunggu: gelembung memuat tampil, kirim mati, tidak terkirim dua kali',
    (t) async {
      final h = await openChat(t);
      h.assistant.gate = Completer<void>();

      await typeAndSend(t, 'Ada gula?');
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));

      expect(inChat(find.text('Sedang menyiapkan jawaban')), findsOneWidget);
      expect(inChat(find.text('Ada gula?')), findsOneWidget);
      expect(sendEnabled(t), isFalse);

      // Pertanyaan kedua diketik saat menunggu: tetap tidak bisa dikirim.
      await t.enterText(input, 'Dan telur?');
      await t.pump();
      expect(sendEnabled(t), isFalse);
      expect(h.assistant.calls, hasLength(1));

      h.assistant.gate!.complete();
      await t.pumpAndSettle();
      expect(inChat(find.text('Sedang menyiapkan jawaban')), findsNothing);
      expect(inChat(find.text('Jawaban contoh.')), findsOneWidget);
      expect(sendEnabled(t), isTrue, reason: 'teks kedua masih di kolom');
      expect(h.assistant.calls, hasLength(1));
    },
  );

  testWidgets(
    'galat: gelembung dengan Kirim ulang, pertanyaan tetap, kirim ulang menjawab',
    (t) async {
      final h = await openChat(t);
      h.assistant.outcomes
        ..add(const AssistantException(AssistantFailure.network))
        ..add(assistantReply('Gula Pasir Rp15.500 per kg.'));

      await typeAndSend(t, 'Harga gula?');
      await t.pumpAndSettle();

      expect(inChat(find.text('Harga gula?')), findsOneWidget);
      expect(
        inChat(find.textContaining('Tidak bisa terhubung ke server')),
        findsOneWidget,
      );
      expect(inChat(find.text('Kirim ulang')), findsOneWidget);

      await t.tap(inChat(find.text('Kirim ulang')));
      await t.pumpAndSettle();

      expect(inChat(find.text('Kirim ulang')), findsNothing);
      expect(inChat(find.text('Gula Pasir Rp15.500 per kg.')), findsOneWidget);
      // Pertanyaan yang sama dikirim lagi, tidak digandakan di layar.
      expect(h.assistant.calls, hasLength(2));
      expect(h.assistant.calls[1].map((m) => m.text), ['Harga gula?']);
      expect(inChat(find.text('Harga gula?')), findsOneWidget);
    },
  );

  testWidgets('AI_NOT_CONFIGURED menampilkan pesan khusus', (t) async {
    final h = await openChat(t);
    h.assistant.outcomes.add(
      const AssistantException(AssistantFailure.notConfigured),
    );

    await t.tap(inChat(find.text(assistantSuggestions.first)));
    await t.pumpAndSettle();

    expect(
      inChat(find.text('Asisten belum diaktifkan di server.')),
      findsOneWidget,
    );
    expect(inChat(find.text('Kirim ulang')), findsOneWidget);
  });

  testWidgets('batas harian dan batas per menit punya pesannya sendiri', (
    t,
  ) async {
    final h = await openChat(t);
    h.assistant.outcomes
      ..add(const AssistantException(AssistantFailure.dailyLimit))
      ..add(const AssistantException(AssistantFailure.throttled));

    await typeAndSend(t, 'Satu');
    await t.pumpAndSettle();
    expect(
      inChat(find.textContaining('Batas pertanyaan hari ini')),
      findsOneWidget,
    );

    await t.tap(inChat(find.text('Kirim ulang')));
    await t.pumpAndSettle();
    expect(
      inChat(find.textContaining('Terlalu banyak pertanyaan')),
      findsOneWidget,
    );
  });

  testWidgets('chip rujukan membuka detail patungan yang dirujuk', (t) async {
    final h = await openChat(t);
    h.assistant.outcomes.add(
      assistantReply(
        'Gula Pasir hemat Rp2.000 per kg.',
        references: const [PatunganRef(id: 'gula-1', name: 'Gula Pasir')],
      ),
    );

    await typeAndSend(t, 'Hemat berapa gula?');
    await t.pumpAndSettle();

    final chip = inChat(find.widgetWithText(ActionChip, 'Gula Pasir'));
    expect(chip, findsOneWidget);
    await t.tap(chip);
    await t.pumpAndSettle();

    expect(find.byType(IkutPatunganPage), findsOneWidget);
    expect(
      t.widget<IkutPatunganPage>(find.byType(IkutPatunganPage)).id,
      'gula-1',
    );
  });

  testWidgets('riwayat bertahan saat pindah tab (hanya di memori)', (t) async {
    await openChat(t);
    await typeAndSend(t, 'Halo asisten');
    await t.pumpAndSettle();

    await t.tap(find.text('Dompet').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Asisten').last);
    await t.pumpAndSettle();

    expect(inChat(find.text('Halo asisten')), findsOneWidget);
    expect(inChat(find.text('Jawaban contoh.')), findsOneWidget);
  });

  testWidgets('target sentuh minimal 44 dan tombol ikon punya label semantik', (
    t,
  ) async {
    final handle = t.ensureSemantics();
    final h = await openChat(t);

    Size sizeOf(Finder f) => t.getSize(f.first);
    expect(sizeOf(sendButton).width, greaterThanOrEqualTo(44));
    expect(sizeOf(sendButton).height, greaterThanOrEqualTo(44));
    for (final q in assistantSuggestions) {
      expect(
        sizeOf(
          inChat(
            find.ancestor(
              of: find.text(q),
              matching: find.byType(OutlinedButton),
            ),
          ),
        ).height,
        greaterThanOrEqualTo(44),
      );
    }
    // IconButton memberi nama lewat tooltip semantik (label kosong), itu yang dibaca pembaca layar.
    expect(
      t.getSemantics(sendButton).getSemanticsData().tooltip,
      'Kirim pertanyaan',
    );

    h.assistant.outcomes
      ..add(const AssistantException(AssistantFailure.busy))
      ..add(
        assistantReply(
          'Beras ada.',
          references: const [PatunganRef(id: 'beras-1', name: 'Beras')],
        ),
      );
    await typeAndSend(t, 'Beras?');
    await t.pumpAndSettle();
    final retry = inChat(
      find.ancestor(
        of: find.text('Kirim ulang'),
        matching: find.byType(OutlinedButton),
      ),
    );
    expect(sizeOf(retry).height, greaterThanOrEqualTo(44));

    await t.tap(retry);
    await t.pumpAndSettle();
    final chip = inChat(find.byType(ActionChip));
    expect(sizeOf(chip).height, greaterThanOrEqualTo(44));
    expect(find.bySemanticsLabel('Buka patungan Beras'), findsOneWidget);
    handle.dispose();
  });

  testWidgets(
    'reduced motion: kilau gelembung memuat berhenti, layar bisa tenang',
    (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final h = await openChat(t);
      h.assistant.gate = Completer<void>();

      await typeAndSend(t, 'Halo');
      // Kalau ada animasi yang berulang, pumpAndSettle tidak pernah selesai (batas waktu).
      await t.pumpAndSettle();
      expect(inChat(find.text('Sedang menyiapkan jawaban')), findsOneWidget);
      h.assistant.gate!.complete();
      await t.pumpAndSettle();
    },
  );

  group('papan ketik', () {
    for (final (name, size, scale) in [
      ('390x844', const Size(390, 844), 1.0),
      ('320x568 teks 2x', small, 2.0),
    ]) {
      testWidgets('tidak menutupi kolom input dan jawaban terakhir ($name)', (
        t,
      ) async {
        final h = await openChat(t, size: size, textScale: scale);
        for (var i = 0; i < 6; i++) {
          h.assistant.outcomes.add(
            assistantReply('Jawaban nomor $i untuk Ibu, singkat saja.'),
          );
          await typeAndSend(t, 'Pertanyaan nomor $i');
          await t.pumpAndSettle();
        }

        const keyboard = 280.0;
        t.view.viewInsets = const FakeViewPadding(bottom: keyboard * 3);
        addTearDown(t.view.resetViewInsets);
        await t.pumpAndSettle();

        final field = t.getRect(input);
        expect(
          field.bottom,
          lessThanOrEqualTo(size.height - keyboard + 0.5),
          reason: 'kolom input tertutup papan ketik',
        );
        expect(field.top, greaterThanOrEqualTo(0));
        // Pesan terakhir terlihat tepat di atas kolom input.
        final last = t.getRect(
          inChat(find.text('Jawaban nomor 5 untuk Ibu, singkat saja.')),
        );
        expect(last.bottom, lessThanOrEqualTo(field.top + 0.5));
        // Pesan yang lebih tinggi dari ruang di atas kolom input boleh tergulir sebagian; ujungnya yang harus terlihat.
        expect(
          last.top >= 0 || last.height > field.top,
          isTrue,
          reason: 'awal pesan terpotong padahal muat di ruang yang ada',
        );
        expect(t.takeException(), isNull);
      });
    }
  });

  group('320px dan teks 2x', () {
    testWidgets(
      'keadaan kosong, percakapan, rujukan panjang, galat, dan memuat tidak overflow',
      (t) async {
        final h = await openChat(t, size: small, textScale: 2);
        expect(t.takeException(), isNull, reason: 'keadaan kosong');

        // Contoh pertanyaan bisa digulir sampai ketuk terakhir.
        await t.dragUntilVisible(
          inChat(find.text(assistantSuggestions.last)),
          inChat(find.byType(ListView)),
          const Offset(0, -80),
        );
        expect(inChat(find.text(assistantSuggestions.last)), findsOneWidget);

        h.assistant.outcomes.add(
          assistantReply(
            'Minyak Goreng Curah Kemasan Plastik Premium Isi Dua Liter dari Toko Grosir Berkah '
            'ada di patungan, harganya lebih hemat dari harga normal.',
            references: const [
              PatunganRef(
                id: 'minyak-1',
                name: 'Minyak Goreng Curah Kemasan Plastik Premium Isi Dua Liter dari Toko Grosir Berkah',
              ),
              PatunganRef(id: 'gula-1', name: 'Gula Pasir'),
            ],
          ),
        );
        // Di 320x568 dengan teks 2x contoh pertanyaan ada di bawah lipatan: Ibu menggulir dulu.
        await t.ensureVisible(inChat(find.text(assistantSuggestions.first)));
        await t.pumpAndSettle();
        await t.tap(inChat(find.text(assistantSuggestions.first)));
        await t.pumpAndSettle();
        expect(
          t.takeException(),
          isNull,
          reason: 'percakapan dengan chip panjang',
        );

        h.assistant.outcomes.add(
          const AssistantException(AssistantFailure.throttled),
        );
        h.assistant.gate = Completer<void>();
        await typeAndSend(
          t,
          'Pertanyaan yang cukup panjang supaya gelembung pengguna membungkus beberapa baris di layar sempit',
        );
        await t.pump();
        await t.pump(const Duration(milliseconds: 100));
        expect(t.takeException(), isNull, reason: 'gelembung memuat');

        h.assistant.gate!.complete();
        await t.pumpAndSettle();
        expect(inChat(find.text('Kirim ulang')), findsOneWidget);
        expect(t.takeException(), isNull, reason: 'gelembung galat');
      },
    );

    testWidgets('kolom tulis tetap muat dengan teks panjang berbaris-baris', (
      t,
    ) async {
      await openChat(t, size: small, textScale: 2);
      await t.enterText(input, List.filled(12, 'kalimat panjang').join('\n'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(t.getRect(input).bottom, lessThanOrEqualTo(568));
    });
  });
}
