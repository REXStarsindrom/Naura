<?php

use App\Http\Controllers\Auth\OtpController;
use App\Http\Controllers\MeController;
use App\Http\Controllers\ParticipationController;
use App\Http\Controllers\PatunganController;
use App\Http\Controllers\WalletController;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->middleware('throttle:api')->group(function () {
    Route::prefix('auth/otp')->middleware('throttle:otp')->group(function () {
        Route::post('request', [OtpController::class, 'request']);
        Route::post('verify', [OtpController::class, 'verify']);
    });

    Route::middleware('auth:sanctum')->group(function () {
        Route::get('me', [MeController::class, 'show']);
        Route::patch('me', [MeController::class, 'update']);
        Route::post('logout', [MeController::class, 'logout']);
        Route::get('rts', [MeController::class, 'rts']);
        Route::get('me/participations', [ParticipationController::class, 'index']);

        Route::get('patungan', [PatunganController::class, 'index']);
        Route::get('patungan/{id}', [PatunganController::class, 'show']);
        Route::post('patungan/{id}/join', [PatunganController::class, 'join'])->middleware('throttle:join');

        Route::get('wallet', [WalletController::class, 'show']);
        Route::get('wallet/entries', [WalletController::class, 'entries']);
        Route::post('wallet/topup', [WalletController::class, 'topup']);
    });

    // Satu berkas per fitur di routes/api/*.php (masing-masing mendeklarasikan middleware-nya sendiri).
    foreach (glob(__DIR__.'/api/*.php') ?: [] as $file) {
        require $file;
    }
});
