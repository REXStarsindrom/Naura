const _bulan = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

/// "27 Des 2026, 14.30" dalam jam lokal HP. Tidak memakai intl supaya tidak perlu inisialisasi locale.
String formatTanggal(DateTime t) {
  final l = t.toLocal();
  final jam = l.hour.toString().padLeft(2, '0');
  final menit = l.minute.toString().padLeft(2, '0');
  return '${l.day} ${_bulan[l.month - 1]} ${l.year}, $jam.$menit';
}
