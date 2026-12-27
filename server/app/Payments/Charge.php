<?php

namespace App\Payments;

use Carbon\CarbonInterface;

final readonly class Charge
{
    /** @param array<string, mixed> $instructions yang ditampilkan ke warga (QR, nomor VA, dst) */
    public function __construct(
        public string $providerRef,
        public ?CarbonInterface $expiresAt,
        public array $instructions,
    ) {}
}
