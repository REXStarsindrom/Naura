<?php

namespace App\Services\Otp;

use App\Exceptions\InvalidOtp;
use App\Exceptions\OtpLocked;
use App\Models\OtpCode;

class OtpService
{
    public function __construct(private readonly OtpSender $sender) {}

    public function request(string $phone): void
    {
        OtpCode::where('phone', $phone)->delete();

        $code = $this->generate();
        OtpCode::create([
            'phone' => $phone,
            'code_hash' => $this->hash($code),
            'expires_at' => now()->addMinutes(config('naura.otp_ttl_minutes')),
            'attempts' => 0,
        ]);

        $this->sender->send($phone, $code);
    }

    /** @throws InvalidOtp|OtpLocked */
    public function verify(string $phone, string $code): void
    {
        $otp = OtpCode::where('phone', $phone)->latest('id')->first();

        if ($otp === null || $otp->expires_at->isPast()) {
            throw new InvalidOtp('otp_expired');
        }

        // Hitung percobaan lebih dulu dan atomik, supaya tebakan paralel tidak lolos dari batas.
        $counted = OtpCode::whereKey($otp->id)
            ->where('attempts', '<', config('naura.otp_max_attempts'))
            ->increment('attempts');

        if ($counted === 0) {
            throw new OtpLocked;
        }

        if (! hash_equals($otp->code_hash, $this->hash($code))) {
            throw new InvalidOtp('otp_invalid');
        }

        $otp->delete();
    }

    private function generate(): string
    {
        $fixed = config('naura.otp_fixed_code');

        if ($fixed && app()->environment(['local', 'testing'])) {
            return (string) $fixed;
        }

        return str_pad((string) random_int(0, 999999), 6, '0', STR_PAD_LEFT);
    }

    private function hash(string $code): string
    {
        return hash_hmac('sha256', $code, (string) config('app.key'));
    }
}
