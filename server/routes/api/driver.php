<?php

use App\Http\Controllers\DriverController;
use App\Http\Controllers\DriverJobController;
use App\Http\Controllers\DriverMoneyController;
use App\Http\Controllers\DriverRegistrationController;
use App\Http\Controllers\DriverStopController;
use App\Http\Middleware\EnsureVerifiedDriver;
use Illuminate\Support\Facades\Route;

Route::middleware('auth:sanctum')->prefix('driver')->group(function () {
    // Satu-satunya yang terbuka sebelum diverifikasi: mendaftar dan membaca status pendaftaran.
    Route::get('registration', [DriverRegistrationController::class, 'show']);
    Route::post('register', [DriverRegistrationController::class, 'store'])->middleware('throttle:10,1');

    Route::middleware(EnsureVerifiedDriver::class)->group(function () {
        Route::get('profile', [DriverController::class, 'profile']);
        Route::post('online', [DriverController::class, 'online']);
        Route::post('offline', [DriverController::class, 'offline']);
        Route::post('location', [DriverController::class, 'location'])->middleware('throttle:30,1');

        Route::get('jobs', [DriverJobController::class, 'index']);
        Route::get('jobs/mine', [DriverJobController::class, 'mine']);
        Route::get('jobs/{delivery}', [DriverJobController::class, 'show'])->whereNumber('delivery');
        Route::post('jobs/{delivery}/accept', [DriverJobController::class, 'accept'])->whereNumber('delivery');
        Route::post('jobs/{delivery}/reject', [DriverJobController::class, 'reject'])->whereNumber('delivery');
        Route::post('jobs/{delivery}/pickup', [DriverJobController::class, 'pickup'])->whereNumber('delivery');

        Route::post('stops/{stop}/arrive', [DriverStopController::class, 'arrive'])->whereNumber('stop');
        Route::post('stops/{stop}/handover', [DriverStopController::class, 'handover'])->whereNumber('stop');
        Route::post('stops/{stop}/cod', [DriverStopController::class, 'cod'])->whereNumber('stop');

        Route::get('earnings', [DriverMoneyController::class, 'earnings']);
        Route::get('remittances', [DriverMoneyController::class, 'remittances']);
        Route::post('remittances', [DriverMoneyController::class, 'remit']);
    });
});
