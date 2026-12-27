<?php

namespace App\Enums;

enum PatunganStatus: string
{
    case Open = 'open';
    case Closed = 'closed';
    case Fulfilled = 'fulfilled';
    case Cancelled = 'cancelled';
}
