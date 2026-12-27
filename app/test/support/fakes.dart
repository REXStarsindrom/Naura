import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:naura_mobile/app/app.dart';
import 'package:naura_mobile/core/storage/preferences.dart';
import 'package:naura_mobile/core/storage/token_store.dart';
import 'package:naura_mobile/features/approval/presentation/approval_controller.dart';
import 'package:naura_mobile/features/assistant/presentation/assistant_controller.dart';
import 'package:naura_mobile/features/auth/domain/auth_repository.dart';
import 'package:naura_mobile/features/auth/domain/auth_user.dart';
import 'package:naura_mobile/features/auth/presentation/auth_controller.dart';
import 'package:naura_mobile/features/patungan/domain/participation.dart';
import 'package:naura_mobile/features/patungan/domain/patungan.dart';
import 'package:naura_mobile/features/patungan/domain/patungan_repository.dart';
import 'package:naura_mobile/features/patungan/domain/payment_options.dart';
import 'package:naura_mobile/features/patungan/presentation/patungan_controller.dart';
import 'package:naura_mobile/features/patungan/presentation/payment_options_controller.dart';
import 'package:naura_mobile/features/wallet/domain/wallet.dart';
import 'package:naura_mobile/features/wallet/presentation/wallet_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'approval_fakes.dart';
import 'assistant_fakes.dart';

import 'payment_fakes.dart';
import 'penjual_fakes.dart';

/// Jam tetap untuk semua test: hitung mundur dan status tutup jadi pasti.
final testNow = DateTime.utc(2026, 12, 27, 3);

const rt04 = Rt(
  id: 1,
  name: 'RT 04 / RW 03',
  kelurahan: 'Tegallega',
  poskoName: 'Posko RT 04',
);
const rt05 = Rt(
  id: 2,
  name: 'RT 05 / RW 03',
  kelurahan: 'Tegallega',
  poskoName: 'Posko RT 05',
);

AuthUser userNeedingProfile() => const AuthUser(
  id: 7,
  phone: '+6281234567890',
  name: '',
  role: 'warga',
  rt: null,
  needsProfile: true,
);

AuthUser completeUser({String name = 'Bu Sari'}) => AuthUser(
  id: 7,
  phone: '+6281234567890',
  name: name,
  role: 'warga',
  rt: rt05,
  needsProfile: false,
);

Patungan makePatungan({
  String id = 'gula-1',
  String name = 'Gula Pasir',
  int collected = 8,
  int target = 15,
  int groupPrice = 15500,
  PatunganStatus status = PatunganStatus.open,
  Duration closesIn = const Duration(days: 2),
}) => Patungan(
  id: id,
  name: name,
  seller: 'Toko Grosir Berkah',
  unit: 'kg',
  normalPrice: 17500,
  groupPrice: groupPrice,
  collectedQty: collected,
  targetQty: target,
  status: status,
  closesAt: testNow.add(closesIn),
  pickupPlace: 'Posko RT 05',
  pickupTime: 'Sabtu, 09.00-12.00',
);

