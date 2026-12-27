/// Ubah ketikan pengguna jadi format internasional, atau null kalau bukan nomor seluler Indonesia.
/// "0812-3456-7890", "812 3456 7890", "+62 812 3456 7890" -> "+6281234567890".
String? normalizePhone(String input) {
  var digits = input.replaceAll(RegExp(r'\D'), '');
  if (digits.startsWith('62')) digits = digits.substring(2);
  if (digits.startsWith('0')) digits = digits.substring(1);
  // Nomor seluler Indonesia diawali 8 dan panjangnya 9 sampai 13 digit (sama dengan aturan server).
  return RegExp(r'^8\d{7,11}$').hasMatch(digits) ? '+62$digits' : null;
}
