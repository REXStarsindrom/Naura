<?php

use App\Http\Controllers\AkunController;
use Illuminate\Support\Facades\Route;

// Hapus akun (5.7). Throttle ketat: tindakan sekali jalan, tidak perlu dicoba berulang.
// Prefiks "akun-hapus:" wajib: throttle bernomor tanpa prefiks memakai kunci yang sama untuk semua rute
// (per user), jadi hitungannya akan tercampur dengan rute lain yang juga memakai throttle:N,M.
Route::delete('me', [AkunController::class, 'destroy'])->middleware(['auth:sanctum', 'throttle:5,1,akun-hapus:']);
