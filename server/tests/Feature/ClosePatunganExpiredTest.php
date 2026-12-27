<?php

namespace Tests\Feature;

use App\Models\Patungan;
use App\Services\WalletService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\Concerns\MakesUsers;
use Tests\TestCase;

class ClosePatunganExpiredTest extends TestCase
{
    use MakesUsers, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seedData();
    }

    public function test_unfilled_patungan_is_cancelled_and_everyone_is_refunded(): void
    {
        $a = $this->warga(100000);
        $b = $this->warga(100000);
        Sanctum::actingAs($a);
        $this->postJson('/api/v1/patungan/gula-1/join', ['qty' => 2], ['Idempotency-Key' => 'a-key-000001'])->assertOk();
        Sanctum::actingAs($b);
        $this->postJson('/api/v1/patungan/gula-1/join', ['qty' => 3], ['Idempotency-Key' => 'b-key-000001'])->assertOk();

        $wallets = app(WalletService::class);
        $this->assertSame(69000, $wallets->balance($a));

        $this->travel(4)->days();
        $this->artisan('patungan:close-expired')->assertSuccessful();

        $this->assertSame('cancelled', Patungan::find('gula-1')->status->value);
        $this->assertSame(100000, $wallets->balance($a));
        $this->assertSame(100000, $wallets->balance($b));
        $this->assertSame(['join', 'refund'], $a->wallet->entries()->orderBy('id')->pluck('kind')->slice(1)->values()->all());
    }

    public function test_running_the_command_twice_refunds_once(): void
    {
        $user = $this->warga(100000);
        Sanctum::actingAs($user);
        $this->postJson('/api/v1/patungan/gula-1/join', ['qty' => 2], ['Idempotency-Key' => 'a-key-000001'])->assertOk();

        $this->travel(4)->days();
        $this->artisan('patungan:close-expired')->assertSuccessful();
        $this->artisan('patungan:close-expired')->assertSuccessful();

        $this->assertSame(100000, app(WalletService::class)->balance($user));
    }

    public function test_a_full_patungan_that_is_still_open_becomes_fulfilled_without_refunds(): void
    {
        $user = $this->warga(200000);
        Sanctum::actingAs($user);
        Patungan::whereKey('gula-1')->update(['collected_qty' => 15]); // penuh tapi status masih open

        $this->travel(4)->days();
        $this->artisan('patungan:close-expired')->assertSuccessful();

        $this->assertSame('fulfilled', Patungan::find('gula-1')->status->value);
    }

    public function test_patungan_before_the_deadline_is_left_alone(): void
    {
        $this->artisan('patungan:close-expired')->assertSuccessful();

        $this->assertSame(4, Patungan::where('status', 'open')->count());
    }
}