class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this.token]);

  String? token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String t) async => token = t;

  @override
  Future<void> clear() async => token = null;
}

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.meUser, this.meError});

  AuthUser? meUser;
  Object? meError;
  Object? requestError;
  String validCode = '123456';
  AuthUser verifiedUser = userNeedingProfile();
  final requested = <String>[];
  final attempts = <String>[];
  var loggedOut = false;

  @override
  Future<void> requestOtp(String phone) async {
    if (requestError != null) throw requestError!;
    requested.add(phone);
  }

  @override
  Future<AuthSession> verifyOtp(String phone, String code) async {
    attempts.add(code);
    if (code != validCode) throw const OtpException(OtpFailure.invalid);
    return AuthSession(token: 'tok-123', user: verifiedUser);
  }

  @override
  Future<AuthUser> me() async {
    if (meError != null) throw meError!;
    return meUser!;
  }

  @override
  Future<AuthUser> updateProfile({
    required String name,
    required int rtId,
  }) async {
    return meUser = AuthUser(
      id: 7,
      phone: '+6281234567890',
      name: name,
      role: 'warga',
      rt: rtId == 1 ? rt04 : rt05,
      needsProfile: false,
    );
  }

  @override
  Future<List<Rt>> rts() async => const [rt04, rt05];

  @override
  Future<void> logout() async => loggedOut = true;

  /// Hapus akun: lempar [deleteError] kalau diisi, tahan sampai [deleteGate] selesai, lalu catat [deleted].
  Object? deleteError;
  Completer<void>? deleteGate;
  var deleted = false;

  @override
  Future<void> deleteAccount() async {
    await deleteGate?.future;
    if (deleteError != null) throw deleteError!;
    deleted = true;
  }
}

typedef JoinCall = ({String id, int qty, String key});

class FakePatunganRepository implements PatunganRepository {
  FakePatunganRepository(this.items);

  List<Patungan> items;

  /// Dompet yang dipotong saat join, seperti transaksi di server. Dipasang oleh Harness.
  FakeWalletRepository? wallet;
  Object? listError;
  List<MyParticipation> orders = [];

  /// Menahan `patungan` sampai selesai, untuk menguji keadaan memuat.
  Completer<void>? listGate;

  /// Berapa kali daftar diminta ke "server".
  var listCalls = 0;

  /// Menahan atau menggagalkan `me/participations`, untuk menguji keadaan memuat dan galat.
  Completer<void>? ordersGate;
  Object? ordersError;

  /// Setiap join mengambil satu dari antrean ini lebih dulu: lempar kalau Exception, abaikan kalau null.
  final failures = <Object?>[];
  final joins = <JoinCall>[];

  /// Metode bayar tiap join, sejajar dengan [joins].
  final joinMethods = <PaymentMethod>[];

  /// Kalau diisi, join menunggu sampai selesai: menahan permintaan di tengah jalan.
  Completer<void>? gate;

  @override
  Future<List<Patungan>> list() async {
    listCalls++;
    await listGate?.future;
    if (listError != null) throw listError!;
    return items;
  }

  @override
  Future<JoinResult> join(
    String id,
    int qty, {
    required String idempotencyKey,
    PaymentMethod paymentMethod = PaymentMethod.wallet,
  }) async {
    joins.add((id: id, qty: qty, key: idempotencyKey));
    joinMethods.add(paymentMethod);
    await gate?.future;
    if (failures.isNotEmpty) {
      final f = failures.removeAt(0);
      if (f != null) throw f;
    }
    final p = items.firstWhere((p) => p.id == id);
    final updated = Patungan(
      id: p.id,
      name: p.name,
      seller: p.seller,
      unit: p.unit,
      normalPrice: p.normalPrice,
      groupPrice: p.groupPrice,
      collectedQty: p.collectedQty + qty,
      targetQty: p.targetQty,
      status: p.status,
      closesAt: p.closesAt,
      pickupPlace: p.pickupPlace,
      pickupTime: p.pickupTime,
    );
    items = [for (final x in items) x.id == id ? updated : x];
    // Tunai tidak memotong dompet, seperti di server.
    final balance = paymentMethod == PaymentMethod.cod
        ? wallet?.balance ?? 0
        : (wallet?.balance ?? 0) - p.totalFor(qty);
    wallet?.balance = balance;
    return JoinResult(
      participationId: joins.length,
      qty: qty,
      amount: p.totalFor(qty),
      patungan: updated,
      balance: balance,
      paymentMethod: paymentMethod,
    );
  }

  @override
  Future<List<MyParticipation>> myParticipations() async {
    await ordersGate?.future;
    if (ordersError != null) throw ordersError!;
    return orders;
  }
}

