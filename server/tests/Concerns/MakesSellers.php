<?php

namespace Tests\Concerns;

use App\Enums\UserRole;
use App\Models\Product;
use App\Models\User;

trait MakesSellers
{
    protected function penjual(string $name = 'Toko Berkah'): User
    {
        return User::factory()->role(UserRole::Penjual)->create(['name' => $name]);
    }

    protected function product(User $seller, array $attributes = []): Product
    {
        return Product::factory()->create(['user_id' => $seller->id, ...$attributes]);
    }
}
