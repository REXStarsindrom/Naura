<?php

use App\Exceptions\AccountDeletionBlocked;
use App\Exceptions\CodNotAllowed;
use App\Exceptions\InsufficientBalance;
use App\Exceptions\InvalidOtp;
use App\Exceptions\OtpLocked;
use App\Exceptions\PatunganClosed;
use App\Exceptions\QuotaExceeded;
use App\Http\Middleware\SecurityHeaders;
use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Request;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
        health: '/up',
    )
    ->withMiddleware(function (Middleware $middleware): void {
        // Paling luar: menandai semua respons, termasuk galat, preflight CORS, dan /up.
        $middleware->prepend(SecurityHeaders::class);
    })
    ->withExceptions(function (Exceptions $exceptions): void {
        $exceptions->shouldRenderJsonWhen(
            fn (Request $request) => $request->is('api/*') || $request->expectsJson(),
        );

        // Penolakan yang wajar, bukan kesalahan server.
        $exceptions->dontReport([
            QuotaExceeded::class,
            CodNotAllowed::class,
            PatunganClosed::class,
            InsufficientBalance::class,
            InvalidOtp::class,
            OtpLocked::class,
            AccountDeletionBlocked::class,
        ]);
    })->create();
