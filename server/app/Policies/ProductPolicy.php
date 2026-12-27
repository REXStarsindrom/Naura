<?php

namespace App\Policies;

use App\Enums\UserRole;
use App\Models\Product;
use App\Models\User;

/** Hanya penjual, dan hanya atas barangnya sendiri. Warga, mitra antar, dan admin ditolak (403). */
class ProductPolicy
{
    public function viewAny(User $user): bool
    {
        return $user->role === UserRole::Penjual;
    }

    public function create(User $user): bool
    {
        return $user->role === UserRole::Penjual;
    }

    public function view(User $user, Product $product): bool
    {
        return $this->owns($user, $product);
    }

    public function update(User $user, Product $product): bool
    {
        return $this->owns($user, $product);
    }

    public function delete(User $user, Product $product): bool
    {
        return $this->owns($user, $product);
    }

    /** Pesanan masuk (partisipasi pada patungan dari barang penjual). */
    public function viewOrders(User $user): bool
    {
        return $user->role === UserRole::Penjual;
    }

    private function owns(User $user, Product $product): bool
    {
        return $user->role === UserRole::Penjual && $product->user_id === $user->id;
    }
}
