<?php

namespace App\Enums;

enum DeliveryStatus: string
{
    case Pending = 'pending';
    case Accepted = 'accepted';
    case PickedUp = 'picked_up';
    case Completed = 'completed';
    case Cancelled = 'cancelled';

    /** @return list<self> */
    public function next(): array
    {
        return match ($this) {
            self::Pending => [self::Accepted, self::Cancelled],
            // Accepted -> Pending = driver melepas job sebelum mengambil barang.
            self::Accepted => [self::PickedUp, self::Pending, self::Cancelled],
            self::PickedUp => [self::Completed],
            self::Completed, self::Cancelled => [],
        };
    }

    public function canGoTo(self $to): bool
    {
        return in_array($to, $this->next(), true);
    }

    /** Job yang sedang dikerjakan driver. */
    public function isActive(): bool
    {
        return $this === self::Accepted || $this === self::PickedUp;
    }
}
