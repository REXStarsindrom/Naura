import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naura_mobile/core/widgets/skeleton.dart';
import 'package:naura_mobile/features/approval/domain/approval.dart';
import 'package:naura_mobile/features/auth/domain/auth_user.dart';

import '../../support/approval_fakes.dart';
import '../../support/fakes.dart';

const tabProfil = 4;

Finder inProfile(Finder f) => find.descendant(
  of: find.byKey(const ValueKey('tab-$tabProfil')),
  matching: f,
);

AuthUser userWithRole(String role) => AuthUser(
  id: 7,
  phone: '+6281234567890',
  name: role == 'admin' ? 'Bu Admin' : 'Bu Sari',
  role: role,
  rt: rt05,
  needsProfile: false,
);

/// Pengguna sudah masuk dengan peran tertentu. `tokens` harus diisi karena Harness hanya
/// menganggap sudah masuk bila `auth` tidak diberikan.
Harness harness({String role = 'warga', List<Approval>? items}) {
  final h = Harness(
    auth: FakeAuthRepository(meUser: userWithRole(role)),
    tokens: MemoryTokenStore('tok-test'),
  );
  h.approvals.items = items ?? [];
  return h;
}

List<Approval> sample() => [
  makeApproval(id: 1),
  makeApproval(id: 2, title: 'Ubah harga Beras', agent: 'sistem'),
  makeApproval(
    id: 3,
    title: 'Tutup patungan Telur',
    status: ApprovalStatus.executed,
  ),
];

Future<void> openList(WidgetTester t) async {
  await t.tap(find.text('Profil').last);
  await t.pumpAndSettle();
  await scrollToRow(t);
  await t.tap(inProfile(find.text('Persetujuan')));
  await t.pumpAndSettle();
}

/// Profil adalah daftar malas: di layar sempit baris Persetujuan baru ada setelah digulir.
Future<void> scrollToRow(WidgetTester t) async {
  await t.scrollUntilVisible(
    inProfile(find.text('Persetujuan')),
    200,
    scrollable: inProfile(find.byType(Scrollable)).first,
  );
  await t.pumpAndSettle();
}

Future<void> openDetail(WidgetTester t, String title) async {
  await openList(t);
  await t.tap(find.text(title));
  await t.pumpAndSettle();
}

Finder get setujui => find.widgetWithText(FilledButton, 'Setujui usulan');
Finder get tolak => find.widgetWithText(OutlinedButton, 'Tolak usulan');

