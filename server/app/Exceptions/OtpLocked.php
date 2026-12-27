<?php

namespace App\Exceptions;

use Illuminate\Http\JsonResponse;
use RuntimeException;

class OtpLocked extends RuntimeException
{
    public function __construct()
    {
        parent::__construct('otp_locked');
    }

    public function render(): JsonResponse
    {
        return response()->json(['error' => 'otp_locked'], 429);
    }
}
