<?php

return [
    // Alamat dasar server OSRM (mis. http://localhost:5000). Kosong = routing tidak tersedia (503).
    'osrm_url' => env('OSRM_URL'),
    'osrm_timeout_seconds' => 5,
    'route_cache_seconds' => 120,

    // Upah mitra per job: dasar + per titik. Angka awal, Captain yang memutuskan.
    'fee_base' => (int) env('DELIVERY_FEE_BASE', 8000),
    'fee_per_stop' => (int) env('DELIVERY_FEE_PER_STOP', 2000),

    // Salah kode serah terima sebanyak ini mengunci jalur kode untuk titik itu (jalur foto tetap terbuka).
    'handover_max_attempts' => 5,

    'ping_retention_days' => 30,
];
