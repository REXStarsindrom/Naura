<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;

#[Fillable(['name', 'kelurahan', 'posko_name', 'posko_lat', 'posko_lng'])]
class Rt extends Model
{
    protected $hidden = ['created_at', 'updated_at'];

    protected function casts(): array
    {
        return ['posko_lat' => 'float', 'posko_lng' => 'float'];
    }
}
