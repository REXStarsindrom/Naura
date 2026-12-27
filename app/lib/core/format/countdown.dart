/// "Tutup 2 hari lagi". Selalu dibulatkan ke bawah supaya tidak menjanjikan waktu lebih lama dari yang ada.
String closesInLabel(DateTime closesAt, DateTime now) {
  final d = closesAt.difference(now);
  if (d <= Duration.zero) return 'Sudah ditutup';
  if (d.inDays >= 1) return 'Tutup ${d.inDays} hari lagi';
  if (d.inHours >= 1) return 'Tutup ${d.inHours} jam lagi';
  if (d.inMinutes >= 1) return 'Tutup ${d.inMinutes} menit lagi';
  return 'Tutup sebentar lagi';
}
