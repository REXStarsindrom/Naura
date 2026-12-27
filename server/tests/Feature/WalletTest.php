<?php

namespace Tests\Feature;

use App\Services\WalletService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\Concerns\MakesUsers;
use Tests\TestCase;

class WalletTest extends TestCase
{
    use MakesUsers, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seedData();
    }

    public function test_new_wallet_is_empty_and_allows_simulated_topup_locally(): void
    {
        Sanctum::actingAs($this->warga());

        $this->getJson('/api/v1/wallet')
            ->assertOk()
            ->assertExactJson(['balance' => 0, 'can_topup_simulated' => true]);
    }

    public function test_topup_adds_a_ledger_entry_and_the_balance_is_their_sum(): void
    {
        Sanctum::actingAs($this->warga());

        $this->postJson('/api/v1/wallet/topup', ['amount' => 50000])->assertOk()->assertJsonPath('balance', 50000);
        $this->postJson('/api/v1/wallet/topup', ['amount' => 25000])->assertOk()->assertJsonPath('balance', 75000);

        $entries = $this->getJson('/api/v1/wallet/entries')->assertOk()->json();

        $this->assertSame([25000, 50000], array_column($entries, 'amount'));
        $this->assertSame(75000, array_sum(array_column($entries, 'amount')));
    }

    public function test_topup_rejects_bad_amounts(): void
    {
        Sanctum::actingAs($this->warga());

        foreach ([0, 999, -5000, 1000001, 'abc'] as $bad) {
            $this->postJson('/api/v1/wallet/topup', ['amount' => $bad])->assertStatus(422);
        }
    }

    public function test_simulated_topup_does_not_exist_in_production(): void
    {
        Sanctum::actingAs($this->warga());
        $this->app->detectEnvironment(fn () => 'production');

        $this->postJson('/api/v1/wallet/topup', ['amount' => 50000])->assertNotFound();
        $this->getJson('/api/v1/wallet')->assertJsonPath('can_topup_simulated', false);
    }

    public function test_wallets_are_private(): void
    {
        $a = $this->warga(100000);
        $b = $this->warga();

        Sanctum::actingAs($b);

        $this->getJson('/api/v1/wallet')->assertJsonPath('balance', 0);
        $this->assertSame(100000, app(WalletService::class)->balance($a));
    }
}
