<?php

namespace App\Exceptions;

use Illuminate\Http\JsonResponse;
use RuntimeException;

class RoutingUnavailable extends RuntimeException
{
    public function render(): JsonResponse
    {
        return response()->json(['error' => 'routing_unavailable'], 503);
    }
}
