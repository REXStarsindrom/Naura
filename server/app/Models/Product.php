<?php

namespace App\Models;

use App\Services\PrivateFileStore;
use Database\Factories\ProductFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

#[Fillable(['user_id', 'name', 'unit', 'normal_price', 'group_price', 'image_path', 'active', 'idempotency_key'])]
class Product extends Model
{
    /** @use HasFactory<ProductFactory> */
    use HasFactory;

    /** Batas harga per satuan: qty maksimal (1000) x harga tetap muat di entri dompet 32-bit. */
    public const MAX_PRICE = 1_000_000;

    protected function casts(): array
    {
        return ['active' => 'boolean'];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function patungans(): HasMany
    {
        return $this->hasMany(Patungan::class);
    }

    public function scopeActive(Builder $query): Builder
    {
        return $query->where('active', true);
    }

    /** Bentuk JSON yang dibaca aplikasi. image_url = URL bertanda tangan 10 menit, null bila belum ada foto. */
    public function toApi(): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'unit' => $this->unit,
            'normal_price' => $this->normal_price,
            'group_price' => $this->group_price,
            'image_url' => $this->image_path ? app(PrivateFileStore::class)->signedUrl($this->image_path) : null,
            'active' => $this->active,
            'seller' => $this->user?->name ?? '',
        ];
    }
}
