<?php

namespace App\Exceptions;

use Illuminate\Http\JsonResponse;
use RuntimeException;

class QuotaExceeded extends RuntimeException
{
    public function __construct(public readonly int $remaining)
    {
        parent::__construct('quota_exceeded');
    }

    public function render(): JsonResponse
    {
        return response()->json(['error' => 'quota_exceeded', 'remaining' => $this->remaining], 409);
    }
}
