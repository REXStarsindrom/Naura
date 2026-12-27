<?php

namespace Tests\Concerns;

use App\Models\Rt;
use App\Models\User;
use App\Services\WalletService;
use Database\Seeders\DatabaseSeeder;

trait MakesUsers
{
    protected function seedData(): void
    {
        $this->seed(DatabaseSeeder::class);
    }

    protected function rtId(string $name = 'RT 05 / RW 03'): int
    {
        return Rt::where('name', $name)->value('id');
    }

    protected function warga(int $balance = 0, ?int $rtId = null): User
    {
        $user = User::factory()->create(['rt_id' => $rtId ?? $this->rtId()]);

        if ($balance > 0) {
            app(WalletService::class)->credit($user, $balance, 'topup_simulated');
        }

        return $user;
    }
}
