<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Facades\DB;

#[Fillable(['driver_id', 'amount', 'status'])]
class Remittance extends Model
{
    public const PENDING = 'pending';

    public const CONFIRMED = 'confirmed';

    protected $hidden = ['driver_id', 'confirmed_by'];

    protected function casts(): array
    {
        return ['confirmed_at' => 'datetime', 'amount' => 'integer'];
    }

    public function driver(): BelongsTo
    {
        return $this->belongsTo(User::class, 'driver_id');
    }

    /**
     * Admin mengonfirmasi uang sudah diterima: status jadi confirmed dan satu entri ledger (-amount)
     * menolkan tunai terutang. Aman diulang. Mengembalikan false bila sebelumnya sudah dikonfirmasi.
     */
    public function confirm(?User $by = null): bool
    {
        return DB::transaction(function () use ($by) {
            $row = static::whereKey($this->id)->lockForUpdate()->firstOrFail();
            if ($row->status === self::CONFIRMED) {
                return false;
            }

            $row->forceFill(['status' => self::CONFIRMED, 'confirmed_at' => now(), 'confirmed_by' => $by?->id])->save();
            DriverEntry::record($row->driver_id, DriverEntry::REMITTANCE, -$row->amount, $row);
            $this->setRawAttributes($row->getAttributes(), true);

            return true;
        });
    }
}
