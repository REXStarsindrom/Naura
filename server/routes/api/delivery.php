<?php

use App\Http\Controllers\AddressController;
use App\Http\Controllers\DeliveryController;
use Illuminate\Support\Facades\Route;

Route::middleware('auth:sanctum')->group(function () {
    Route::get('me/address', [AddressController::class, 'show']);
    Route::put('me/address', [AddressController::class, 'update']);

    Route::get('me/deliveries', [DeliveryController::class, 'index']);
    Route::get('deliveries/{delivery}', [DeliveryController::class, 'show'])->whereNumber('delivery');
    Route::get('deliveries/{delivery}/route', [DeliveryController::class, 'route'])->whereNumber('delivery');
    Route::get('deliveries/{delivery}/track', [DeliveryController::class, 'track'])->whereNumber('delivery');
});
