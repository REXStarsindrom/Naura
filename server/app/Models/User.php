<?php

namespace App\Models;

use App\Enums\UserRole;
use Database\Factories\UserFactory;
use Filament\Models\Contracts\FilamentUser;
use Filament\Panel;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\Hidden;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Laravel\Sanctum\HasApiTokens;

#[Fillable(['phone', 'name', 'role', 'rt_id'])]
#[Hidden(['password', 'remember_token'])]
class User extends Authenticatable implements FilamentUser
{
    /** @use HasFactory<UserFactory> */
    use HasApiTokens, HasFactory;

    protected function casts(): array
    {
        return [
            'role' => UserRole::class,
            'phone_verified_at' => 'datetime',
            'password' => 'hashed',
        ];
    }

    /** Panel web /admin hanya untuk peran admin; token API warga tidak relevan di sini. */
    public function canAccessPanel(Panel $panel): bool
    {
        return $this->role === UserRole::Admin;
    }

    public function rt(): BelongsTo
    {
        return $this->belongsTo(Rt::class);
    }

    public function wallet(): HasOne
    {
        return $this->hasOne(Wallet::class);
    }

    public function driverProfile(): HasOne
    {
        return $this->hasOne(DriverProfile::class);
    }

    /** Alamat rumah dari pin peta, atau null bila belum diisi. */
    public function addressApi(): ?array
    {
        if ($this->address_lat === null || $this->address_lng === null) {
            return null;
        }

        return ['lat' => (float) $this->address_lat, 'lng' => (float) $this->address_lng, 'text' => $this->address_text];
    }

    public function needsProfile(): bool
    {
        return $this->name === '' || $this->rt_id === null;
    }

    /** Bentuk JSON yang dibaca aplikasi. */
    public function toApi(): array
    {
        return [
            'id' => $this->id,
            'phone' => $this->phone,
            'name' => $this->name,
            'role' => $this->role->value,
            'rt' => $this->rt?->toArray(),
            'needs_profile' => $this->needsProfile(),
            'address' => $this->addressApi(),
        ];
    }
}
