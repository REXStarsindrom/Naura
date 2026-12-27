<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

#[Fillable(['user_id'])]
class Wallet extends Model
{
    public function entries(): HasMany
    {
        return $this->hasMany(WalletEntry::class);
    }
}
