<?php

namespace App\Policies;

use App\Enums\UserRole;
use App\Models\Delivery;
use App\Models\Participation;
use App\Models\User;

class DeliveryPolicy
{
    /** Lihat detail dan rute: driver job itu, peserta patungannya, atau admin. */
    public function view(User $user, Delivery $delivery): bool
    {
        return $user->role === UserRole::Admin
            || $delivery->isDriver($user)
            || $this->isParticipant($user, $delivery);
    }

    /** Pelacakan posisi driver: hanya warga peserta (privasi lokasi). */
    public function track(User $user, Delivery $delivery): bool
    {
        return $this->isParticipant($user, $delivery);
    }

    private function isParticipant(User $user, Delivery $delivery): bool
    {
        return Participation::where('patungan_id', $delivery->patungan_id)
            ->where('user_id', $user->id)
            ->whereNotIn('status', [Participation::REFUNDED, Participation::CANCELLED])
            ->exists();
    }
}
