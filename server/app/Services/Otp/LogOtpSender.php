<?php

namespace App\Services\Otp;

use Illuminate\Support\Facades\Log;

/** Hanya untuk pengembangan: kode tertulis di log. Jangan dipakai di produksi. */
class LogOtpSender implements OtpSender
{
    public function send(string $phone, string $code): void
    {
        Log::info("OTP untuk {$phone}: {$code}");
    }
}
