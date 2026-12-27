<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;

#[Fillable(['driver_id', 'delivery_id', 'lat', 'lng', 'speed', 'heading', 'recorded_at'])]
class LocationPing extends Model
{
    public $timestamps = false;

    protected function casts(): array
    {
        return ['recorded_at' => 'datetime', 'lat' => 'float', 'lng' => 'float'];
    }
}
