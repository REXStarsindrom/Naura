<?php

use App\Http\Controllers\AiChatController;
use Illuminate\Support\Facades\Route;

Route::middleware(['auth:sanctum', 'throttle:ai'])->group(function () {
    Route::post('ai/chat', [AiChatController::class, 'chat']);
});
