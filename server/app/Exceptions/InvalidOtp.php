<?php

namespace App\Exceptions;

use Illuminate\Http\JsonResponse;
use RuntimeException;

class InvalidOtp extends RuntimeException
{
    /** @param 'otp_invalid'|'otp_expired' $reason */
    public function __construct(public readonly string $reason)
    {
        parent::__construct($reason);
    }

    public function render(): JsonResponse
    {
        return response()->json(['error' => $this->reason], 422);
    }
}
