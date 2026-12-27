<?php

namespace App\Exceptions;

use App\Enums\ApprovalStatus;
use Illuminate\Contracts\Debug\ShouldntReport;
use Illuminate\Http\JsonResponse;
use RuntimeException;

class ApprovalAlreadyDecided extends RuntimeException implements ShouldntReport
{
    public function __construct(public readonly ApprovalStatus $status)
    {
        parent::__construct('already_decided');
    }

    public function render(): JsonResponse
    {
        return response()->json(['error' => 'already_decided', 'status' => $this->status->value], 409);
    }
}