void main() {
  group('pintu di Profil', () {
    testWidgets('warga tanpa usulan: barisnya tidak ada sama sekali', (
      t,
    ) async {
      await pumpNaura(t, harness());
      await t.tap(find.text('Profil').last);
      await t.pumpAndSettle();
      expect(inProfile(find.text('Persetujuan')), findsNothing);
    });

    testWidgets(
      'warga yang pernah diberi usulan: ada, dengan jumlah yang menunggu',
      (t) async {
        await pumpNaura(t, harness(items: sample()));
        await t.tap(find.text('Profil').last);
        await t.pumpAndSettle();
        expect(inProfile(find.text('Persetujuan')), findsOneWidget);
        expect(
          inProfile(find.text('2 usulan menunggu keputusan Ibu')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'admin tanpa usulan: ada, dan jujur bahwa tidak ada yang menunggu',
      (t) async {
        await pumpNaura(t, harness(role: 'admin'));
        await t.tap(find.text('Profil').last);
        await t.pumpAndSettle();
        expect(
          inProfile(find.text('Tidak ada usulan yang menunggu')),
          findsOneWidget,
        );
      },
    );
  });

  group('daftar', () {
    testWidgets('menunggu dulu dengan jumlahnya, lalu yang sudah diputuskan', (
      t,
    ) async {
      await pumpNaura(t, harness(items: sample()));
      await openList(t);

      expect(find.text('Menunggu keputusan (2)'), findsOneWidget);
      expect(find.text('Sudah diputuskan'), findsOneWidget);
      final menunggu = t.getTopLeft(find.text('Tutup patungan Gula Pasir')).dy;
      final selesai = t.getTopLeft(find.text('Tutup patungan Telur')).dy;
      expect(menunggu, lessThan(selesai));
    });

    testWidgets('kosong (admin): pesan jujur', (t) async {
      await pumpNaura(t, harness(role: 'admin'));
      await openList(t);
      expect(find.text('Belum ada usulan'), findsOneWidget);
    });

    testWidgets('memuat: kerangka, lalu daftar setelah data tiba', (t) async {
      // Admin: barisnya tampil ("Memuat") selagi daftar belum tiba, jadi bisa dibuka.
      final h = harness(role: 'admin', items: sample());
      final gate = Completer<void>();
      h.approvals.listGate = gate;
      await pumpNaura(t, h);
      await t.tap(find.text('Profil').last);
      await t.pump(const Duration(milliseconds: 600));
      await t.tap(inProfile(find.text('Persetujuan')));
      await t.pump(const Duration(milliseconds: 600));
      expect(find.byType(SkeletonBox), findsWidgets);
      expect(find.text('Tutup patungan Gula Pasir'), findsNothing);

      gate.complete();
      await t.pumpAndSettle();
      expect(find.byType(SkeletonBox), findsNothing);
      expect(find.text('Tutup patungan Gula Pasir'), findsOneWidget);
    });

    testWidgets('galat: pesan dan Coba lagi memuat ulang', (t) async {
      final h = harness(role: 'admin');
      await pumpNaura(t, h);
      h.approvals.listError = Exception('putus');
      await openList(t);
      expect(
        find.text('Usulan belum bisa dimuat. Periksa sinyal Ibu.'),
        findsOneWidget,
      );

      h.approvals
        ..listError = null
        ..items = sample();
      await t.tap(find.text('Coba lagi'));
      await t.pumpAndSettle();
      expect(find.text('Tutup patungan Gula Pasir'), findsOneWidget);
    });

    testWidgets('mengetuk usulan membuka detailnya', (t) async {
      await pumpNaura(t, harness(items: sample()));
      await openDetail(t, 'Ubah harga Beras');
      expect(find.text('Detail usulan'), findsOneWidget);
      expect(find.text('Sistem'), findsOneWidget); // diusulkan oleh
      expect(setujui, findsOneWidget);
    });
  });

  group('detail dan keputusan', () {
    testWidgets(
      'Setujui: konfirmasi dulu, lalu hasilnya tampil dan tombol hilang',
      (t) async {
        final h = harness(items: sample());
        await pumpNaura(t, h);
        await openDetail(t, 'Tutup patungan Gula Pasir');

        await t.tap(setujui);
        await t.pumpAndSettle();
        expect(find.text('Setujui usulan ini?'), findsOneWidget);
        expect(
          h.approvals.decisions,
          isEmpty,
          reason: 'belum dikirim sebelum konfirmasi',
        );

        await t.tap(find.text('Ya, setujui'));
        await t.pumpAndSettle();
        expect(h.approvals.decisions, [
          (id: 1, decision: ApprovalDecision.approve),
        ]);
        expect(find.textContaining('Sudah dijalankan server'), findsOneWidget);
        expect(setujui, findsNothing);
        expect(tolak, findsNothing);
      },
    );

    testWidgets('Batal di konfirmasi tidak mengirim apa pun', (t) async {
      final h = harness(items: sample());
      await pumpNaura(t, h);
      await openDetail(t, 'Tutup patungan Gula Pasir');

      await t.tap(setujui);
      await t.pumpAndSettle();
      await t.tap(find.text('Batal'));
      await t.pumpAndSettle();
      expect(h.approvals.decisions, isEmpty);
      expect(setujui, findsOneWidget);
    });

    testWidgets('Tolak: tidak dijalankan, hasilnya jelas', (t) async {
      final h = harness(items: sample());
      await pumpNaura(t, h);
      await openDetail(t, 'Tutup patungan Gula Pasir');

      await t.tap(tolak);
      await t.pumpAndSettle();
      expect(find.text('Tolak usulan ini?'), findsOneWidget);
      await t.tap(find.text('Ya, tolak'));
      await t.pumpAndSettle();
      expect(h.approvals.decisions, [
        (id: 1, decision: ApprovalDecision.reject),
      ]);
      expect(
        find.text(
          'Ditolak. Usulan tidak dijalankan dan tidak ada yang berubah.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('aksi gagal dijalankan server: alasannya tampil', (t) async {
      final h = harness(items: sample())
        ..approvals.executionError = 'Kuota sudah berubah';
      await pumpNaura(t, h);
      await openDetail(t, 'Tutup patungan Gula Pasir');
      await t.tap(setujui);
      await t.pumpAndSettle();
      await t.tap(find.text('Ya, setujui'));
      await t.pumpAndSettle();
      expect(
        find.text(
          'Disetujui, tetapi tidak bisa dijalankan: Kuota sudah berubah',
        ),
        findsOneWidget,
      );
    });

    testWidgets('job server belum jalan: ada Periksa status', (t) async {
      final h = harness(items: sample())..approvals.jobPending = true;
      await pumpNaura(t, h);
      await openDetail(t, 'Tutup patungan Gula Pasir');
      await t.tap(setujui);
      await t.pumpAndSettle();
      await t.tap(find.text('Ya, setujui'));
      await t.pumpAndSettle();
      expect(
        find.textContaining('Server sedang menjalankannya'),
        findsOneWidget,
      );
      expect(find.text('Periksa status'), findsOneWidget);
    });

    testWidgets('sudah diputuskan di tempat lain (409): pesan, bukan crash', (
      t,
    ) async {
      final h = harness(items: sample());
      await pumpNaura(t, h);
      await openDetail(t, 'Tutup patungan Gula Pasir');
      h.approvals.failures.add(const ApprovalAlreadyDecidedException());
      await t.tap(setujui);
      await t.pumpAndSettle();
      await t.tap(find.text('Ya, setujui'));
      await t.pumpAndSettle();
      expect(
        find.textContaining('sudah diputuskan di tempat lain'),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    });

    testWidgets(
      'bukan untuk Ibu (403) dan galat jaringan: pesan masing-masing',
      (t) async {
        final h = harness(items: sample());
        await pumpNaura(t, h);
        await openDetail(t, 'Tutup patungan Gula Pasir');

        h.approvals.failures.add(const ApprovalForbiddenException());
        await t.tap(setujui);
        await t.pumpAndSettle();
        await t.tap(find.text('Ya, setujui'));
        await t.pumpAndSettle();
        expect(find.textContaining('bukan untuk Ibu'), findsOneWidget);

        h.approvals.failures.add(Exception('putus'));
        await t.tap(setujui);
        await t.pumpAndSettle();
        await t.tap(find.text('Ya, setujui'));
        await t.pumpAndSettle();
        expect(find.textContaining('Keputusan belum terkirim'), findsOneWidget);
        expect(find.textContaining('bukan untuk Ibu'), findsNothing);
      },
    );

    testWidgets(
      'selagi mengirim: tombol lain mati, keputusan hanya terkirim sekali',
      (t) async {
        final h = harness(items: sample());
        await pumpNaura(t, h);
        await openDetail(t, 'Tutup patungan Gula Pasir');
        final gate = Completer<void>();
        h.approvals.decideGate = gate;

        await t.tap(setujui);
        await t.pumpAndSettle();
        await t.tap(find.text('Ya, setujui'));
        await t.pump(const Duration(milliseconds: 100));
        await t.tap(tolak, warnIfMissed: false);
        await t.pump();
        expect(find.text('Tolak usulan ini?'), findsNothing);
        expect(h.approvals.decisions.length, 1);

        gate.complete();
        await t.pumpAndSettle();
        expect(h.approvals.decisions.length, 1);
      },
    );
  });

  testWidgets('layar 320 dan teks 2x: daftar dan detail tidak meluber', (
    t,
  ) async {
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpNaura(t, harness(items: sample()), size: const Size(320, 640));
    await openList(t);
    expect(t.takeException(), isNull, reason: 'daftar');

    await t.ensureVisible(find.text('Tutup patungan Gula Pasir'));
    await t.pumpAndSettle();
    await t.tap(find.text('Tutup patungan Gula Pasir'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull, reason: 'detail');
    // Dua tombol keputusan terjangkau dengan menggulir, tidak terpotong di luar layar.
    await t.scrollUntilVisible(
      tolak,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    expect(t.getRect(tolak).right, lessThanOrEqualTo(320));
    expect(t.getSize(tolak).height, greaterThanOrEqualTo(44));
  });
}
