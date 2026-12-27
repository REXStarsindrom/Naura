<?php

namespace App\Models;

use App\Enums\UserRole;
use DomainException;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Facades\DB;

#[Fillable(['user_id', 'vehicle', 'plate', 'ktp_path'])]
class DriverProfile extends Model
{
    /** Foto KTP tidak pernah ikut keluar lewat JSON. */
    protected $hidden = ['ktp_path'];

    protected function casts(): array
    {
        return [
            'verified_at' => 'datetime',
            'is_online' => 'boolean',
            'last_lat' => 'float',
            'last_lng' => 'float',
            'last_seen_at' => 'datetime',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function isVerified(): bool
    {
        return $this->verified_at !== null;
    }

    /** Admin memverifikasi: profil terverifikasi dan akunnya jadi mitra_antar, bersamaan. Aman diulang. */
    public function verify(): void
    {
        DB::transaction(function () {
            $user = User::whereKey($this->user_id)->lockForUpdate()->firstOrFail();
            if (! in_array($user->role, [UserRole::Warga, UserRole::MitraAntar], true)) {
                throw new DomainException("Akun berperan {$user->role->value} tidak bisa jadi mitra antar.");
            }

            $this->forceFill(['verified_at' => $this->verified_at ?? now()])->save();
            $user->forceFill(['role' => UserRole::MitraAntar])->save();
        });
    }
}
