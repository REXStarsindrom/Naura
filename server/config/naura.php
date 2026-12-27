<?php

return [
    // Hanya dipakai kalau APP_ENV = local atau testing. Diabaikan di produksi.
    'otp_fixed_code' => env('OTP_FIXED_CODE'),
    'otp_ttl_minutes' => 5,
    'otp_max_attempts' => 5,

    // ASUMSI sampai Captain memutuskan (U.7). Semua angka bisa diubah lewat env.
    'cod' => [
        // Bayar tunai hanya untuk patungan yang diambil di posko (lihat App\Payments\CodPolicy).
        'enabled' => (bool) env('COD_ENABLED', true),
        // Maksimal partisipasi COD yang belum selesai (status pending_cod) per warga.
        'max_open' => (int) env('COD_MAX_OPEN', 2),
        // Maksimal total nilai (Rupiah) partisipasi COD yang belum selesai per warga.
        'max_total' => (int) env('COD_MAX_TOTAL', 300000),
    ],

    'payments' => [
        // fake = tanpa penyedia nyata (tidak boleh di produksi). Midtrans/Xendit belum dipilih (5.1).
        'provider' => env('PAYMENT_PROVIDER', 'fake'),
        // Rahasia tanda tangan webhook. Kosong = semua webhook ditolak.
        'webhook_secret' => env('PAYMENT_WEBHOOK_SECRET'),
    ],
];
