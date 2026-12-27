<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;

#[Fillable(['wallet_id', 'amount', 'kind', 'ref_type', 'ref_id'])]
class WalletEntry extends Model
{
    public $timestamps = false;

    protected $hidden = ['wallet_id', 'ref_type', 'ref_id'];

    protected function casts(): array
    {
        return ['created_at' => 'datetime'];
    }
}
