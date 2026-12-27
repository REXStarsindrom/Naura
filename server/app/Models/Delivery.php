<?php

namespace App\Models;

use App\Enums\DeliveryStatus;
use App\Enums\Fulfillment;
use App\Exceptions\DeliveryError;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

#[Fillable(['patungan_id', 'driver_id', 'status', 'fulfillment', 'fee', 'assigned_at', 'picked_up_at', 'completed_at'])]
class Delivery extends Model
{
    protected function casts(): array
    {
        return [
            'status' => DeliveryStatus::class,
            'fulfillment' => Fulfillment::class,
            'assigned_at' => 'datetime',
            'picked_up_at' => 'datetime',
            'completed_at' => 'datetime',
        ];
    }

    public function patungan(): BelongsTo
    {
        return $this->belongsTo(Patungan::class);
    }

    public function driver(): BelongsTo
    {
        return $this->belongsTo(User::class, 'driver_id');
    }

    public function stops(): HasMany
    {
        return $this->hasMany(DeliveryStop::class)->orderBy('seq');
    }

    public function isDriver(User $user): bool
    {
        return $this->driver_id !== null && $this->driver_id === $user->id;
    }

    /**
     * Pindah status dalam SATU UPDATE bersyarat (status harus masih yang terakhir kita lihat),
     * jadi dua permintaan bersamaan tidak bisa sama-sama lolos. Transisi tidak sah = 422.
     *
     * @param  array<string, mixed>  $attrs  kolom tambahan yang ditulis bersama
     */
    public function advance(DeliveryStatus $to, array $attrs = []): void
    {
        $from = $this->status;
        if (! $from->canGoTo($to)) {
            throw DeliveryError::invalidTransition($from->value, $to->value);
        }

        $changed = static::whereKey($this->id)
            ->where('status', $from->value)
            ->update(['status' => $to->value] + $attrs);

        if ($changed !== 1) {
            throw DeliveryError::invalidTransition($this->fresh()->status->value, $to->value);
        }

        $this->refresh();
    }
}
