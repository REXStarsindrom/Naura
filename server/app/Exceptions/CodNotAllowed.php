<?php

namespace App\Exceptions;

use Illuminate\Http\JsonResponse;
use RuntimeException;

/**
 * Bayar tunai ditolak. $detail["error"] adalah kode yang dibaca app:
 * cod_unavailable, cod_blocked, cod_limit_count, cod_limit_amount.
 */
class CodNotAllowed extends RuntimeException
{
    /** @param array{error: string}&array<string, mixed> $detail */
    public function __construct(public readonly array $detail)
    {
        parent::__construct($detail['error']);
    }

    public function render(): JsonResponse
    {
        return response()->json($this->detail, 422);
    }
}
