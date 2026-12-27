<?php

namespace Tests\Support;

use App\Services\Otp\OtpSender;

class FakeOtpSender implements OtpSender
{
    public ?string $phone = null;

    public ?string $code = null;

    public function send(string $phone, string $code): void
    {
        $this->phone = $phone;
        $this->code = $code;
    }
}
