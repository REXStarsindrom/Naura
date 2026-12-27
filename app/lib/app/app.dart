import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'router.dart';
import 'theme/app_theme.dart';

class NauraApp extends ConsumerWidget {
  const NauraApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'NAURA',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      // Teks bawaan (tooltip kembali, pemilih tanggal, menu salin/tempel) berbahasa Indonesia.
      // material_ui sudah membawa flutter_localizations, jadi tidak perlu dependensi tambahan.
      locale: const Locale('id'),
      supportedLocales: const [Locale('id')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
