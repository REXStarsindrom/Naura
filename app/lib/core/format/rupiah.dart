import 'package:intl/intl.dart';

final _rupiah = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp',
  decimalDigits: 0,
);

/// 26000 -> "Rp26.000"
String formatRupiah(int amount) => _rupiah.format(amount);
