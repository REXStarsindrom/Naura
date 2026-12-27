<?php

namespace App\Enums;

enum StopStatus: string
{
    case Pending = 'pending';
    case Arrived = 'arrived';
    case Delivered = 'delivered';
}
