<?php

namespace App\Exceptions;

use Illuminate\Http\JsonResponse;
use RuntimeException;

class InsufficientBalance extends RuntimeException
{
    public function __construct(public readonly int $balance, public readonly int $needed)
    {
        parent::__construct('insufficient_balance');
    }

    public function render(): JsonResponse
    {
        return response()->json([
            'error' => 'insufficient_balance',
            'balance' => $this->balance,
            'needed' => $this->needed,
        ], 422);
    }
}
