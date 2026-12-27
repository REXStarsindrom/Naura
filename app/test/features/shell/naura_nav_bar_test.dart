import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naura_mobile/features/shell/naura_nav_bar.dart';

const _items = <NavItem>[
  (
    label: 'Pesanan',
    icon: Icons.receipt_long_outlined,
    selectedIcon: Icons.receipt_long_rounded,
  ),
  (
    label: 'Dompet',
    icon: Icons.account_balance_wallet_outlined,
    selectedIcon: Icons.account_balance_wallet_rounded,
  ),
  (
    label: 'Patungan',
    icon: Icons.storefront_outlined,
    selectedIcon: Icons.storefront_rounded,
  ),
  (
    label: 'Asisten',
    icon: Icons.chat_bubble_outline_rounded,
    selectedIcon: Icons.chat_bubble_rounded,
  ),
  (
    label: 'Profil',
    icon: Icons.person_outline_rounded,
    selectedIcon: Icons.person_rounded,
  ),
];

class _Host extends StatefulWidget {
  const _Host({this.items = _items});

  final List<NavItem> items;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  int _i = 2;

  @override
  Widget build(BuildContext context) => Scaffold(
    bottomNavigationBar: NauraNavBar(
      items: widget.items,
      emphasizedIndex: 2,
      selectedIndex: _i,
      onSelected: (v) => setState(() => _i = v),
    ),
  );
}

Future<void> _pump(
  WidgetTester tester, {
  double width = 360,
  double textScale = 1,
  bool reduceMotion = false,
  List<NavItem> items = _items,
}) async {
  tester.view.physicalSize = Size(width, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: reduceMotion,
        ),
        child: child!,
      ),
      home: _Host(items: items),
    ),
  );
}

void main() {
  testWidgets('label sepanjang apa pun tetap utuh di dalam slotnya', (
    tester,
  ) async {
    await _pump(
      tester,
      width: 320,
      items: [
        ..._items.take(4),
        (
          label: 'Pembelian Bersama RT',
          icon: Icons.person_outline_rounded,
          selectedIcon: Icons.person_rounded,
        ),
      ],
    );
    final label = find.text('Pembelian Bersama RT');
    expect(
      tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
      isFalse,
    );
    final r = tester.getRect(label);
    expect(r.left, greaterThanOrEqualTo(256 - 0.5));
    expect(r.right, lessThanOrEqualTo(320 + 0.5));
  });

  testWidgets(
    'layar 320 dengan teks sistem 2x: tidak meluber, target sentuh minimal 44',
    (tester) async {
      await _pump(tester, width: 320, textScale: 2);
      expect(tester.takeException(), isNull);

      // Label utuh dan tidak keluar dari slot 64 px miliknya.
      for (var i = 0; i < _items.length; i++) {
        final label = find.text(_items[i].label);
        expect(
          tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
          isFalse,
          reason: '${_items[i].label} terpotong',
        );
        final r = tester.getRect(label);
        expect(
          r.left,
          greaterThanOrEqualTo(64.0 * i - 0.5),
          reason: _items[i].label,
        );
        expect(
          r.right,
          lessThanOrEqualTo(64.0 * (i + 1) + 0.5),
          reason: _items[i].label,
        );
      }

      for (final slot in tester.widgetList<InkWell>(find.byType(InkWell))) {
        expect(slot.onTap, isNotNull);
      }
      for (final e in find.byType(InkWell).evaluate()) {
        final size = (e.renderObject! as RenderBox).size;
        expect(size.width, greaterThanOrEqualTo(44));
        expect(size.height, greaterThanOrEqualTo(44));
      }
    },
  );

  testWidgets(
    'animasi dimatikan di pengaturan HP: lingkaran langsung di tempatnya',
    (tester) async {
      await _pump(tester, reduceMotion: true);
      await tester.tap(find.text('Dompet'));
      await tester.pump(); // satu frame saja, tanpa menunggu animasi
      expect(
        tester.getCenter(find.byKey(const ValueKey('nav-bubble'))).dx,
        closeTo(72 + 36, 0.5),
      );
    },
  );

  testWidgets(
    'animasi menyala: lingkaran benar-benar meluncur, bukan melompat',
    (tester) async {
      await _pump(tester);
      final bubble = find.byKey(const ValueKey('nav-bubble'));
      final start = tester.getCenter(bubble).dx;

      await tester.tap(find.text('Profil'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      final mid = tester.getCenter(bubble).dx;
      await tester.pumpAndSettle();
      final end = tester.getCenter(bubble).dx;

      expect(end, closeTo(72 * 4 + 36, 0.5));
      expect(mid, greaterThan(start));
      expect(mid, lessThan(end), reason: 'masih di tengah jalan');
    },
  );

  testWidgets(
    'pembaca layar: tiap tab berupa tombol bernama, hanya satu yang terpilih',
    (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester);

      for (final item in _items) {
        final node = tester.getSemantics(find.bySemanticsLabel(item.label));
        final data = node.getSemanticsData();
        // ignore: deprecated_member_use
        expect(data.hasAction(SemanticsAction.tap), isTrue, reason: item.label);
      }
      expect(
        tester.getSemantics(find.bySemanticsLabel('Patungan')),
        matchesSemantics(
          label: 'Patungan',
          isButton: true,
          isSelected: true,
          hasSelectedState: true,
          hasTapAction: true,
        ),
      );
      handle.dispose();
    },
  );
}
