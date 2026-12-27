<?php

// Aplikasi seluler asli tidak memakai CORS. Daftar ini hanya untuk klien browser (mis. build web atau
// panel admin di domain lain). Bawaan kosong = tidak ada asal yang diizinkan. Isi di .env, pisahkan koma:
// CORS_ALLOWED_ORIGINS=https://admin.contoh.id,https://app.contoh.id
return [

    'paths' => ['api/*'],

    'allowed_methods' => ['GET', 'POST', 'PATCH', 'PUT', 'DELETE', 'OPTIONS'],

    'allowed_origins' => array_values(array_filter(array_map(
        'trim',
        explode(',', (string) env('CORS_ALLOWED_ORIGINS', '')),
    ))),

    'allowed_origins_patterns' => [],

    'allowed_headers' => ['Accept', 'Authorization', 'Content-Type', 'Idempotency-Key', 'X-Requested-With'],

    'exposed_headers' => [],

    'max_age' => 600,

    // Autentikasi memakai token Bearer, bukan cookie.
    'supports_credentials' => false,

];
