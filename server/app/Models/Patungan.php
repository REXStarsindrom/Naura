<?php

namespace App\Models;

use App\Enums\PatunganStatus;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;

#[Fillable([
    'id', 'rt_id', 'product_id', 'opener_id', 'name', 'seller', 'unit', 'normal_price', 'group_price',
    'collected_qty', 'target_qty', 'status', 'closes_at', 'pickup_place', 'pickup_time',
    'idempotency_key',
])]
class Patungan extends Model
{
    public $incrementing = false;

    protected $keyType = 'string';

    protected $hidden = ['created_at', 'updated_at', 'opener_id', 'idempotency_key'];

    protected function casts(): array
    {
        return [
            'status' => PatunganStatus::class,
            'closes_at' => 'datetime',
        ];
    }

    /** Warga hanya melihat patungan di RT-nya. */
    public function scopeVisibleTo(Builder $query, User $user): Builder
    {
        return $query->where('rt_id', $user->rt_id);
    }

    public function remaining(): int
    {
        return max(0, $this->target_qty - $this->collected_qty);
    }

    public function totalFor(int $qty): int
    {
        return $qty * $this->group_price;
    }

    public function isJoinable(): bool
    {
        return $this->status === PatunganStatus::Open && $this->closes_at->isFuture();
    }

    /**
     * Tambah kuota dalam SATU UPDATE atomik: cek status, deadline, sisa, dan
     * tulis tidak boleh terpisah, kalau tidak dua warga bisa melewati kuota
     * bersamaan. false = tidak ada baris yang berubah (cek penyebabnya sendiri).
     */
    public static function tryJoin(string $id, int $qty): bool
    {
        return static::whereKey($id)
            ->where('status', PatunganStatus::Open->value)
            ->where('closes_at', '>', now())
            ->whereRaw('collected_qty + ? <= target_qty', [$qty])
            ->increment('collected_qty', $qty) === 1;
    }
}
