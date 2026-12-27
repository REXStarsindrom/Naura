<?php

namespace App\Exceptions;

use Illuminate\Http\JsonResponse;
use RuntimeException;

class PatunganClosed extends RuntimeException
{
    public function __construct()
    {
        parent::__construct('patungan_closed');
    }

    public function render(): JsonResponse
    {
        return response()->json(['error' => 'patungan_closed'], 409);
    }
}
