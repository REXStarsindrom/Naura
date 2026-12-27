import '../../../core/format/rupiah.dart';
import '../domain/payment_options.dart';

/// Kalimat untuk Ibu dari kode alasan server. [usage] melengkapi angka batas bila ada.
String codReasonText(String code, CodUsage? usage) => switch (code) {
  'cod_unavailable' => 'Bayar tunai tidak tersedia untuk patungan ini.',
  'cod_blocked' => 'Bayar tunai sedang ditutup untuk akun Ibu.',
  'cod_limit_count' =>
    usage == null
        ? 'Batas pesanan tunai yang belum dibayar sudah tercapai.'
        : 'Ibu masih punya ${usage.openCount} pesanan tunai yang belum '
              'dibayar, batasnya ${usage.maxOpen}. Bayar dulu yang lama untuk menambah.',
  'cod_limit_amount' =>
    usage == null
        ? 'Total tunai yang belum dibayar akan melewati batas.'
        : 'Total tunai yang belum dibayar akan melewati batas '
              '${formatRupiah(usage.maxTotal)} (sekarang ${formatRupiah(usage.openTotal)}).',
  _ => 'Bayar tunai belum bisa dipakai sekarang.',
};

/// Alasan satu metode tidak tersedia, untuk kartu pilihan.
String unavailableText(PaymentOptions options, MethodOption option) =>
    switch (option.method) {
      PaymentMethod.wallet =>
        'Perlu tambahan ${formatRupiah(options.amount - options.balance)}.',
      PaymentMethod.cod => codReasonText(option.reason ?? '', options.cod),
    };

String codErrorText(CodNotAllowedException e) => codReasonText(e.code, e.usage);
