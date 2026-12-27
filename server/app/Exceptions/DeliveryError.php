<?php

namespace App\Exceptions;

use Illuminate\Http\JsonResponse;
use RuntimeException;

/** Penolakan yang wajar di alur antar (bukan kesalahan server): kode galat + status HTTP tetap. */
class DeliveryError extends RuntimeException
{
    public function __construct(public readonly string $error, public readonly int $status, public readonly array $extra = [])
    {
        parent::__construct($error);
    }

    public static function invalidTransition(string $from, string $to): self
    {
        return new self('invalid_transition', 422, ['from' => $from, 'to' => $to]);
    }

    public static function forbidden(): self
    {
        return new self('forbidden', 403);
    }

    public function render(): JsonResponse
    {
        return response()->json(['error' => $this->error] + $this->extra, $this->status);
    }

    /** Dianggap sudah dilaporkan: tidak masuk log sebagai kesalahan. */
    public function report(): void {}
}
