import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fakes.dart';

/// Teks bawaan Material (bukan tulisan kita) harus berbahasa Indonesia, lewat NauraApp yang asli.
void main() {
  testWidgets('tombol kembali bawaan AppBar bertooltip "Kembali"', (
    tester,
  ) async {
    await pumpNaura(tester, Harness());
    final context = tester.element(find.byType(Scaffold).first);

    expect(Localizations.localeOf(context).languageCode, 'id');

    // AppBar memasang BackButton sendiri bila halamannya bisa di-pop; tooltipnya dari MaterialLocalizations.
    unawaited(
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(appBar: AppBar(title: const Text('Uji'))),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Kembali'), findsOneWidget);
    expect(find.byTooltip('Back'), findsNothing);
  });

  testWidgets('pemilih tanggal bawaan berbahasa Indonesia', (tester) async {
    await pumpNaura(tester, Harness());
    final context = tester.element(find.byType(Scaffold).first);

    unawaited(
      showDatePicker(
        context: context,
        initialDate: DateTime(2026, 12, 27),
        firstDate: DateTime(2026),
        lastDate: DateTime(2027),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pilih tanggal'), findsOneWidget);
    expect(find.text('Batal'), findsOneWidget);
    expect(find.text('Select date'), findsNothing);
  });
}
