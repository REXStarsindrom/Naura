<?php

use App\Http\Controllers\OpenPatunganController;
use App\Http\Controllers\ProductController;
use App\Http\Controllers\SellerOrderController;
use Illuminate\Support\Facades\Route;

// Penjual (katalog barang, pesanan masuk) dan warga membuka patungan. Peran dijaga Policy/FormRequest, bukan route.
Route::middleware('auth:sanctum')->group(function () {
    Route::get('products', [ProductController::class, 'catalog']);

    Route::prefix('seller')->group(function () {
        Route::apiResource('products', ProductController::class)->names('seller.products');
        Route::post('products/{product}/photo', [ProductController::class, 'photo']);
        Route::get('orders', [SellerOrderController::class, 'index']);
    });

    Route::post('patungan', OpenPatunganController::class)->middleware('throttle:10,1');
});
