<?php

use App\Http\Controllers\PaymentOptionsController;
use App\Http\Controllers\PaymentWebhookController;
use App\Http\Controllers\TopupIntentController;
use Illuminate\Support\Facades\Route;

// Metode bayar per ikut patungan dan top-up lewat gateway (U.8, 5.2). Dimuat di dalam grup v1 oleh routes/api.php.
Route::middleware('auth:sanctum')->group(function () {
    Route::get('patungan/{id}/payment-options', [PaymentOptionsController::class, 'show']);
    Route::post('wallet/topup-intent', [TopupIntentController::class, 'store'])->middleware('throttle:20,1');
});

// Publik: tanpa auth, tanda tangan diverifikasi di controller lewat PaymentGateway.
Route::post('payments/webhook', [PaymentWebhookController::class, 'handle']);
