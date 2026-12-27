<?php

namespace App\Providers;

use App\Payments\FakePaymentGateway;
use App\Payments\PaymentGateway;
use App\Services\Otp\LogOtpSender;
use App\Services\Otp\OtpSender;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;
use RuntimeException;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        // Gagal tertutup: di produksi tidak boleh ada pengirim OTP yang menulis kode ke log.
        $this->app->bind(OtpSender::class, function ($app) {
            if ($app->environment('production')) {
                throw new RuntimeException('OtpSender produksi belum dikonfigurasi.');
            }

            return new LogOtpSender;
        });

        // Penyedia nyata (Midtrans/Xendit) belum dipilih (5.1): hanya fake, dan fake tidak boleh di produksi.
        $this->app->bind(PaymentGateway::class, function ($app) {
            $provider = config('naura.payments.provider');
            if ($provider !== 'fake' || $app->environment('production')) {
                throw new RuntimeException("PaymentGateway '{$provider}' belum tersedia di environment ini.");
            }

            return new FakePaymentGateway((string) config('naura.payments.webhook_secret'));
        });
    }

    public function boot(): void
    {
        RateLimiter::for('api', fn (Request $r) => Limit::perMinute(120)->by($r->user()?->id ?: $r->ip()));

        RateLimiter::for('otp', fn (Request $r) => [
            Limit::perMinute(5)->by('otp-ip:'.$r->ip()),
            Limit::perMinute(5)->by('otp-phone:'.$r->input('phone')),
        ]);

        RateLimiter::for('join', fn (Request $r) => Limit::perMinute(10)->by($r->user()?->id ?: $r->ip()));

        RateLimiter::for('ai', fn (Request $r) => Limit::perMinute((int) config('ai.per_minute'))->by($r->user()?->id ?: $r->ip()));
    }
}
