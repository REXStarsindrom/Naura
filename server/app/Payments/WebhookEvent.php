<?php

namespace App\Payments;

final readonly class WebhookEvent
{
    /** @param 'paid'|'failed'|'expired' $status */
    public function __construct(
        public string $eventId,
        public string $reference,
        public string $status,
        public int $amount,
    ) {}
}
