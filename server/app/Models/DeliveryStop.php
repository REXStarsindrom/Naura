<?php

namespace App\Models;

use App\Enums\StopStatus;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable([
    'delivery_id', 'seq', 'user_id', 'lat', 'lng', 'address', 'status', 'handover_code',
    'cod_amount', 'cod_collected_at',
])]
class DeliveryStop extends Model
{
    /** Kode hanya keluar lewat DeliveryPresenter, ke warga pemiliknya. Tidak pernah lewat toArray(). */
    protected $hidden = ['handover_code', 'code_attempts', 'proof_photo'];

    protected function casts(): array
    {
        return [
            'status' => StopStatus::class,
            'lat' => 'float',
            'lng' => 'float',
            'proof_lat' => 'float',
            'proof_lng' => 'float',
            'cod_collected_at' => 'datetime',
            'arrived_at' => 'datetime',
            'delivered_at' => 'datetime',
        ];
    }

    public function delivery(): BelongsTo
    {
        return $this->belongsTo(Delivery::class);
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function hasCod(): bool
    {
        return $this->cod_amount > 0;
    }

    public function codPending(): bool
    {
        return $this->hasCod() && $this->cod_collected_at === null;
    }
}
