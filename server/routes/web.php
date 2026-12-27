<?php

use Illuminate\Support\Facades\Route;

// Semua endpoint API ada di routes/api.php dan routes/api/*.php. Health check: /up (bootstrap/app.php).

// Halaman publik tanpa sesi dan tanpa cookie: tidak ada yang perlu dilacak di halaman ini.
Route::view('/kebijakan-privasi', 'kebijakan-privasi')->withoutMiddleware('web');
