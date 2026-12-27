<?php

use App\Http\Controllers\ApprovalController;
use Illuminate\Support\Facades\Route;

Route::middleware('auth:sanctum')->group(function () {
    Route::get('approvals', [ApprovalController::class, 'index']);
    Route::post('approvals/{approval}/decide', [ApprovalController::class, 'decide']);
});