class FakeWalletRepository implements WalletRepository {
  FakeWalletRepository({this.balance = 200000, this.canTopup = true});

  int balance;
  bool canTopup;
  List<WalletEntryItem> history = [];
  final topups = <int>[];

  @override
  Future<WalletInfo> info() async =>
      WalletInfo(balance: balance, canTopupSimulated: canTopup);

  @override
  Future<List<WalletEntryItem>> entries() async => history;

  @override
  Future<void> topupSimulated(int amount) async {
    topups.add(amount);
    balance += amount;
    history = [
      WalletEntryItem(
        id: topups.length,
        amount: amount,
        kind: 'topup_simulated',
        createdAt: testNow,
      ),
      ...history,
    ];
  }
}

class Harness {
  Harness({
    FakeAuthRepository? auth,
    FakePatunganRepository? patungan,
    FakeWalletRepository? wallet,
    FakePaymentOptionsRepository? payments,
    MemoryTokenStore? tokens,
    this.onboardingSeen = true,
  }) : auth = auth ?? FakeAuthRepository(meUser: completeUser()),
       patungan = patungan ?? FakePatunganRepository([makePatungan()]),
       wallet = wallet ?? FakeWalletRepository(),
       payments = payments ?? FakePaymentOptionsRepository(),
       // Tanpa auth khusus, pengguna sudah masuk (token tersimpan).
       tokens = tokens ?? MemoryTokenStore(auth == null ? 'tok-test' : null) {
    this.patungan.wallet ??= this.wallet;
    this.payments.wallet ??= this.wallet;
    this.payments.patungan ??= this.patungan;
  }

  final FakeAuthRepository auth;
  final FakePatunganRepository patungan;
  final FakeWalletRepository wallet;
  final FakePaymentOptionsRepository payments;
  final MemoryTokenStore tokens;
  final bool onboardingSeen;
  final assistant = FakeAssistantRepository();
  final approvals = FakeApprovalRepository();
  final penjual = PenjualFakes();
}

var _fontsLoaded = false;

/// Font uji bawaan Flutter (Ahem) berupa kotak selebar tinggi huruf, jadi tata letak tampak lebih sempit
/// dari aslinya. Roboto dari SDK dipakai supaya overflow yang terdeteksi memang akan terjadi di HP.
Future<void> loadRealFonts() async {
  if (_fontsLoaded) return;
  _fontsLoaded = true;
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  // 'FlutterTest' adalah keluarga font yang dipakai teks tanpa fontFamily (mis. label tombol).
  for (final family in ['Roboto', 'FlutterTest']) {
    final loader = FontLoader(family);
    for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
      final f = File('$root/bin/cache/artifacts/material_fonts/Roboto-$w.ttf');
      if (f.existsSync()) {
        loader.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      }
    }
    await loader.load();
  }
}

/// Menjalankan seluruh aplikasi (router, tema, provider) dengan repository palsu.
Future<void> pumpNaura(
  WidgetTester tester,
  Harness h, {
  Size size = const Size(390, 844),
  bool settle = true,
}) async {
  SharedPreferences.setMockInitialValues({
    if (h.onboardingSeen) 'onboarding_seen': true,
  });
  final prefs = await SharedPreferences.getInstance();

  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        tokenStoreProvider.overrideWithValue(h.tokens),
        authRepositoryProvider.overrideWithValue(h.auth),
        patunganRepositoryProvider.overrideWithValue(h.patungan),
        walletRepositoryProvider.overrideWithValue(h.wallet),
        assistantRepositoryProvider.overrideWithValue(h.assistant),
        approvalRepositoryProvider.overrideWithValue(h.approvals),
        paymentOptionsRepositoryProvider.overrideWithValue(h.payments),
        clockProvider.overrideWithValue(() => testNow),
        ...h.penjual.overrides(h.patungan),
      ],
      child: const NauraApp(),
    ),
  );
  if (settle) await tester.pumpAndSettle();
}
